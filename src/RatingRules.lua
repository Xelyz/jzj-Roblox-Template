-- RatingRules - 排位的等级分规则，纯函数。小岛和游戏 Place 共用同一套数字。

local RatingRules = {
    START = 1000, -- 新玩家的等级分
    K = 32, -- 一局最多涨跌多少分
    MIN_PLAYERS = 2, -- 排位最少人数，和游戏自己的 minPlayers 无关（Hive 能单人玩，但不能单人排位）
    WIN_RATE_MATCHES = 10, -- 打满几局排位才上胜率榜
}

export type Standing = { userId: number, rank: number } -- rank 从 1 开始，同名次相同

-- 按分数排名次，同分同名次
function RatingRules.rankByScore(entries: { { userId: number, score: number } }): { Standing }
    local standings = {}
    for _, entry in entries do
        local rank = 1
        for _, other in entries do
            if other.score > entry.score then
                rank += 1
            end
        end
        table.insert(standings, { userId = entry.userId, rank = rank })
    end
    return standings
end

-- 把中途退出的人补在最后：先退出的名次更低。
-- roster 是开局时的全部玩家；left 按退出先后排列。不在 standings 也不在 left 里的，当成最后一个退出的。
function RatingRules.completeStandings(standings: { Standing }, roster: { number }, left: { number }): { Standing }
    local result, placed = {}, {}
    for _, entry in standings do
        if not table.find(left, entry.userId) and table.find(roster, entry.userId) then
            local rank = 1
            for _, other in standings do
                if other.rank < entry.rank and not table.find(left, other.userId) then
                    rank += 1
                end
            end
            table.insert(result, { userId = entry.userId, rank = rank })
            placed[entry.userId] = true
        end
    end
    local function append(userId)
        if not placed[userId] then
            placed[userId] = true
            table.insert(result, { userId = userId, rank = #result + 1 })
        end
    end
    for _, userId in roster do
        if not table.find(left, userId) then
            append(userId)
        end
    end
    for index = #left, 1, -1 do
        append(left[index])
    end
    return result
end

-- 每两个人之间算一次 Elo 再取平均，所以人数多少都是同样的涨跌幅度。返回 { [userId] = 变化 }
function RatingRules.changes(standings: { Standing }, ratings: { [number]: number }): { [number]: number }
    local changes = {}
    for _, entry in standings do
        local mine = ratings[entry.userId] or RatingRules.START
        local total = 0
        for _, other in standings do
            if other ~= entry then
                local theirs = ratings[other.userId] or RatingRules.START
                local expected = 1 / (1 + 10 ^ ((theirs - mine) / 400))
                local actual = if entry.rank < other.rank then 1 elseif entry.rank == other.rank then 0.5 else 0
                total += actual - expected
            end
        end
        changes[entry.userId] = math.round(RatingRules.K * total / math.max(#standings - 1, 1))
    end
    return changes
end

-- 第一名算赢；所有人并列第一是平局，谁都不算赢
function RatingRules.isWin(standings: { Standing }, userId: number): boolean
    local won, hasLower = false, false
    for _, entry in standings do
        if entry.userId == userId then
            won = entry.rank == 1
        end
        hasLower = hasLower or entry.rank > 1
    end
    return won and hasLower
end

return RatingRules
