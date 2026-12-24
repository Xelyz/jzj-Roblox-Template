-- HubContract - 大世界（小岛）和各游戏 Place 之间的约定，两边都引用，避免各写一份。

local HubContract = {
    HUB_PLACE_ID = 137083724426880, -- 小岛（起始 Place），打完或误入游戏 Place 时送回这里
    -- MemoryStore HashMap：键为保留服务器 ID，值为 { players = { userId, ... }, ranked = true 或空 }
    SESSION_MAP = "HubSessions",
    SESSION_TTL = 600,
    -- 服务端写在 ReplicatedStorage 上的属性
    VOTE_DEADLINE_ATTRIBUTE = "JZJVoteDeadline", -- 结果页的截止时间（workspace:GetServerTimeNow()）
    RANKED_ATTRIBUTE = "JZJRanked", -- 这一局是排位。Studio 里先把它设成 true 再 Play，就按排位跑
    -- 排位打完后服务端写在玩家身上的属性
    RATING_ATTRIBUTE = "JZJRating",
    RATING_CHANGE_ATTRIBUTE = "JZJRatingChange",
    -- 传送数据里的标记：对局还没结束就自己先回岛，小岛据此让他退出队伍
    LEFT_EARLY_KEY = "leftEarly",
}

return HubContract
