-- HubClient - 对局 Place 的客户端：等人界面、开局转场、回大世界提示。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local HubContract = require(script.Parent.Parent.HubContract)
local SignalManager = require(script.Parent.Parent.SignalManager)
local Config = require(script.Parent.Parent.Config)
local ClientMatchState = require(script.Parent.MatchStateClient)
local ResultActions = require(script.Parent.ResultActions)
local Transition = require(script.Parent.Transition)
local UI = require(script.Parent.ClientUIUtils)

local HubClientReady = SignalManager.GetRemote("HubClientReady")
local HubStatus = SignalManager.GetRemote("HubStatus")
local HubVote = SignalManager.GetRemote("HubVote")
local MatchStarted = SignalManager.GetRemote("MatchStarted")

local M = {}

local waitingGui = nil
local statusLabel = nil
local retryButton = nil

local CARD_SIZE = UDim2.new(0, 560, 0, 190)
local CARD_SIZE_WITH_RETRY = UDim2.new(0, 560, 0, 270)

local function closeWaiting()
    if waitingGui then
        waitingGui:Destroy()
        waitingGui = nil
        statusLabel = nil
        retryButton = nil
    end
end

-- canRetry：回小岛失败时显示重试按钮
local function showWaiting(text, canRetry)
    if waitingGui then
        statusLabel.Text = text
        retryButton.Visible = canRetry == true
        waitingGui.Stage.WaitingCard.Size = if canRetry then CARD_SIZE_WITH_RETRY else CARD_SIZE
        return
    end
    waitingGui = UI.createScreen("HubWaitingGui")
    local stage = UI.createStage(waitingGui)
    local body = UI.createPanel({
        name = "WaitingCard",
        parent = stage,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.new(0.5, 0, 0.5, 0),
        size = if canRetry then CARD_SIZE_WITH_RETRY else CARD_SIZE,
    })
    UI.createLabel({
        name = "GameName",
        parent = body,
        text = Config.game.name,
        position = UDim2.new(0, 20, 0, 28),
        size = UDim2.new(1, -40, 0, 60),
        textSize = 44,
        textScaled = true,
        font = UI.Fonts.Display,
        zIndex = 3,
    })
    statusLabel = UI.createLabel({
        name = "Status",
        parent = body,
        text = text,
        position = UDim2.new(0, 20, 0, 108),
        size = UDim2.new(1, -40, 0, 40),
        textSize = 26,
        font = UI.Fonts.Bold,
        zIndex = 3,
    })
    retryButton = UI.createButton({
        name = "RetryButton",
        parent = body,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 0, 172),
        size = UDim2.new(0, 230, 0, 66),
        text = "Try again",
        textSize = 24,
        backgroundColor = UI.Colors.Green,
        zIndex = 3,
    })
    retryButton.Visible = canRetry == true
    retryButton.MouseButton1Click:Connect(function()
        HubVote:FireServer(false)
    end)
    waitingGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

HubStatus:Connect(function(status)
    if status.phase == "waiting" then
        local prefix = if ReplicatedStorage:GetAttribute(HubContract.RANKED_ATTRIBUTE) then "Ranked match. " else ""
        showWaiting(string.format("%sWaiting for players %d/%d", prefix, status.count, status.total))
    elseif status.phase == "late" then
        showWaiting("Game in progress. You join the next one!")
    elseif status.phase == "returning" then
        UI.showToast((status.reason or "Game over") .. ". Back to the island!", "info", 6)
        if not ResultActions.isShowing() then
            showWaiting("Back to the island...")
        end
    elseif status.phase == "returnFailed" then
        if ResultActions.isShowing() then
            UI.showToast("Could not reach the island. Try again or rejoin.", "error", 10)
        else
            showWaiting("Could not reach the island", true)
        end
    end
end)

MatchStarted:Connect(function(data)
    Transition.run(closeWaiting, { waitForNext = true })
    ClientMatchState.ApplyMatchStarted(data)
end)

-- 宿主的客户端脚本连好所有事件后调用，服务端收到后才会开局
function M.ready()
    HubClientReady:FireServer()
end

showWaiting("Setting up the table...")

return M
