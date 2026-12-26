-- HpBar - 血条：底槽、色条和写在上面的数字。剩一半以上绿色，四分之一以上黄色，再少红色。
--
--   local bar = HpBar.new({ parent = card, max = 100, size = UDim2.fromOffset(160, 20), textSize = 14 })
--   bar:set(60, true) -- true 时慢慢掉

local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.ClientUIUtils)

local HpBar = {}
HpBar.__index = HpBar

local DRAIN = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

export type Config = {
    parent: Instance,
    max: number,
    size: UDim2,
    textSize: number,
    position: UDim2?,
    anchorPoint: Vector2?,
    format: ((hp: number) -> string)?, -- 条上写什么，默认「60 HP」
}

local function defaultFormat(hp: number): string
    return hp .. " HP"
end

function HpBar.new(config: Config)
    local round = UDim.new(1, 0)
    local track = UI.createFrame({
        name = "HpBar",
        parent = config.parent,
        anchorPoint = config.anchorPoint,
        position = config.position,
        size = config.size,
        backgroundColor = UI.Colors.PaperDeep,
        corner = true,
        cornerRadius = round,
        stroke = true,
        strokeThickness = 1.5,
    })
    local fill = UI.createFrame({
        name = "Fill",
        parent = track,
        size = UDim2.fromScale(1, 1),
        backgroundColor = UI.Colors.Green,
        corner = true,
        cornerRadius = round,
        zIndex = 2,
    })
    local label = UI.createLabel({
        name = "Hp",
        parent = track,
        text = "",
        textSize = config.textSize,
        font = UI.Fonts.Bold,
        zIndex = 3,
    })
    return setmetatable({ max = config.max, format = config.format or defaultFormat, fill = fill, label = label }, HpBar)
end

function HpBar:_color(hp: number): Color3
    local ratio = hp / self.max
    return if ratio > 0.5 then UI.Colors.Green elseif ratio > 0.25 then UI.Colors.Honey else UI.Colors.Red
end

function HpBar:set(hp: number, animate: boolean?)
    local ratio = math.clamp(hp / self.max, 0, 1)
    local goal = { Size = UDim2.fromScale(ratio, 1), BackgroundColor3 = self:_color(hp) }
    self.label.Text = self.format(hp)
    self.fill.Visible = hp > 0 or animate == true
    if animate then
        TweenService:Create(self.fill, DRAIN, goal):Play()
    else
        self.fill.Size, self.fill.BackgroundColor3 = goal.Size, goal.BackgroundColor3
    end
end

return HpBar
