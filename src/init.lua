-- init.lua
-- This script is the main entry point for the game logic.
-- It detects the environment (client or server) and requires the
-- appropriate modules to start the game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local M = {}

if RunService:IsServer() then
    print("Initializing server modules...")
    -- Core configuration - must be loaded first
    M.Config = require(script.Config)
    local SessionMode = require(script.Server.SessionMode)
    
    -- Services that are dependencies for other modules
    M.ServerUtils = require(script.Server.ServerUtils)
    M.SignalManager = require(script.SignalManager)
    M.MatchService = require(script.Server.MatchService)
    M.LeaderboardService = require(script.Server.LeaderboardServiceServer)

    -- Managers that listen to events and execute logic
    if SessionMode.isHub then
        require(script.Server.HubSessionManager)
    else
        require(script.Server.RoomManager)
    end
    require(script.Server.LeaderboardManager)
    require(script.Server.DisableMovementServer)

    print("Server modules initialized.")

elseif RunService:IsClient() then
    print("Initializing client modules...")
    -- Core configuration - must be loaded first
    M.Config = require(script.Config)
    local HubContract = require(script.HubContract)
    
    -- Core modules needed by other client scripts
    M.UI = require(script.Client.ClientUIUtils)
    M.SignalManager = require(script.SignalManager)
    M.MatchStateClient = require(script.Client.MatchStateClient)
    M.Transition = require(script.Client.Transition)
    M.ResultActions = require(script.Client.ResultActions)

    -- UI and logic modules
    require(script.Client.BackgroundManager)
    -- 服务端在创建任何远程实例之前写好这个属性
    while not ReplicatedStorage:GetAttribute(HubContract.MODE_ATTRIBUTE) do
        ReplicatedStorage:GetAttributeChangedSignal(HubContract.MODE_ATTRIBUTE):Wait()
    end
    -- 宿主客户端脚本连好事件后调用 M.ClientReady()；房间模式下什么也不做
    if ReplicatedStorage:GetAttribute(HubContract.MODE_ATTRIBUTE) == HubContract.MODE_HUB then
        M.ClientReady = require(script.Client.HubClient).ready
    else
        M.ClientReady = function() end
        require(script.Client.RoomClient)
    end
    require(script.Client.ChatClient)
    require(script.Client.DisableMovementClient)
    require(script.Client.LeaderboardClient)
    
    print("Client modules initialized.")
end

return M 