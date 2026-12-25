-- ActionBar - 牌桌下方轮到自己时的一排操作。整排只会交出一次操作：按下确认类按钮后全部停用。
-- 用法：
--   local bar = ActionBar.new(parent, UDim2.fromOffset(640, 634), 78, { 70, 92, 70, 170 })
--   bar:button(4, "Go", color, function() end, { final = true })
-- 下标是第几格；final 的按钮按过就停用整排。

local UI = require(script.Parent.ClientUIUtils)

local ActionBar = {}
ActionBar.__index = ActionBar

local GAP = 14

-- position 是整排上沿的中点，widths 是各格的宽度
function ActionBar.new(parent, position: UDim2, height: number, widths: { number })
    local lefts, total = {}, 0
    for index, width in widths do
        lefts[index] = total
        total += width + GAP
    end
    local frame = UI.createFrame({
        name = "ActionBar",
        parent = parent,
        anchorPoint = Vector2.new(0.5, 0),
        position = position,
        size = UDim2.fromOffset(total - GAP, height),
        backgroundTransparency = 1,
    })
    return setmetatable({ frame = frame, height = height, widths = widths, lefts = lefts, sent = false }, ActionBar)
end

function ActionBar:button(slot: number, text: string, color: Color3, onClick: () -> (), options: { final: boolean?, textSize: number? }?)
    local settings = options or {} :: any
    return UI.createButton({
        name = text,
        parent = self.frame,
        position = UDim2.fromOffset(self.lefts[slot], 0),
        size = UDim2.fromOffset(self.widths[slot], self.height),
        text = text,
        textSize = settings.textSize or 30,
        backgroundColor = color,
        cornerRadius = UDim.new(0, 16),
        depth = 6,
        onClick = function()
            if self.sent then
                return
            end
            if settings.final then
                self:close()
            end
            onClick()
        end,
    })
end

-- 显示数字的格子
function ActionBar:number(slot: number, text: string): TextLabel
    local label = UI.createLabel({
        name = "Number",
        parent = self.frame,
        position = UDim2.fromOffset(self.lefts[slot], 0),
        size = UDim2.fromOffset(self.widths[slot], self.height - 6),
        text = text,
        textSize = 46,
        font = UI.Fonts.Display,
        backgroundColor = UI.Colors.Paper,
        corner = true,
        cornerRadius = UDim.new(0, 16),
    })
    UI.addStroke(label, 2)
    return label
end

-- 停用整排
function ActionBar:close()
    self.sent = true
    for _, child in self.frame:GetChildren() do
        if child:IsA("TextButton") then
            UI.setButtonEnabled(child, false)
        end
    end
end

function ActionBar:destroy()
    self.frame:Destroy()
end

return ActionBar
