-- MatchHeader - 对局界面顶部的回合和倒计时。

local RunService = game:GetService("RunService")

local UI = require(script.Parent.ClientUIUtils)

local MatchHeader = {}
MatchHeader.__index = MatchHeader

local URGENT = 10 -- 剩余秒数不多于它时变红

-- 窄的一种：上面一块只有倒计时，下面一块写回合和 note，给两侧座位让地方
local function createStacked(self, parent, position: UDim2, note: string)
    local function block(name: string, y: number, height: number, color: Color3)
        return UI.createFrame({
            name = name,
            parent = parent,
            anchorPoint = Vector2.new(0.5, 0),
            position = position + UDim2.fromOffset(0, y),
            size = UDim2.fromOffset(122, height),
            backgroundColor = color,
            corner = true,
            cornerRadius = UDim.new(0, 10),
            stroke = true,
            strokeThickness = 3,
        })
    end
    self.pill = block("Header", 0, 48, UI.Colors.Paper)
    self.timer = UI.createLabel({ name = "Timer", parent = self.pill, text = "", textSize = 30, font = UI.Fonts.Display })
    self.title = UI.createLabel({
        name = "Round",
        parent = block("HeaderNote", 53, 42, UI.Colors.PaperDark),
        text = "",
        textSize = 17,
        font = UI.Fonts.Heavy,
    })
end

-- position 是上沿中点。note 不为空时用窄的一种
function MatchHeader.new(parent, position: UDim2, note: string?)
    local self = setmetatable({ deadline = nil, note = note }, MatchHeader)
    self.connection = RunService.Heartbeat:Connect(function()
        self:_tick()
    end)
    if note then
        createStacked(self, parent, position, note)
        return self
    end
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
    if self.note then
        self.title.Text = "Round " .. round .. "\n" .. self.note
        if not deadline then
            self.timer.Text = "Reveal"
            self.timer.TextColor3 = UI.Colors.Ink
        end
        return
    end
    self.title.Text = "Round " .. round
    self.title.Size = UDim2.fromScale(if deadline then 0.62 else 1, 1)
    self.timer.Visible = deadline ~= nil
end

-- 不写回合，改写一句话（如 “Your turn”），胶囊加宽。只用于宽的一种
function MatchHeader:setText(text: string, deadline: number?)
    self:set(0, deadline)
    self.pill.Size = UDim2.fromOffset(400, 48)
    self.title.Text = text
    self.title.Size = UDim2.fromScale(if deadline then 0.72 else 1, 1)
    self.timer.Position = UDim2.fromScale(0.72, 0)
    self.timer.Size = UDim2.fromScale(0.26, 1)
end

function MatchHeader:destroy()
    self.connection:Disconnect()
end

return MatchHeader
