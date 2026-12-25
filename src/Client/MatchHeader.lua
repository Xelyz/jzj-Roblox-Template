-- MatchHeader - 对局界面顶部中间的回合和倒计时。

local RunService = game:GetService("RunService")

local UI = require(script.Parent.ClientUIUtils)

local MatchHeader = {}
MatchHeader.__index = MatchHeader

local URGENT = 10 -- 剩余秒数不多于它时变红

-- position 是上沿中点
function MatchHeader.new(parent, position: UDim2)
    local self = setmetatable({ deadline = nil }, MatchHeader)
    self.pill = UI.createFrame({
        name = "Header",
        parent = parent,
        anchorPoint = Vector2.new(0.5, 0),
        position = position,
        size = UDim2.fromOffset(250, 48),
        backgroundColor = UI.Colors.Paper,
        corner = true,
        cornerRadius = UDim.new(1, 0),
        stroke = true,
        strokeThickness = 3,
    })
    self.title = UI.createLabel({
        name = "Round",
        parent = self.pill,
        text = "",
        textSize = 26,
        font = UI.Fonts.Heavy,
    })
    self.timer = UI.createLabel({
        name = "Timer",
        parent = self.pill,
        position = UDim2.fromScale(0.58, 0),
        size = UDim2.fromScale(0.36, 1),
        text = "",
        textSize = 28,
        font = UI.Fonts.Display,
    })
    self.connection = RunService.Heartbeat:Connect(function()
        self:_tick()
    end)
    return self
end

function MatchHeader:_tick()
    if self.deadline then
        local seconds = math.max(0, math.ceil(self.deadline - workspace:GetServerTimeNow()))
        self.timer.Text = string.format("%d:%02d", seconds // 60, seconds % 60)
        self.timer.TextColor3 = if seconds <= URGENT then UI.Colors.TextRed else UI.Colors.Ink
    end
end

-- 没有截止时间时只显示回合，居中
function MatchHeader:set(round: number, deadline: number?)
    self.deadline = deadline
    self.title.Text = "Round " .. round
    self.title.Size = UDim2.fromScale(if deadline then 0.62 else 1, 1)
    self.timer.Visible = deadline ~= nil
end

function MatchHeader:destroy()
    self.connection:Disconnect()
end

return MatchHeader
