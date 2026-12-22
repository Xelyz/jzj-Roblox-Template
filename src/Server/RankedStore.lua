-- RankedStore - 排位战绩和岛上三张榜的存取。游戏 Place 写，小岛读。
-- 每个游戏用自己的前缀（GameConfig.leaderboard.storePrefix）。Studio 里只存在内存。

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local RatingRules = require(script.Parent.Parent.RatingRules)

local RankedStore = {}

local MAX_ATTEMPTS = 3
local PAGE_SIZE = 100
local SHUTDOWN_TIMEOUT = 25
local USE_MEMORY = RunService:IsStudio()
-- 胜率榜的排序值 = 胜率千分数 × WIN_RATE_SCALE + 场次，胜率相同时场次多的在前
local WIN_RATE_SCALE = 10000

local BOARD_STORES = {
    elo = "EloLeaderboard",
    winRate = "WinRateLeaderboard",
    score = "HighScoreLeaderboard", -- 由 LeaderboardServiceServer 写入
}

export type Stats = { rating: number, matches: number, wins: number }

local pendingWrites = 0

-- 只实现用到的方法
local function memoryStore()
    local values = {}
    local store = {}
    function store:GetAsync(key)
        return values[key]
    end
    function store:SetAsync(key, value)
        values[key] = value
    end
    function store:UpdateAsync(key, transform)
        values[key] = transform(values[key])
        return values[key]
    end
    function store:GetSortedAsync()
        local list = {}
        for key, value in values do
            table.insert(list, { key = key, value = value })
        end
        table.sort(list, function(a, b)
            return a.value > b.value
        end)
        return {
            GetCurrentPage = function()
                return list
            end,
        }
    end
    return store
end

local function attempt(label, callback)
    local result
    for try = 1, MAX_ATTEMPTS do
        local ok
        ok, result = pcall(callback)
        if ok then
            return true, result
        end
        if try < MAX_ATTEMPTS then
            task.wait(2 ^ try)
        end
    end
    warn("[RankedStore]", label, "failed:", result)
    return false, nil
end

local function normalize(data): Stats
    data = type(data) == "table" and data or {}
    return {
        rating = tonumber(data.rating) or RatingRules.START,
        matches = tonumber(data.matches) or 0,
        wins = tonumber(data.wins) or 0,
    }
end

function RankedStore.winRateValue(stats: Stats): number
    local permille = math.round(stats.wins / math.max(stats.matches, 1) * 1000)
    return permille * WIN_RATE_SCALE + math.min(stats.matches, WIN_RATE_SCALE - 1)
end

-- 返回胜率（0–100）和场次
function RankedStore.readWinRate(value: number): (number, number)
    return value // WIN_RATE_SCALE / 10, value % WIN_RATE_SCALE
end

local opened = {}

function RankedStore.open(prefix: string)
    if opened[prefix] then
        return opened[prefix]
    end
    local stats = if USE_MEMORY then memoryStore() else DataStoreService:GetDataStore(prefix .. "RankedStats")
    local boards = {}
    for name, storeName in BOARD_STORES do
        boards[name] = if USE_MEMORY then memoryStore() else DataStoreService:GetOrderedDataStore(prefix .. storeName)
    end

    local store = {}

    -- 读不到时返回 nil，由调用方决定怎么办。会让出线程
    function store.getStats(userId: number): Stats?
        local ok, data = attempt("Reading stats", function()
            return stats:GetAsync(tostring(userId))
        end)
        return if ok then normalize(data) else nil
    end

    -- 记一局排位。会让出线程；服务器关闭前会等它写完
    function store.record(userId: number, change: number, won: boolean)
        pendingWrites += 1
        local key = tostring(userId)
        local ok, data = attempt("Saving result", function()
            return stats:UpdateAsync(key, function(old)
                local new = normalize(old)
                new.rating = math.max(0, new.rating + change)
                new.matches += 1
                new.wins += won and 1 or 0
                return new
            end)
        end)
        if ok then
            local new = normalize(data)
            attempt("Updating Elo board", function()
                boards.elo:SetAsync(key, new.rating)
            end)
            if new.matches >= RatingRules.WIN_RATE_MATCHES then
                attempt("Updating win rate board", function()
                    boards.winRate:SetAsync(key, RankedStore.winRateValue(new))
                end)
            end
        end
        pendingWrites -= 1
    end

    -- 从高到低最多 100 名 { userId, value }；读取失败返回 nil。会让出线程
    function store.getTop(boardName: string): { { userId: number, value: number } }?
        local ok, page = attempt("Reading " .. boardName .. " board", function()
            return boards[boardName]:GetSortedAsync(false, PAGE_SIZE):GetCurrentPage()
        end)
        if not ok then
            return nil
        end
        local list = {}
        for _, item in page do
            table.insert(list, { userId = tonumber(item.key), value = item.value })
        end
        return list
    end

    -- 某个玩家在榜上的数值；没上榜返回 nil。会让出线程
    function store.getValue(boardName: string, userId: number): number?
        local ok, value = attempt("Reading " .. boardName .. " value", function()
            return boards[boardName]:GetAsync(tostring(userId))
        end)
        return if ok then value else nil
    end

    opened[prefix] = store
    return store
end

game:BindToClose(function()
    local deadline = os.clock() + SHUTDOWN_TIMEOUT
    while pendingWrites > 0 and os.clock() < deadline do
        task.wait(0.2)
    end
end)

return RankedStore
