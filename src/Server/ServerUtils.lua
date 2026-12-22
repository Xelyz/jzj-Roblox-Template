-- ServerUtils - 简化的服务器端工具模块

local Utils = {}

local Players = game:GetService("Players")
local Config = require(script.Parent.Parent.Config)

-- 验证函数
function Utils.isValidPlayer(player)
    return player and player:IsA("Player") and player.Parent == Players
end

function Utils.isValidUserId(userId)
    return type(userId) == "number" and userId > 0
end

function Utils.isValidId(id)
    return type(id) == "string" and #id > 0
end

-- 日志函数
function Utils.log(module, message, data)
    local text = string.format("[%s] %s", module, message)
    if data then
        print(text, data)
    else
        print(text)
    end
end

function Utils.warn(module, message, data)
    local text = string.format("[%s] WARNING: %s", module, message)
    if data then
        warn(text, data)
    else
        warn(text)
    end
end

-- 数据转换
function Utils.playersToUserIds(players)
    local userIds = {}
    for _, player in ipairs(players) do
        if Utils.isValidPlayer(player) then
            table.insert(userIds, player.UserId)
        end
    end
    return userIds
end

function Utils.userIdsToPlayers(userIds)
    local players = {}
    for _, userId in ipairs(userIds) do
        local player = Players:GetPlayerByUserId(userId)
        if player then
            table.insert(players, player)
        end
    end
    return players
end

-- 数组操作
function Utils.contains(array, value)
    for _, item in ipairs(array) do
        if item == value then
            return true
        end
    end
    return false
end

-- ID生成
function Utils.generateId(prefix)
    return prefix .. "_" .. game:GetService("HttpService"):GenerateGUID(false)
end

-- 游戏逻辑
function Utils.shouldAbortGame(remainingPlayerCount, minRequired)
    return remainingPlayerCount < (minRequired or Config.game.minPlayers)
end

return Utils 