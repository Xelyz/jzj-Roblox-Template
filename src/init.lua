-- init.lua
-- This script is the main entry point for the game logic.
-- It detects the environment (client or server) and requires the
-- appropriate modules to start the game.

local RunService = game:GetService("RunService")

local M = {}

if RunService:IsServer() then
    print("Initializing server modules...")
    -- Core configuration - must be loaded first
    M.Config = require(script.Config)
    
    -- Services that are dependencies for other modules
    M.ServerUtils = require(script.Server.ServerUtils)
    M.SignalManager = require(script.SignalManager)
    M.MatchService = require(script.Server.MatchService)
    M.TimedMatch = require(script.Server.TimedMatch)
    M.LeaderboardService = require(script.Server.LeaderboardServiceServer)
    M.DuelResult = require(script.Server.DuelResult)
    M.StandingsResult = require(script.Server.StandingsResult)

    -- Managers that listen to events and execute logic
    require(script.Server.HubSessionManager)
    require(script.Server.LeaderboardManager)
    require(script.Server.DisableMovementServer)

    print("Server modules initialized.")

elseif RunService:IsClient() then
    print("Initializing client modules...")
    -- Core configuration - must be loaded first
    M.Config = require(script.Config)
    
    -- Core modules needed by other client scripts
    M.UI = require(script.Client.ClientUIUtils)
    M.SignalManager = require(script.SignalManager)
    M.MatchStateClient = require(script.Client.MatchStateClient)
    M.Transition = require(script.Client.Transition)
    M.ResultActions = require(script.Client.ResultActions)
    M.FeedbackButton = require(script.Client.FeedbackButton)
    M.FocusButton = require(script.Client.FocusButton)
    M.MatchHeader = require(script.Client.MatchHeader)
    M.ResultCard = require(script.Client.ResultCard)
    M.SoundBank = require(script.Client.SoundBank)
    M.ActionBar = require(script.Client.ActionBar)
    M.FlipCard = require(script.Client.FlipCard)
    M.CardBackTransition = require(script.Client.CardBackTransition)
    M.Sequence = require(script.Client.Sequence)
    M.OutDialog = require(script.Client.OutDialog)
    M.StandingsCard = require(script.Client.StandingsCard)
    M.StandingsGame = require(script.Client.StandingsGame)
    M.TablePieces = require(script.Client.TablePieces)
    M.NamePlate = require(script.Client.NamePlate)
    M.SeatRing = require(script.Client.SeatRing)
    M.Modal = require(script.Client.Modal)
    M.HpBar = require(script.Client.HpBar)

    -- UI and logic modules
    require(script.Client.BackgroundManager)
    -- 宿主客户端脚本连好事件后调用 M.ClientReady()，服务端收到后才开局
    M.ClientReady = require(script.Client.HubClient).ready
    require(script.Client.ChatClient)
    require(script.Client.DisableMovementClient)
    require(script.Client.LeaderboardClient)
    
    print("Client modules initialized.")
end

return M 