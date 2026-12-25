-- FlipCard - 一张能翻面、移动、选中的牌。牌面画什么由游戏的 draw 决定。
-- style: { width, height, radius, faceColor, backColor, lift（选中时抬多高）,
--   draw(content: Frame, value: any?)  value 为空时画背面 }

local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.ClientUIUtils)

local FlipCard = {}
FlipCard.__index = FlipCard

local HALF_FLIP = 0.09

export type Style = {
    width: number, height: number, radius: number, faceColor: Color3, backColor: Color3, lift: number,
    draw: (content: Frame, value: any?) -> (),
}

local function toPosition(spot: Vector2): UDim2
    return UDim2.fromOffset(spot.X, spot.Y)
end

-- spot 是牌的中心
function FlipCard.new(style: Style, parent, spot: Vector2, value: any?)
    local button = Instance.new("TextButton")
    button.Name = "Card"
    button.AnchorPoint = Vector2.new(0.5, 0.5)
    button.Position = toPosition(spot)
    button.Size = UDim2.fromOffset(style.width, style.height)
    button.Text = ""
    button.AutoButtonColor = false
    button.BorderSizePixel = 0
    button.ZIndex = 4
    button.Active = false
    button.Selectable = false
    UI.addCorner(button, UDim.new(0, style.radius))
    local scale = Instance.new("UIScale")
    scale.Parent = button
    local self = setmetatable({
        style = style,
        button = button,
        scale = scale,
        stroke = UI.addStroke(button, 2.5),
        spot = spot,
        value = nil :: any?,
        content = nil :: Frame?,
    }, FlipCard)
    self:setValue(value)
    button.Parent = parent
    return self
end

function FlipCard:setValue(value: any?)
    if self.content then
        self.content:Destroy()
    end
    local style = self.style
    self.value = value
    self.button.BackgroundColor3 = if value ~= nil then style.faceColor else style.backColor
    self.content = UI.createFrame({
        name = "Content",
        parent = self.button,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.fromScale(0.5, 0.5),
        size = UDim2.fromOffset(style.width, style.height),
        backgroundTransparency = 1,
    })
    style.draw(self.content, value)
end

-- 翻面，做完返回
function FlipCard:flip(value: any?)
    local style = self.style
    self.content.Visible = false
    TweenService:Create(self.button, TweenInfo.new(HALF_FLIP, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
        Size = UDim2.fromOffset(4, style.height),
    }):Play()
    task.wait(HALF_FLIP)
    self:setValue(value)
    self.content.Visible = false
    TweenService:Create(self.button, TweenInfo.new(HALF_FLIP, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
        Size = UDim2.fromOffset(style.width, style.height),
    }):Play()
    task.wait(HALF_FLIP)
    self.content.Visible = true
end

-- 不等动作做完
function FlipCard:moveTo(spot: Vector2, duration: number, change: { scale: number?, rotation: number?, easing: Enum.EasingDirection? }?)
    local options = change or {} :: any
    self.spot = spot
    local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, options.easing or Enum.EasingDirection.Out)
    TweenService:Create(self.button, info, {
        Position = toPosition(spot),
        Rotation = options.rotation or 0,
    }):Play()
    if options.scale then
        TweenService:Create(self.scale, info, { Scale = options.scale }):Play()
    end
end

function FlipCard:setSelected(selected: boolean)
    self.stroke.Color = if selected then UI.Colors.Honey else UI.Colors.Outline
    self.stroke.Thickness = if selected then 5 else 2.5
    TweenService:Create(self.button, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = toPosition(self.spot - Vector2.new(0, if selected then self.style.lift else 0)),
    }):Play()
end

-- 能不能点；手柄也跟着能不能选中
function FlipCard:setActive(active: boolean)
    self.button.Active = active
    self.button.Selectable = active
end

function FlipCard:destroy()
    self.button:Destroy()
end

return FlipCard
