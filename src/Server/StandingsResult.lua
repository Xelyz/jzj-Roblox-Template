-- StandingsResult - 多人按名次收尾：记战绩、发 GameFinishedNotification。只分一个赢家的双人局用 DuelResult。
-- 用法：onOver = function(matchId, match) StandingsResult(matchId, match, 名次表) end
-- ranks 的键是 tostring(UserId)，要包含中途退出的人；第一名可以并列。

local Root = script.Parent.Parent
local RatingRules = require(Root.RatingRules)
local SignalManager = require(Root.SignalManager)
local LeaderboardService = require(Root.Server.LeaderboardServiceServer)

return function(matchId: string, match, ranks: { [string]: number })
    local standings = {}
    for id, rank in ranks do
        table.insert(standings, { userId = tonumber(id), rank = rank })
    end
    for _, player in match.players do
        if RatingRules.isWin(standings, player.UserId) then
            LeaderboardService.RecordWin(player)
        else
            LeaderboardService.RecordLoss(player)
        end
    end
    SignalManager.GetBindable("GameFinishedNotification"):Fire({
        matchId = matchId,
        players = match.players,
        standings = standings,
    })
end
