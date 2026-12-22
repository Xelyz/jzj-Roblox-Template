-- HubContract - 大世界（小岛）和各游戏 Place 之间的约定，两边都引用，避免各写一份。

local HubContract = {
    -- MemoryStore HashMap：键为保留服务器 ID，值为 { players = { userId, ... } }
    SESSION_MAP = "HubSessions",
    SESSION_TTL = 600,
    -- 服务端写在 ReplicatedStorage 上的属性，告诉客户端当前是哪种开局方式
    MODE_ATTRIBUTE = "JZJSessionMode",
    MODE_ROOMS = "rooms", -- 本 Place 自带主菜单和房间
    MODE_HUB = "hub", -- 大世界已经凑好人，到齐就开局
    -- 服务端写在 ReplicatedStorage 上的属性：结果页投票的截止时间（workspace:GetServerTimeNow()）
    VOTE_DEADLINE_ATTRIBUTE = "JZJVoteDeadline",
}

return HubContract
