-- SessionMode - 判断本服务器怎么开局，并通过属性告诉客户端。
-- 大世界用保留服务器传送玩家：有 PrivateServerId 但没有所有者，就是大世界送来的一局。

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local HubContract = require(script.Parent.Parent.HubContract)

local SessionMode = {}

local function detect()
    -- Studio 里没有保留服务器，用 ServerStorage 的 ForceHubSession 属性模拟
    if RunService:IsStudio() then
        return ServerStorage:GetAttribute("ForceHubSession") == true
    end
    return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

SessionMode.isHub = detect()
ReplicatedStorage:SetAttribute(
    HubContract.MODE_ATTRIBUTE,
    SessionMode.isHub and HubContract.MODE_HUB or HubContract.MODE_ROOMS
)

return SessionMode
