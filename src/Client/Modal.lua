-- Modal - 居中的大面板：遮罩、标题、关闭按钮。点空白处或 X 关闭。
--
--   local modal = Modal.create({ name = "Rules", parent = stage, title = "Rules", maxSize = Vector2.new(780, 600) })
--   往 modal.body 里放内容（标题栏占顶部约 70 像素），然后 modal.setOpen(true)

local GuiService = game:GetService("GuiService")

local UI = require(script.Parent.ClientUIUtils)
local PanelMotion = require(script.Parent.PanelMotion)

local Modal = {}

export type Config = {
    name: string,
    parent: Instance, -- 设计画布（UI.createStage）或铺满屏幕的界面
    title: string,
    maxSize: Vector2,
    zIndex: number?, -- 默认 20
    onOpen: (() -> ())?,
}

function Modal.create(config: Config)
    -- 遮住整个屏幕，点空白处关闭
    local overlay = Instance.new("TextButton")
    overlay.Name = config.name
    overlay.Size = UDim2.fromScale(1, 1)
    overlay.BackgroundColor3 = UI.Colors.Shadow
    overlay.BackgroundTransparency = 0.4
    overlay.BorderSizePixel = 0
    overlay.Text = ""
    overlay.AutoButtonColor = false
    overlay.ZIndex = config.zIndex or 20
    overlay.Parent = config.parent

    local body, panel = UI.createPanel({
        name = "Panel",
        parent = overlay,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.new(0.5, 0, 0.5, 14),
        size = UDim2.new(1, -60, 1, -80),
    })
    local limit = Instance.new("UISizeConstraint")
    limit.MaxSize = config.maxSize
    limit.Parent = panel
    body.Active = true -- 点面板空白处不关闭

    local title = UI.createLabel({
        name = "Title",
        parent = body,
        text = config.title,
        position = UDim2.new(0, 24, 0, 12),
        size = UDim2.new(1, -110, 0, 48),
        textSize = 36,
        font = UI.Fonts.Display,
        textXAlignment = Enum.TextXAlignment.Left,
        zIndex = 3,
    })
    local close = UI.createButton({
        name = "CloseButton",
        parent = body,
        anchorPoint = Vector2.new(1, 0),
        position = UDim2.new(1, -16, 0, 12),
        size = UDim2.new(0, 52, 0, 50),
        text = "X",
        textSize = 24,
        backgroundColor = UI.Colors.Red,
        zIndex = 3,
    })

    local motion = PanelMotion.create({ panel = panel, hidden = UDim2.fromScale(0.5, 1.5), backdrop = overlay })
    local modal = { body = body, limit = limit, title = title, isOpen = motion.isOpen }
    local touchControls = true

    function modal.setOpen(open: boolean)
        if open == motion.isOpen() then
            return
        end
        motion.setOpen(open)
        -- 手机上的摇杆和跳跃键会盖住面板；关闭时恢复成打开前的样子
        if open then
            touchControls = GuiService.TouchControlsEnabled
            GuiService.TouchControlsEnabled = false
            if config.onOpen then
                config.onOpen()
            end
        else
            GuiService.TouchControlsEnabled = touchControls
        end
    end

    local function dismiss()
        modal.setOpen(false)
    end
    close.MouseButton1Click:Connect(dismiss)
    overlay.Activated:Connect(dismiss)
    return modal
end

return Modal
