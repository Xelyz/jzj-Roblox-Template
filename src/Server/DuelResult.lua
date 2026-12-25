-- DuelResult - 分出一个赢家的对局怎么收尾：记战绩、发 GameFinishedNotification。
-- 用法：TimedMatch.start({ ..., onOver = DuelResult(function(state) return state.winner end) })
-- winnerOf 返回赢家的 tostring(UserId)。

local Root = script.Parent.Parent
local SignalManager = require(Root.SignalManager)
local LeaderboardService = require(Root.Server.LeaderboardServiceServer)

return function(winnerOf: (state: any) -> string)
    local GameFinishedNotification = SignalManager.GetBindable("GameFinishedNotification")

    return function(matchId: string, match)
        local winner = winnerOf(match.gameState)
        local standings = {}
        for _, player in match.players do
            local won = winner == tostring(player.UserId)
            if won then
                LeaderboardService.RecordWin(player)
            else
                LeaderboardService.RecordLoss(player)
            end
            table.insert(standings, { userId = player.UserId, rank = if won then 1 else 2 })
        end
        GameFinishedNotification:Fire({ matchId = matchId, players = match.players, standings = standings })
    end
end
