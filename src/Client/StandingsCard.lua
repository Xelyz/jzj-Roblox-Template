-- StandingsCard - 多人对局的结果页：按名次列出每个人，人多时能滚动，底部是「再来一局 / 回小岛」。

local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.ClientUIUtils)
local ResultActions = require(script.Parent.ResultActions)

local StandingsCard = {}

local ROW_HEIGHT, ROW_GAP = 36, 5
local MAX_VISIBLE = 9

-- value 显示在右边，含义写在 caption；名次相同时按 entries 里的先后
export type Entry = { userId: number, name: string, rank: number, value: string, isMe: boolean }

local function createRow(parent, order: number, entry: Entry)
    local Colors, Fonts = UI.Colors, UI.Fonts
    local won = entry.rank == 1
    local frame = UI.createFrame({
        name = "Standing" .. order,
        parent = parent,
        size = UDim2.new(1, -14, 0, ROW_HEIGHT),
        backgroundColor = if entry.isMe then Color3.fromRGB(214, 230, 248) else Colors.PaperDark,
        corner = true,
        layoutOrder = order,
    })
    UI.addStroke(frame, if won then 3 else 1.5, if won then Colors.HoneyDark else Colors.Outline)
    local function text(name, x, size, value, textSize, font, alignment)
        UI.createLabel({
            name = name,
            parent = frame,
            position = UDim2.fromOffset(x, 0),
            size = size,
            text = value,
            textSize = textSize,
            font = font,
            textXAlignment = alignment,
            truncate = true,
            textWrapped = false,
        })
    end
    text("Rank", 12, UDim2.new(0, 44, 1, 0), "#" .. entry.rank, 21, Fonts.Display, Enum.TextXAlignment.Left)
    UI.createAvatarImage({
        parent = frame,
        userId = entry.userId,
        position = UDim2.fromOffset(60, 4),
        size = UDim2.fromOffset(28, 28),
        imagePadding = 1,
    })
    text("Name", 98, UDim2.new(1, -220, 1, 0), entry.name .. (if entry.isMe then " (You)" else ""), 18, Fonts.Bold, Enum.TextXAlignment.Left)
    text("Value", 0, UDim2.new(1, -14, 1, 0), entry.value, 21, Fonts.Display, Enum.TextXAlignment.Right)
end

-- config: parent（ScreenGui）, caption, entries, cleanup
function StandingsCard.create(config: { parent: Instance, caption: string, entries: { Entry }, cleanup: () -> () })
    local Colors, Fonts = UI.Colors, UI.Fonts
    local order: { [Entry]: number } = {}
    local mine, winners = nil, 0
    for index, entry in config.entries do
        order[entry] = index
        mine = if entry.isMe then entry else mine
        winners += if entry.rank == 1 then 1 else 0
    end
    local entries = table.clone(config.entries)
    table.sort(entries, function(a, b)
        return if a.rank ~= b.rank then a.rank < b.rank else order[a] < order[b]
    end)
    local title, accent = "#" .. (if mine then tostring(mine.rank) else "-"), Colors.Red
    if mine and mine.rank == 1 then
        title, accent = if winners == 1 then "You Win!" else "Shared Win!", Colors.Green
    end

    local overlay = Instance.new("TextButton")
    overlay.Name = "ResultOverlay"
    overlay.Size = UDim2.fromScale(1, 1)
    overlay.BackgroundColor3 = Colors.Shadow
    overlay.BackgroundTransparency = 1
    overlay.Text = ""
    overlay.AutoButtonColor = false
    overlay.Selectable = false
    overlay.ZIndex = 100
    overlay.Parent = config.parent
    TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()

    local listHeight = math.min(#entries, MAX_VISIBLE) * (ROW_HEIGHT + ROW_GAP) + 6
    local card, container = UI.createPanel({
        name = "ResultCard",
        parent = UI.createStage(overlay),
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.new(0.5, 0, 0.5, -10),
        size = UDim2.fromOffset(560, 190 + listHeight),
        depth = 8,
        cornerRadius = UDim.new(0, 22),
    })
    local ribbon = UI.createFrame({
        name = "Ribbon",
        parent = card,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.fromScale(0.5, 0),
        size = UDim2.fromOffset(380, 76),
        backgroundColor = accent,
        corner = true,
        cornerRadius = UDim.new(0, 18),
        stroke = true,
        strokeThickness = 3,
    })
    UI.createLabel({
        name = "ResultTitle",
        parent = ribbon,
        text = title,
        textSize = 48,
        font = Fonts.Display,
        textColor = UI.textColorFor(accent),
    })
    UI.createLabel({
        name = "Caption",
        parent = card,
        anchorPoint = Vector2.new(1, 0),
        position = UDim2.new(1, -52, 0, 44),
        size = UDim2.fromOffset(220, 20),
        text = config.caption,
        textSize = 15,
        font = Fonts.Bold,
        textColor = Colors.InkSoft,
        textXAlignment = Enum.TextXAlignment.Right,
    })
    local list = UI.createScrollingFrame({
        name = "Standings",
        parent = card,
        position = UDim2.fromOffset(28, 68),
        size = UDim2.new(1, -56, 0, listHeight),
        backgroundTransparency = 1,
        listLayout = true,
        listPadding = UDim.new(0, ROW_GAP),
    })
    -- 描边画在行的外侧，上面留一点免得被裁掉
    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, 3)
    padding.PaddingBottom = UDim.new(0, 3)
    padding.Parent = list
    for index, entry in entries do
        createRow(list, index, entry)
    end

    local pop = Instance.new("UIScale")
    pop.Scale = 0.85
    pop.Parent = container
    TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

    ResultActions.create({ parent = card, bottom = 20, cleanup = config.cleanup })
end

return StandingsCard
