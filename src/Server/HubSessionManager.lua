-- HubSessionManager - 到齐就开局，打完投票再来一局或一起回大世界。
-- 和宿主游戏的接口：MatchStarted / GameInitRequest / GameFinishedNotification。
-- 对局中要让某个人先走（比如已经淘汰），宿主发 HubLeaveRequest(player)，其他人不受影响。
-- 排位局不投票：GameFinishedNotification 要带 standings = { { userId, rank } }，结算后各自回岛。

local M = {}

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local HubContract = require(script.Parent.Parent.HubContract)
local SignalManager = require(script.Parent.Parent.SignalManager)
local Config = require(script.Parent.Parent.Config)
local MatchStarter = require(script.Parent.MatchStarter)
local RankedSession = require(script.Parent.RankedSession)
local RatingRules = require(script.Parent.Parent.RatingRules)
local Utils = require(script.Parent.ServerUtils)

local HubClientReady = SignalManager.GetRemote("HubClientReady")
local HubVote = SignalManager.GetRemote("HubVote")
local HubStatus = SignalManager.GetRemote("HubStatus")
local GameFinishedNotification = SignalManager.GetBindable("GameFinishedNotification")
local HubLeaveRequest = SignalManager.GetBindable("HubLeaveRequest")

local ARRIVAL_TIMEOUT = 25 -- 第一个人到达后最多等其他人多久
local VOTE_TIMEOUT = 30 -- 结果页投票时限，超时算不再来
local RETURN_DELAY = 3 -- 宣布回大世界到真正传送的间隔
local TELEPORT_ATTEMPTS = 5
local TELEPORT_RETRY_DELAY = 3

-- 大世界用保留服务器送玩家来：有 PrivateServerId 但没有所有者。不是这样来的（直接打开了游戏 Place）就送去小岛。
-- Studio 里没有保留服务器，一律当成一局，方便测试。
local isSession = RunService:IsStudio() or (game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0)

local phase = "waiting" -- waiting / playing / voting / results（排位打完）/ returning / stranded（回岛失败，等玩家重试）
local ranked = false
local currentMatchId = nil
local ready = {} -- [Player] = true
local participants = {} -- [Player] = true（正在打或刚打完这一局的人，只有他们投票）
local votes = {} -- [Player] = true（再来一局）
local expectedCount = nil
local voteRound = 0
local goingHome = {} -- [Player] = true（正在单独回岛）
local leftEarly = {} -- [Player] = true（对局中申请先走的人；传送失败后点重试要再送一次）

local function minimumPlayers()
    return if ranked then math.max(RatingRules.MIN_PLAYERS, Config.game.minPlayers) else Config.game.minPlayers
end

local function presentPlayers(filter)
    local result = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if not filter or filter[player] then
            table.insert(result, player)
        end
    end
    return result
end

local function broadcast(extra)
    local status = {
        phase = phase,
        count = phase == "voting" and #presentPlayers(votes) or #presentPlayers(ready),
        total = phase == "waiting" and math.max(expectedCount or 0, #Players:GetPlayers())
            or #presentPlayers(participants),
    }
    for key, value in pairs(extra or {}) do
        status[key] = value
    end
    HubStatus:FireAll(status)
end

-- ===============================
-- 回大世界
-- ===============================

local function teleportToHub(players, early)
    if #players == 0 then
        return
    end
    local ok, err = pcall(function()
        local options = Instance.new("TeleportOptions")
        if early then
            options:SetTeleportData({ [HubContract.LEFT_EARLY_KEY] = true })
        end
        TeleportService:TeleportAsync(HubContract.HUB_PLACE_ID, players, options)
    end)
    if not ok then
        Utils.warn("HubSession", "Teleport failed", err)
    end
end

local function returnFailed()
    phase = "stranded"
    HubStatus:FireAll({ phase = "returnFailed" })
end

local function returnToHub(reason)
    if phase == "returning" then
        return
    end
    phase = "returning"
    broadcast({ reason = reason })
    task.delay(RETURN_DELAY, function()
        if RunService:IsStudio() then
            Utils.warn("HubSession", "Studio cannot teleport to the hub")
            returnFailed()
            return
        end
        for attempt = 1, TELEPORT_ATTEMPTS do
            local remaining = Players:GetPlayers()
            if #remaining == 0 then
                -- 公开服务器之后还会有人误入，要能再送一次
                if not isSession then
                    phase = "waiting"
                end
                return
            end
            teleportToHub(remaining)
            -- 传送成功的玩家会离开服务器；留下的再试
            task.wait(TELEPORT_RETRY_DELAY * attempt)
        end
        returnFailed()
    end)
end

-- 只送一个人回岛，不影响其他人（排位打完、对局中先走）
local function sendHome(player, reason, early)
    if goingHome[player] then
        return
    end
    goingHome[player] = true
    HubStatus:FireClient(player, { phase = "returning", reason = reason })
    task.spawn(function()
        task.wait(RETURN_DELAY)
        if RunService:IsStudio() then
            Utils.warn("HubSession", "Studio cannot teleport to the hub")
        else
            for attempt = 1, TELEPORT_ATTEMPTS do
                if player.Parent ~= Players then
                    break
                end
                teleportToHub({ player }, early)
                task.wait(TELEPORT_RETRY_DELAY * attempt)
            end
        end
        goingHome[player] = nil
        if player.Parent == Players then
            HubStatus:FireClient(player, { phase = "returnFailed" })
        end
    end)
end

-- ===============================
-- 开局
-- ===============================

local function startMatch()
    local players = presentPlayers(ready)
    if #players < minimumPlayers() then
        returnToHub("Not enough players")
        return
    end
    phase = "playing"
    votes = {}
    broadcast()
    -- 给客户端时间收掉等待界面或上一局的结果页
    task.wait(0.6)
    if phase ~= "playing" then
        return
    end
    -- 等待期间可能有人离开；人数上限也在这里再卡一次
    participants = {}
    players = presentPlayers(ready)
    for index, player in ipairs(players) do
        if index > Config.game.maxPlayers then
            players[index] = nil
        else
            participants[player] = true
        end
    end
    if ranked then
        RankedSession.begin(players)
    end
    local matchId = MatchStarter.start(players, function(id)
        currentMatchId = id
    end, ranked)
    if not matchId then
        returnToHub("Could not start the game")
    end
end

local function checkArrivals()
    if phase ~= "waiting" then
        return
    end
    local readyCount = #presentPlayers(ready)
    broadcast()
    if expectedCount and readyCount >= expectedCount then
        startMatch()
    end
end

local function setRanked(value)
    ranked = value
    ReplicatedStorage:SetAttribute(HubContract.RANKED_ATTRIBUTE, value)
end

local function loadExpectedPlayers()
    if RunService:IsStudio() then
        setRanked(ReplicatedStorage:GetAttribute(HubContract.RANKED_ATTRIBUTE) == true)
        -- Studio 里没有大世界写的名单：等当前所有客户端就绪
        task.wait(3)
        expectedCount = math.max(#Players:GetPlayers(), Config.game.minPlayers)
        return
    end
    local map = MemoryStoreService:GetHashMap(HubContract.SESSION_MAP)
    for attempt = 1, 4 do
        local ok, record = pcall(map.GetAsync, map, game.PrivateServerId)
        if ok and type(record) == "table" and type(record.players) == "table" then
            expectedCount = #record.players
            setRanked(record.ranked == true)
            return
        end
        task.wait(attempt)
    end
    -- 读不到名单时不提前开局，等到 ARRIVAL_TIMEOUT 再按实到人数开
    Utils.warn("HubSession", "Session record not found", game.PrivateServerId)
end

-- ===============================
-- 投票
-- ===============================

local function checkVotes()
    if phase ~= "voting" then
        return
    end
    local present = presentPlayers(participants)
    -- 迟到的人不投票，但下一局会加入，所以人数按所有就绪的人算
    if #present == 0 or #presentPlayers(ready) < Config.game.minPlayers then
        returnToHub("Not enough players for another game")
        return
    end
    broadcast()
    for _, player in ipairs(present) do
        if not votes[player] then
            return
        end
    end
    startMatch()
end

local function finishRanked(standings)
    phase = "results"
    currentMatchId = nil
    if standings then
        RankedSession.settle(standings)
    else
        Utils.warn("HubSession", "Ranked match finished without standings")
    end
    ReplicatedStorage:SetAttribute(HubContract.VOTE_DEADLINE_ATTRIBUTE, workspace:GetServerTimeNow() + VOTE_TIMEOUT)
    task.delay(VOTE_TIMEOUT, function()
        for _, player in ipairs(Players:GetPlayers()) do
            sendHome(player, "Match over")
        end
    end)
end

GameFinishedNotification:Connect(function(data)
    if not data or data.matchId ~= currentMatchId or phase ~= "playing" then
        return
    end
    if ranked then
        finishRanked(data.standings)
        return
    end
    phase = "voting"
    votes = {}
    currentMatchId = nil
    voteRound += 1
    local round = voteRound
    ReplicatedStorage:SetAttribute(HubContract.VOTE_DEADLINE_ATTRIBUTE, workspace:GetServerTimeNow() + VOTE_TIMEOUT)
    broadcast()
    -- 结果页前可能还有翻牌等动画，时限从客户端显示结果页后仍够用
    task.delay(VOTE_TIMEOUT, function()
        if phase == "voting" and voteRound == round then
            returnToHub("Not everyone wants another game")
        end
    end)
end)

HubLeaveRequest:Connect(function(player)
    if phase == "playing" and participants[player] then
        leftEarly[player] = true
        sendHome(player, "Leaving the game", true)
    end
end)

HubVote:Connect(function(player, again)
    if leftEarly[player] then
        sendHome(player, "Trying again", true)
        return
    end
    if phase == "stranded" and again == false then
        returnToHub("Trying again")
        return
    end
    if phase == "results" and again == false then
        sendHome(player, "Match over")
        return
    end
    if phase ~= "voting" or not participants[player] or type(again) ~= "boolean" or (again and votes[player]) then
        return
    end
    if not again then
        returnToHub(player.DisplayName .. " is heading back")
        return
    end
    votes[player] = true
    checkVotes()
end)

-- ===============================
-- 玩家进出
-- ===============================

HubClientReady:Connect(function(player)
    if ready[player] then
        return
    end
    ready[player] = true
    if ranked and phase ~= "waiting" and not participants[player] then
        sendHome(player, "This ranked match already started")
    elseif phase == "playing" or phase == "voting" then
        HubStatus:FireClient(player, { phase = "late" })
    end
    checkArrivals()
end)

local arrivalTimerStarted = false
local function onPlayerAdded()
    if not isSession then
        returnToHub("Games start from the island")
        return
    end
    if arrivalTimerStarted then
        return
    end
    arrivalTimerStarted = true
    task.delay(ARRIVAL_TIMEOUT, function()
        if phase == "waiting" then
            startMatch()
        end
    end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _ in ipairs(Players:GetPlayers()) do
    task.spawn(onPlayerAdded)
end

-- 服务器关闭时所有人会一起离开，不能算成退出
local closing = false
game:BindToClose(function()
    closing = true
end)

-- 排位里其他人都退出了，剩下的人直接赢
local function endRankedEarly(leaverName)
    local standings = {}
    local remaining = presentPlayers(participants)
    for _, player in ipairs(remaining) do
        table.insert(standings, { userId = player.UserId, rank = 1 })
    end
    finishRanked(standings)
    for _, player in ipairs(remaining) do
        sendHome(player, string.format(
            "%s left. You win! Elo %d (%+d)",
            leaverName,
            player:GetAttribute(HubContract.RATING_ATTRIBUTE) or RatingRules.START,
            player:GetAttribute(HubContract.RATING_CHANGE_ATTRIBUTE) or 0
        ))
    end
end

Players.PlayerRemoving:Connect(function(player)
    ready[player] = nil
    votes[player] = nil
    participants[player] = nil
    goingHome[player] = nil
    leftEarly[player] = nil
    if phase == "playing" and not closing then
        if ranked then
            RankedSession.playerLeft(player)
        end
        if MatchStarter.abortIfNeeded(currentMatchId, player) then
            if ranked then
                endRankedEarly(player.DisplayName)
            else
                currentMatchId = nil
                returnToHub(player.DisplayName .. " left the game")
            end
        end
    elseif phase == "voting" then
        task.defer(checkVotes)
    end
end)

if isSession then
    task.spawn(function()
        loadExpectedPlayers()
        checkArrivals()
    end)
end

Utils.log("HubSession", "Hub session initialized")

return M
