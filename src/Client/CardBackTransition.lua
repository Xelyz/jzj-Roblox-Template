-- CardBackTransition - 转场效果，交给 Transition.setEffect 使用。
-- 一张大牌的牌背从右边推进来盖住屏幕，再从左边抽走。

local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.ClientUIUtils)

local COVER_TIME, REVEAL_TIME = 0.32, 0.34
local RIGHT, LEFT = UDim2.fromScale(1.05, 0), UDim2.fromScale(-1.05, 0)

return function(backColor: Color3, lineColor: Color3)
    local card

    local function slide(from: UDim2, to: UDim2, duration: number, direction): number
        card.Position = from
        TweenService:Create(card, TweenInfo.new(duration, Enum.EasingStyle.Quad, direction), { Position = to }):Play()
        return duration
    end

    return {
        fillColor = backColor,

        init = function(layer)
            card = UI.createFrame({
                name = "CardBack",
                parent = layer,
                position = RIGHT,
                size = UDim2.fromScale(1, 1),
                backgroundColor = backColor,
                stroke = true,
                strokeThickness = 6,
            })
            local line = UI.createFrame({
                name = "Line",
                parent = card,
                position = UDim2.fromOffset(28, 28),
                size = UDim2.new(1, -56, 1, -56),
                backgroundTransparency = 1,
                corner = true,
                cornerRadius = UDim.new(0, 26),
            })
            UI.addStroke(line, 6, lineColor)
        end,

        cover = function()
            return slide(RIGHT, UDim2.fromScale(0, 0), COVER_TIME, Enum.EasingDirection.Out)
        end,

        reveal = function()
            return slide(UDim2.fromScale(0, 0), LEFT, REVEAL_TIME, Enum.EasingDirection.In)
        end,
    }
end
