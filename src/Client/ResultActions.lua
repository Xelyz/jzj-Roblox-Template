-- ResultActions - 结果页底部的按钮，四个游戏共用。
-- 房间模式：一个「Return to Room」按钮，倒数结束自动回房。
-- 大世界模式：「Play again」和「Back to island」，所有人都选再来一局才重开。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubContract = require(script.Parent.Parent.HubContract)
local SignalManager = require(script.Parent.Parent.SignalManager)
local UI = require(script.Parent.ClientUIUtils)

local ResultActions = {}

local currentHubButton = nil -- 结果页上的「回小岛」按钮，界面拆掉后 Parent 为空

local function createRoomButton(config)
    local button = UI.createButton({
        name = "ReturnButton",
        parent = config.parent,
        anchorPoint = Vector2.new(0.5, 1),
        position = UDim2.new(0.5, 0, 1, -config.bottom),
        size = UDim2.new(0, 320, 0, 66),
        text = string.format("Return to Room (%d)", config.countdown),
        textSize = 26,
        backgroundColor = UI.Colors.Green,
    })

    local active = true
    local function returnToRoom()
        if not active then
            return
        end
        active = false
        SignalManager.GetRemote("ReturnToRoomRequest"):FireServer()
        config.cleanup()
    end
    button.MouseButton1Click:Connect(returnToRoom)

    task.spawn(function()
        for remaining = config.countdown, 1, -1 do
            if not active then
                return
            end
            UI.setButtonText(button, string.format("Return to Room (%d)", remaining))
            task.wait(1)
        end
        returnToRoom()
    end)
end

local function createHubButtons(config)
    local HubVote = SignalManager.GetRemote("HubVote")
    local HubStatus = SignalManager.GetRemote("HubStatus")
    local voted = false

    local again = UI.createButton({
        name = "PlayAgainButton",
        parent = config.parent,
        anchorPoint = Vector2.new(1, 1),
        position = UDim2.new(0.5, -8, 1, -config.bottom),
        size = UDim2.new(0, 230, 0, 66),
        text = "Play again",
        textSize = 24,
        backgroundColor = UI.Colors.Green,
    })
    local back = UI.createButton({
        name = "BackToIslandButton",
        parent = config.parent,
        anchorPoint = Vector2.new(0, 1),
        position = UDim2.new(0.5, 8, 1, -config.bottom),
        size = UDim2.new(0, 230, 0, 66),
        text = "Back to island",
        textSize = 24,
        backgroundColor = UI.Colors.Sand,
    })

    currentHubButton = back

    local function vote(wantsAgain)
        if voted then
            return
        end
        voted = true
        UI.setButtonEnabled(again, false)
        if not wantsAgain then
            UI.setButtonEnabled(back, false)
        end
        HubVote:FireServer(wantsAgain)
    end
    again.MouseButton1Click:Connect(function()
        vote(true)
    end)
    back.MouseButton1Click:Connect(function()
        -- 选了再来一局之后仍可以反悔回小岛
        voted = false
        vote(false)
    end)

    -- 倒数到投票截止，超时由服务端送回小岛
    local counting = true
    task.spawn(function()
        while counting and back.Parent do
            local deadline = ReplicatedStorage:GetAttribute(HubContract.VOTE_DEADLINE_ATTRIBUTE) or 0
            local remaining = math.max(0, math.ceil(deadline - workspace:GetServerTimeNow()))
            UI.setButtonText(back, string.format("Back to island (%d)", remaining))
            task.wait(0.25)
        end
    end)

    local connection
    connection = HubStatus:Connect(function(status)
        if not again.Parent then
            connection:Disconnect()
            return
        end
        if status.phase == "voting" then
            UI.setButtonText(again, string.format("Play again %d/%d", status.count, status.total))
        elseif status.phase == "returning" then
            counting = false
            UI.setButtonText(back, "Back to island")
            UI.setButtonEnabled(again, false)
            UI.setButtonEnabled(back, false)
        elseif status.phase == "returnFailed" then
            -- 传送失败，留一个能再试的按钮
            UI.setButtonText(back, "Try again")
            UI.setButtonEnabled(back, true)
        elseif status.phase == "playing" then
            connection:Disconnect()
            config.cleanup()
        end
    end)
end

-- config: parent 结果卡片；bottom 距卡片底边的像素；countdown 房间模式的倒数秒数；cleanup 拆对局界面的函数
function ResultActions.create(config)
    if ReplicatedStorage:GetAttribute(HubContract.MODE_ATTRIBUTE) == HubContract.MODE_HUB then
        createHubButtons(config)
    else
        createRoomButton(config)
    end
end

-- 屏幕上有没有大世界模式的结果页按钮。中途中止的对局没有结果页，由 HubClient 自己给提示。
function ResultActions.isShowingHubButtons()
    return currentHubButton ~= nil and currentHubButton:IsDescendantOf(game)
end

return ResultActions
