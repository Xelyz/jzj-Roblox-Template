-- PanelMotion - 面板开关动画：从屏幕边滑进来，关闭时滑回去。
-- 只改位置、不缩放，按 AbsoluteSize 算排版的面板不会在动画途中反复重排。
--
--   local motion = PanelMotion.create({ panel = panel, hidden = UDim2.new(0.5, 0, 1.5, 0) })
--   motion.setOpen(true)
--   motion.setOpen(false, function() ...完全收起后... end)

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local PanelMotion = {}

local OPEN = TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

-- config:
--   panel    要滑动的面板，创建时的 Position 就是打开后的位置
--   hidden   收起时的 Position，要完全在屏幕外
--   backdrop 可选，面板的父级遮罩，跟着淡入淡出；创建时的透明度就是打开后的透明度
function PanelMotion.create(config)
    local panel = config.panel
    local backdrop = config.backdrop
    local root = backdrop or panel
    local shownPosition = panel.Position
    local shownTransparency = backdrop and backdrop.BackgroundTransparency
    local isOpen = false

    root.Visible = false
    panel.Position = config.hidden
    if backdrop then
        backdrop.BackgroundTransparency = 1
    end

    local motion = {}

    -- 开始关闭就算关了，不等动画放完
    function motion.isOpen(): boolean
        return isOpen
    end

    function motion.setOpen(open: boolean, onClosed: (() -> ())?)
        if open == isOpen then
            return
        end
        isOpen = open
        root.Interactable = open -- 正在收起的面板不再响应点击
        if open then
            root.Visible = true
        end

        local info = if GuiService.ReducedMotionEnabled then TweenInfo.new(0) elseif open then OPEN else CLOSE
        if backdrop then
            TweenService:Create(backdrop, info, { BackgroundTransparency = if open then shownTransparency else 1 }):Play()
        end
        local slide = TweenService:Create(panel, info, { Position = if open then shownPosition else config.hidden })
        slide.Completed:Once(function(state)
            -- 收起途中又被打开时，这条动画会被新的顶掉（Cancelled）
            if state ~= Enum.PlaybackState.Completed or open then
                return
            end
            root.Visible = false
            if onClosed then
                onClosed()
            end
        end)
        slide:Play()
    end

    return motion
end

return PanelMotion
