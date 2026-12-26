-- ResultCard - 双人对局的结果页：胜负、一句原因、两行战绩，底部是「再来一局 / 回小岛」。

local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.ClientUIUtils)
local ResultActions = require(script.Parent.ResultActions)

local ResultCard = {}

export type Row = { userId: number, name: string, won: boolean, text: string }

local function createRow(parent, order: number, entry: Row)
    local Colors = UI.Colors
    local frame = UI.createFrame({
        name = "Standing" .. order,
        parent = parent,
        size = UDim2.new(1, -8, 0, 60),
        backgroundColor = if entry.won then Color3.fromRGB(252, 232, 180) else Colors.PaperDark,
        corner = true,
        cornerRadius = UDim.new(0, 12),
        layoutOrder = order,
    })
    UI.addStroke(frame, if entry.won then 3 else 1.5, if entry.won then Colors.HoneyDark else Colors.Outline)
    UI.createAvatarImage({
        parent = frame,
        userId = entry.userId,
        position = UDim2.fromOffset(12, 8),
        size = UDim2.fromOffset(44, 44),
    })
    UI.createLabel({
        parent = frame,
        position = UDim2.fromOffset(68, 0),
        size = UDim2.new(1, -270, 1, 0),
        text = entry.name,
        textSize = 20,
        font = UI.Fonts.Bold,
        textXAlignment = Enum.TextXAlignment.Left,
        truncate = true,
        textWrapped = false,
    })
    UI.createPill({
        parent = frame,
        anchorPoint = Vector2.new(1, 0.5),
        position = UDim2.new(1, -14, 0.5, 0),
        size = UDim2.fromOffset(150, 34),
        text = entry.text,
        textSize = 18,
        backgroundColor = if entry.won then Colors.Honey else Colors.Paper,
    })
end

-- config: parent（ScreenGui）, won, draw（平局，优先于 won）, subtitle, rows（赢家会排在前面）, cleanup
function ResultCard.create(config: { parent: Instance, won: boolean, draw: boolean?, subtitle: string, rows: { Row }, cleanup: () -> () })
    local Colors, Fonts = UI.Colors, UI.Fonts
    local title, accent = "You Lose", Colors.Red
    if config.draw then
        title, accent = "Draw", Colors.Honey
    elseif config.won then
        title, accent = "You Win!", Colors.Green
    end

    local overlay = Instance.new("TextButton")
    overlay.Name = "ResultOverlay"
    overlay.Size = UDim2.fromScale(1, 1)
    overlay.BackgroundColor3 = Colors.Shadow
    overlay.BackgroundTransparency = 1
    overlay.Text = ""
    overlay.AutoButtonColor = false
    overlay.ZIndex = 100
    overlay.Parent = config.parent
    TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()

    local card, container = UI.createPanel({
        name = "ResultCard",
        parent = UI.createStage(overlay),
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.fromScale(0.5, 0.5),
        size = UDim2.fromOffset(560, 400),
        depth = 8,
        cornerRadius = UDim.new(0, 22),
    })
    local ribbon = UI.createFrame({
        name = "Ribbon",
        parent = card,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.fromScale(0.5, 0),
        size = UDim2.fromOffset(380, 82),
        backgroundColor = accent,
        corner = true,
        cornerRadius = UDim.new(0, 18),
        stroke = true,
        strokeThickness = 3,
    })
    UI.createLabel({
        name = "ResultTitle",
        parent = ribbon,
        position = UDim2.fromOffset(12, 5),
        size = UDim2.new(1, -24, 1, -10),
        text = title,
        textSize = 52,
        font = Fonts.Display,
        textColor = UI.textColorFor(accent),
    })
    UI.createLabel({
        name = "Subtitle",
        parent = card,
        position = UDim2.fromOffset(16, 52),
        size = UDim2.new(1, -32, 0, 32),
        text = config.subtitle,
        textSize = 20,
        font = Fonts.Bold,
        textColor = Colors.InkSoft,
    })
    local list = UI.createFrame({
        name = "Standings",
        parent = card,
        position = UDim2.fromOffset(28, 96),
        size = UDim2.new(1, -56, 0, 140),
        backgroundTransparency = 1,
    })
    UI.addList(list, { padding = 10, horizontalAlignment = Enum.HorizontalAlignment.Center })
    for index, entry in config.rows do
        createRow(list, if entry.won then 0 else index, entry)
    end

    local pop = Instance.new("UIScale")
    pop.Scale = 0.85
    pop.Parent = container
    TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

    ResultActions.create({ parent = card, bottom = 24, cleanup = config.cleanup })
end

return ResultCard
