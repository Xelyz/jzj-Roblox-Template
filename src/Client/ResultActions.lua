-- ResultActions - 结果页底部的按钮，各游戏共用。
-- 「Play again」和「Back to island」，所有人都选再来一局才重开。
-- 排位局没有再来一局，那个位置显示等级分变化。卡片正下方另有一个「Feedback」。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubContract = require(script.Parent.Parent.HubContract)
local Config = require(script.Parent.Parent.Config)
local SignalManager = require(script.Parent.Parent.SignalManager)
local FeedbackButton = require(script.Parent.FeedbackButton)
local UI = require(script.Parent.ClientUIUtils)

local ResultActions = {}

local currentBackButton = nil -- 结果页上的「回小岛」按钮，界面拆掉后 Parent 为空

-- 占「Play again」的位置显示 "Elo 1016 (+16)"；分数由服务端写在玩家属性上，可能比结果页晚到
local function createRatingLabel(config)
    local player = Players.LocalPlayer
    local label = UI.createLabel({
        name = "RatingLabel",
        parent = config.parent,
        anchorPoint = Vector2.new(1, 1),
        position = UDim2.new(0.5, -8, 1, -config.bottom),
        size = UDim2.new(0, 230, 0, 66),
        text = "",
        textSize = 28,
        font = UI.Fonts.Display,
    })
    local function refresh()
        local rating = player:GetAttribute(HubContract.RATING_ATTRIBUTE)
        local change = player:GetAttribute(HubContract.RATING_CHANGE_ATTRIBUTE)
        if rating and change then
            label.Text = string.format("Elo %d (%+d)", rating, change)
            label.TextColor3 = change < 0 and UI.Colors.TextRed or UI.Colors.TextGreen
        end
    end
    for _, attribute in { HubContract.RATING_ATTRIBUTE, HubContract.RATING_CHANGE_ATTRIBUTE } do
        local connection = player:GetAttributeChangedSignal(attribute):Connect(refresh)
        label.Destroying:Connect(function()
            connection:Disconnect()
        end)
    end
    refresh()
end

-- config: parent 结果卡片；bottom 距卡片底边的像素；cleanup 拆对局界面的函数
function ResultActions.create(config)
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

    -- 放在卡片外面：名次最多时卡片高 518，下方还剩约 100
    FeedbackButton.create({
        parent = config.parent,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 1, 26),
        size = UDim2.new(0, 180, 0, 60),
        notice = string.format('Please mention "%s" in your feedback', Config.game.name),
    })

    currentBackButton = back
    if ReplicatedStorage:GetAttribute(HubContract.RANKED_ATTRIBUTE) then
        again.Visible = false
        createRatingLabel(config)
    end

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

-- 屏幕上有没有结果页按钮。中途中止的对局没有结果页，由 HubClient 自己给提示。
function ResultActions.isShowing()
    return currentBackButton ~= nil and currentBackButton:IsDescendantOf(game)
end

return ResultActions
