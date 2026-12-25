-- TablePieces - 桌面上的基本图形：居中摆放的方块、圆点、勾、圆底数字，和按座位分的玩家颜色。

local UI = require(script.Parent.ClientUIUtils)

local TablePieces = {}

TablePieces.READY = Color3.fromRGB(62, 142, 84)

-- 按座位循环，座位 1 是自己
local PLAYER_COLORS = {
    Color3.fromRGB(242, 179, 61), Color3.fromRGB(79, 139, 214), Color3.fromRGB(216, 96, 74), Color3.fromRGB(93, 174, 91),
    Color3.fromRGB(160, 110, 200), Color3.fromRGB(70, 180, 180), Color3.fromRGB(232, 130, 170), Color3.fromRGB(150, 160, 60),
    Color3.fromRGB(110, 120, 220), Color3.fromRGB(230, 130, 50), Color3.fromRGB(120, 90, 70), Color3.fromRGB(130, 150, 165),
}

function TablePieces.playerColor(seat: number): Color3
    return PLAYER_COLORS[(seat - 1) % #PLAYER_COLORS + 1]
end

-- 以 position 为中心的圆角矩形。position 是 Vector2（相对父级左上角的像素）或 UDim2
function TablePieces.box(parent, name: string, position: any, size: Vector2, color: Color3, radius: number?, line: number?, lineColor: Color3?): Frame
    local frame = UI.createFrame({
        name = name,
        parent = parent,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = if typeof(position) == "Vector2" then UDim2.fromOffset(position.X, position.Y) else position,
        size = UDim2.fromOffset(size.X, size.Y),
        backgroundColor = color,
    })
    if radius then
        UI.addCorner(frame, UDim.new(0, radius))
    end
    if line then
        UI.addStroke(frame, line, lineColor)
    end
    return frame
end

function TablePieces.dot(parent, name: string, position: any, radius: number, color: Color3, line: number?, lineColor: Color3?): Frame
    return TablePieces.box(parent, name, position, Vector2.new(radius * 2, radius * 2), color, radius, line, lineColor)
end

-- 绿色圆底的勾：选好了
function TablePieces.tick(parent, position: any): Frame
    local badge = TablePieces.dot(parent, "Ready", position, 12, TablePieces.READY, 2.5)
    for _, stroke in { { Vector2.new(8.3, 14.2), 7, 45 }, { Vector2.new(13.9, 11.8), 13, -45 } } do
        TablePieces.box(badge, "Stroke", stroke[1], Vector2.new(stroke[2], 3), Color3.new(1, 1, 1), 1).Rotation = stroke[3]
    end
    return badge
end

-- 圆底数字，返回圆底和文字
function TablePieces.numberDot(parent, name: string, position: any, radius: number, color: Color3, textColor: Color3, line: number?)
    local dot = TablePieces.dot(parent, name, position, radius, color, line)
    local label = UI.createLabel({
        name = "Number",
        parent = dot,
        text = "",
        textSize = math.round(radius * 1.32),
        font = UI.Fonts.Display,
        textColor = textColor,
        zIndex = 2,
    })
    return dot, label
end

return TablePieces
