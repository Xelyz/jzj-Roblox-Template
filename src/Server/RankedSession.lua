-- RankedSession - 一局排位的结算：记下开局名单和退出顺序，打完算等级分并存档。

local Players = game:GetService("Players")

local Config = require(script.Parent.Parent.Config)
local HubContract = require(script.Parent.Parent.HubContract)
local RankedStore = require(script.Parent.RankedStore)
local RatingRules = require(script.Parent.Parent.RatingRules)

local RankedSession = {}

local store = RankedStore.open(Config.leaderboard.storePrefix)
local current = nil

function RankedSession.begin(players: { Player })
    local match = { roster = {}, left = {}, ratings = {} }
    current = match
    for _, player in players do
        local userId = player.UserId
        table.insert(match.roster, userId)
        task.spawn(function()
            local stats = store.getStats(userId)
            match.ratings[userId] = stats and stats.rating
        end)
    end
end

function RankedSession.playerLeft(player: Player)
    if current and table.find(current.roster, player.UserId) and not table.find(current.left, player.UserId) then
        table.insert(current.left, player.UserId)
    end
end

-- standings 是还在场的人的名次，退出的人自动排在最后；游戏自己处理退出时，standings 已含全员，照原样用。
-- 结果写在玩家属性上给客户端显示，存档在后台进行。
function RankedSession.settle(standings: { RatingRules.Standing })
    local match = current
    if not match then
        return
    end
    current = nil
    local final = if Config.game.gameHandlesLeaving
        then standings
        else RatingRules.completeStandings(standings, match.roster, match.left)
    local changes = RatingRules.changes(final, match.ratings)
    for _, entry in final do
        local userId = entry.userId
        local change = changes[userId]
        local player = Players:GetPlayerByUserId(userId)
        if player then
            local rating = math.max(0, (match.ratings[userId] or RatingRules.START) + change)
            player:SetAttribute(HubContract.RATING_ATTRIBUTE, rating)
            player:SetAttribute(HubContract.RATING_CHANGE_ATTRIBUTE, change)
        end
        task.spawn(store.record, userId, change, RatingRules.isWin(final, userId))
    end
end

return RankedSession
