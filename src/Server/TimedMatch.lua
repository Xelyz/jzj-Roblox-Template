-- TimedMatch - 把「纯规则的对局状态机」接到模板：开局、收输入（带限速）、按截止时间推进、下发状态、收尾。
-- 游戏只写规则。用法：TimedMatch.start({ create, handle, expire, nextDeadline, viewFor, isOver, onOver, leave })
-- 玩家在状态机里用 tostring(UserId) 表示。

local Players = game:GetService("Players")

local MatchService = require(script.Parent.MatchService)
local SignalManager = require(script.Parent.Parent.SignalManager)

local TimedMatch = {}

local FIRST_STATE_DELAY = 0.3 -- 等客户端先收到 MatchStarted
local CLEANUP_DELAY = 8 -- 结束后保留比赛数据的秒数
local INPUT_RATE = 12 -- 每人每秒最多处理几条输入
local INPUT_BURST = 24

export type Game = {
    create: (ids: { string }, now: number) -> any, -- 返回状态
    handle: (state: any, id: string, input: any, now: number, player: Player) -> boolean, -- 返回状态有没有变化
    expire: (state: any, now: number) -> boolean, -- 处理到点的步骤，返回状态有没有变化
    nextDeadline: (state: any) -> number?, -- 最早的截止时间
    viewFor: (state: any, id: string) -> any, -- 某个玩家能看到的内容
    isOver: (state: any) -> boolean,
    onOver: (matchId: string, match: any) -> (), -- 发 GameFinishedNotification、记战绩
    leave: ((state: any, id: string, now: number) -> boolean)?, -- 配合 Config.game.gameHandlesLeaving 使用
}

local function newLimiter()
    local budgets: { [Player]: { tokens: number, last: number } } = {}
    Players.PlayerRemoving:Connect(function(player)
        budgets[player] = nil
    end)
    return function(player: Player): boolean
        local now = os.clock()
        local budget = budgets[player]
        if not budget then
            budget = { tokens = INPUT_BURST, last = now }
            budgets[player] = budget
        end
        budget.tokens = math.min(INPUT_BURST, budget.tokens + (now - budget.last) * INPUT_RATE)
        budget.last = now
        if budget.tokens < 1 then
            return false
        end
        budget.tokens -= 1
        return true
    end
end

function TimedMatch.start(rules: Game)
    local playerInput = SignalManager.GetRemote("PlayerInput")
    local stateUpdate = SignalManager.GetRemote("GameStateUpdate")
    local allowInput = newLimiter()

    -- 状态变化后调用：下发，然后收尾或等下一个截止时间
    local function publish(matchId, match)
        local state = match.gameState
        for _, player in match.players do
            if player.Parent then
                stateUpdate:FireClient(player, {
                    matchId = matchId,
                    view = rules.viewFor(state, tostring(player.UserId)),
                })
            end
        end
        if rules.isOver(state) then
            if match.settled then
                return
            end
            match.settled = true
            rules.onOver(matchId, match)
            task.delay(CLEANUP_DELAY, function()
                if MatchService.GetMatch(matchId) == match then
                    MatchService.RemoveMatch(matchId)
                end
            end)
            return
        end
        local deadline = rules.nextDeadline(state)
        if match.timerDeadline == deadline then
            return
        end
        match.timerDeadline = deadline
        if not deadline then
            return
        end
        task.delay(deadline - workspace:GetServerTimeNow(), function()
            -- 截止时间已经变了，或对局已经没了
            if match.timerDeadline ~= deadline or MatchService.GetMatch(matchId) ~= match then
                return
            end
            match.timerDeadline = nil
            -- 定时器可能略早触发，按截止时间本身判断
            if rules.expire(state, math.max(deadline, workspace:GetServerTimeNow())) then
                publish(matchId, match)
            end
        end)
    end

    playerInput:Connect(function(player, data)
        if not allowInput(player) or type(data) ~= "table" or type(data.matchId) ~= "string"
            or type(data.input) ~= "table"
        then
            return
        end
        local match = MatchService.GetMatch(data.matchId)
        local state = match and match.gameState
        if not state or not table.find(match.players, player) then
            return
        end
        if rules.handle(state, tostring(player.UserId), data.input, workspace:GetServerTimeNow(), player) then
            publish(data.matchId, match)
        end
    end)

    SignalManager.GetBindable("GameInitRequest"):Connect(function(matchId)
        local match = MatchService.GetMatch(matchId)
        if not match then
            return
        end
        local ids = {}
        for index, player in match.players do
            ids[index] = tostring(player.UserId)
        end
        match.gameState = rules.create(ids, workspace:GetServerTimeNow())
        task.delay(FIRST_STATE_DELAY, function()
            if MatchService.GetMatch(matchId) == match then
                publish(matchId, match)
            end
        end)
    end)

    if rules.leave then
        Players.PlayerRemoving:Connect(function(player)
            local matchId, match = MatchService.GetMatchByPlayer(player)
            if not match or not match.gameState then
                return
            end
            table.remove(match.players, table.find(match.players, player))
            if rules.leave(match.gameState, tostring(player.UserId), workspace:GetServerTimeNow()) then
                publish(matchId, match)
            end
        end)
    end
end

return TimedMatch
