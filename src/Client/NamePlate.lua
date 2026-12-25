-- NamePlate - 座位旁的名牌：头像、名字，右边一个数字（分数、体力）。淘汰后变灰，数字换成 OUT。

local UI = require(script.Parent.ClientUIUtils)
local TablePieces = require(script.Parent.TablePieces)

local NamePlate = {}
NamePlate.__index = NamePlate

local GONE = Color3.fromRGB(150, 134, 116)

export type Person = { userId: number, name: string, color: Color3 }

-- position 是名牌中心；compact：太窄放不下名字，只留头像和数字
function NamePlate.new(parent, position: Vector2, size: Vector2, person: Person, compact: boolean?)
    local self = setmetatable({ compact = compact == true, out = false }, NamePlate)
    self.frame = TablePieces.box(parent, "NamePlate", position, size, UI.Colors.PaperDark, 9, 2.5)
    local avatar = size.Y + 2
    UI.createAvatarImage({
        parent = self.frame,
        userId = person.userId,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.new(0, 4, 0.5, 0),
        size = UDim2.fromOffset(avatar, avatar),
        backgroundColor = person.color,
        strokeThickness = 2.5,
        imagePadding = 1,
    })
    local left = avatar / 2 + 7
    local valueWidth = if compact then 30 else 36
    local playerName = UI.createLabel({
        name = "PlayerName",
        parent = self.frame,
        position = UDim2.fromOffset(left, 0),
        size = UDim2.new(1, -left - valueWidth - 4, 1, 0),
        text = person.name,
        textSize = 17,
        font = UI.Fonts.Heavy,
        textXAlignment = Enum.TextXAlignment.Left,
        textWrapped = false,
        truncate = true,
    })
    playerName.Visible = not compact
    self.value = UI.createLabel({
        name = "Value",
        parent = self.frame,
        anchorPoint = Vector2.new(1, 0),
        position = UDim2.new(1, -7, 0, 0),
        size = UDim2.new(0, valueWidth, 1, 0),
        textSize = if compact then 17 else 22,
        font = UI.Fonts.Display,
        textXAlignment = Enum.TextXAlignment.Right,
        textWrapped = false,
    })
    return self
end

function NamePlate:setValue(value: number, color: Color3?)
    if not self.out then
        self.value.Text = tostring(value)
        self.value.TextColor3 = color or UI.Colors.Ink
    end
end

function NamePlate:setOut()
    self.out = true
    self.frame.BackgroundColor3 = GONE
    self.value.Text = "OUT"
    self.value.TextSize = if self.compact then 13 else 15
    self.value.TextColor3 = UI.Colors.Ink
end

return NamePlate
