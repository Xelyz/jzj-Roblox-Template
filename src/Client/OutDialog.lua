-- OutDialog - 多人局里被淘汰后弹出：留下观战还是先离开。

local UI = require(script.Parent.ClientUIUtils)
local FocusButton = require(script.Parent.FocusButton)

local OutDialog = {}

-- parent 是对局的 ScreenGui。返回关掉它的函数
function OutDialog.open(config: { parent: Instance, title: string, onLeave: () -> () }): () -> ()
    local overlay = Instance.new("TextButton")
    overlay.Name = "OutDialog"
    overlay.Size = UDim2.fromScale(1, 1)
    overlay.BackgroundColor3 = UI.Colors.Shadow
    overlay.BackgroundTransparency = 0.45
    overlay.Text = ""
    overlay.AutoButtonColor = false
    overlay.Selectable = false
    overlay.ZIndex = 80
    overlay.Parent = config.parent
    local function close()
        overlay:Destroy()
    end

    local card = UI.createPanel({
        name = "Card",
        parent = UI.createStage(overlay),
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.fromScale(0.5, 0.5),
        size = UDim2.fromOffset(520, 270),
        depth = 8,
        cornerRadius = UDim.new(0, 22),
    })
    UI.createLabel({
        name = "Title",
        parent = card,
        text = config.title,
        position = UDim2.fromOffset(20, 28),
        size = UDim2.new(1, -40, 0, 56),
        textSize = 44,
        font = UI.Fonts.Display,
    })
    UI.createLabel({
        name = "Note",
        parent = card,
        text = "Leaving now also takes you out of your party.",
        position = UDim2.fromOffset(20, 92),
        size = UDim2.new(1, -40, 0, 30),
        textSize = 19,
        textColor = UI.Colors.InkSoft,
    })
    local function button(name, text, color, anchorX, offset, onClick)
        return UI.createButton({
            name = name,
            parent = card,
            anchorPoint = Vector2.new(anchorX, 1),
            position = UDim2.new(0.5, offset, 1, -28),
            size = UDim2.fromOffset(216, 66),
            text = text,
            textSize = 24,
            backgroundColor = color,
            onClick = function()
                close()
                onClick()
            end,
        })
    end
    FocusButton(button("WatchButton", "Watch", UI.Colors.Green, 1, -8, function() end))
    button("LeaveButton", "Leave", UI.Colors.Sand, 0, 8, config.onLeave)
    return close
end

return OutDialog
