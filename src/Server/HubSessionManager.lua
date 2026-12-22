-- HubSessionManager - 大世界模式：到齐就开局，打完投票再来一局或一起回大世界。
-- 替代 RoomManager；对宿主游戏的接口（MatchStarted / GameInitRequest / GameFinishedNotification）不变。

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
local Utils = require(script.Parent.ServerUtils)

local HubClientReady = SignalManager.GetRemote("HubClientReady")
local HubVote = SignalManager.GetRemote("HubVote")
local HubStatus = SignalManager.GetRemote("HubStatus")
-- 对局界面在中止时会发这个请求；大世界模式由服务端统一决定去向，只需要实例存在
SignalManager.GetRemote("ReturnToRoomRequest")
local GameFinishedNotification = SignalManager.GetBindable("GameFinishedNotification")

local ARRIVAL_TIMEOUT = 25 -- 第一个人到达后最多等其他人多久
local VOTE_TIMEOUT = 30 -- 结果页投票时限，超时算不再来
local RETURN_DELAY = 3 -- 宣布回大世界到真正传送的间隔
local TELEPORT_ATTEMPTS = 5
local TELEPORT_RETRY_DELAY = 3

local phase = "waiting" -- waiting / playing / voting / returning / stranded（回岛失败，等玩家重试）
local currentMatchId = nil
local ready = {} -- [Player] = true
local participants = {} -- [Player] = true（正在打或刚打完这一局的人，只有他们投票）
local votes = {} -- [Player] = true（再来一局）
local hubPlaceId = nil
local expectedCount = nil
local voteRound = 0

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

local function teleportToHub(players)
    if #players == 0 then
        return
    end
    local ok, err = pcall(function()
        TeleportService:TeleportAsync(hubPlaceId, players)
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
        if RunService:IsStudio() or not hubPlaceId then
            Utils.warn("HubSession", "No hub place to return to (expected in Studio)")
            returnFailed()
            return
        end
        for attempt = 1, TELEPORT_ATTEMPTS do
            local remaining = Players:GetPlayers()
            if #remaining == 0 then
                return
            end
            teleportToHub(remaining)
            -- 传送成功的玩家会离开服务器；留下的再试
            task.wait(TELEPORT_RETRY_DELAY * attempt)
        end
        returnFailed()
    end)
end

-- ===============================
-- 开局
-- ===============================

local function startMatch()
    local players = presentPlayers(ready)
    if #players < Config.game.minPlayers then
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
    local matchId = MatchStarter.start(players, nil, function(id)
        currentMatchId = id
    end)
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

local function loadExpectedPlayers()
    if RunService:IsStudio() then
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

GameFinishedNotification:Connect(function(data)
    if not data or data.matchId ~= currentMatchId or phase ~= "playing" then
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

HubVote:Connect(function(player, again)
    if phase == "stranded" and again == false then
        returnToHub("Trying again")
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
    if phase == "playing" or phase == "voting" then
        HubStatus:FireClient(player, { phase = "late" })
    end
    checkArrivals()
end)

local arrivalTimerStarted = false
local function onPlayerAdded(player)
    -- 引擎给的来源 Place，客户端改不了
    local joinData = player:GetJoinData()
    if joinData.SourcePlaceId and joinData.SourcePlaceId ~= 0 then
        hubPlaceId = hubPlaceId or joinData.SourcePlaceId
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
for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
    ready[player] = nil
    votes[player] = nil
    participants[player] = nil
    if phase == "playing" then
        if MatchStarter.abortIfNeeded(currentMatchId, player) then
            currentMatchId = nil
            returnToHub(player.DisplayName .. " left the game")
        end
    elseif phase == "voting" then
        task.defer(checkVotes)
    end
end)

task.spawn(function()
    loadExpectedPlayers()
    checkArrivals()
end)

Utils.log("HubSession", "Hub session initialized")

return M
