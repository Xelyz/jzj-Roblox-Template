-- MatchStarter - 开局和掉线中止的流程。

local MatchStarter = {}

local SignalManager = require(script.Parent.Parent.SignalManager)
local Config = require(script.Parent.Parent.Config)
local RatingRules = require(script.Parent.Parent.RatingRules)
local MatchService = require(script.Parent.MatchService)
local Utils = require(script.Parent.ServerUtils)

local MatchStarted = SignalManager.GetRemote("MatchStarted")
local GameAborted = SignalManager.GetRemote("GameAborted")
local GameInitRequest = SignalManager.GetBindable("GameInitRequest")

-- 登记比赛并通知客户端和宿主。成功返回 matchId，失败返回 nil。
-- onCreated(matchId) 在通知发出之前调用，供调用方先记下 matchId。
function MatchStarter.start(players, onCreated, ranked)
    local matchId = MatchService.AddMatch(players, ranked)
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
        })
    end

    GameInitRequest:Fire(matchId)
    return matchId
end

-- 玩家离开时按配置决定是否中止对局。中止时通知其余玩家并返回 true。
-- 排位里其他人接着打，只剩一个人才中止。
function MatchStarter.abortIfNeeded(matchId, leaver)
    local match = matchId and MatchService.GetMatch(matchId)
    if not match or Config.game.gameHandlesLeaving then
        return false
    end

    local remainingPlayers = {}
    for _, other in ipairs(match.players) do
        if other ~= leaver and Utils.isValidPlayer(other) then
            table.insert(remainingPlayers, other)
        end
    end
    local abort
    if match.ranked then
        abort = Utils.shouldAbortGame(#remainingPlayers, math.max(RatingRules.MIN_PLAYERS, Config.game.minPlayers))
    else
        abort = Config.game.abortOnPlayerLeave or Utils.shouldAbortGame(#remainingPlayers)
    end
    if not abort then
        return false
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
