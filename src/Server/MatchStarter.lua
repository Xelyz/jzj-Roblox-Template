-- MatchStarter - 开局和掉线中止的共用流程，房间模式和大世界模式都走这里。

local MatchStarter = {}

local SignalManager = require(script.Parent.Parent.SignalManager)
local Config = require(script.Parent.Parent.Config)
local MatchService = require(script.Parent.MatchService)
local Utils = require(script.Parent.ServerUtils)

local MatchStarted = SignalManager.GetRemote("MatchStarted")
local GameAborted = SignalManager.GetRemote("GameAborted")
local GameInitRequest = SignalManager.GetBindable("GameInitRequest")

-- 登记比赛并通知客户端和宿主。成功返回 matchId，失败返回 nil。
-- onCreated(matchId) 在通知发出之前调用，供调用方先记下 matchId。
function MatchStarter.start(players, roomId, onCreated)
    local matchId = MatchService.AddMatch(players)
    if not matchId then
        return nil
    end
    if onCreated then
        onCreated(matchId)
    end

    for _, player in ipairs(players) do
        local opponentUserIds = {}
        for _, opponent in ipairs(players) do
            if opponent ~= player then
                table.insert(opponentUserIds, opponent.UserId)
            end
        end
        MatchStarted:FireClient(player, {
            matchId = matchId,
            playerUserId = player.UserId,
            opponentUserIds = opponentUserIds,
            allPlayers = players,
            roomId = roomId,
        })
    end

    GameInitRequest:Fire(matchId)
    return matchId
end

-- 玩家离开时按配置决定是否中止对局。中止时通知其余玩家并返回 true。
-- beforeNotify() 在移除比赛和通知玩家之前调用。
function MatchStarter.abortIfNeeded(matchId, leaver, beforeNotify)
    local match = matchId and MatchService.GetMatch(matchId)
    if not match then
        return false
    end

    local remainingPlayers = {}
    for _, other in ipairs(match.players) do
        if other ~= leaver and Utils.isValidPlayer(other) then
            table.insert(remainingPlayers, other)
        end
    end
    if not Config.game.abortOnPlayerLeave and not Utils.shouldAbortGame(#remainingPlayers) then
        return false
    end

    if beforeNotify then
        beforeNotify()
    end
    MatchService.RemoveMatch(matchId)
    for _, other in ipairs(remainingPlayers) do
        GameAborted:FireClient(other, {
            matchId = matchId,
            message = "Game aborted: " .. leaver.Name .. " left the game",
            leftPlayer = leaver.Name,
            remainingPlayers = #remainingPlayers,
        })
    end
    return true
end

return MatchStarter
