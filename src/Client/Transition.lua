-- Transition - 通用界面转场
-- 流程：效果遮住屏幕 → 执行切换函数 → 效果收起。转场期间拦截点击，停留较久时显示加载点。
--
-- 切换界面：
--   Transition.run(function() ...销毁旧界面、创建新界面... end)
--   Transition.run(fn, { waitForNext = true })  -- 切换后保持遮挡，直到下一次 run（或超时）
-- 遮挡动画期间多次调用 run，函数按调用顺序在全遮住时依次执行；已经遮住时调用则立即执行。
--
-- 自定义效果：宿主游戏调用 Transition.setEffect(effect)。effect 是一张表：
--   effect.init(layer)          可选。设置效果时调用一次，layer 是铺满屏幕的空 Frame，可在里面预建元素
--   effect.cover(layer, ctx)    播放遮挡动画，返回动画时长（秒）。时长结束时屏幕必须完全被遮住
--   effect.reveal(layer, ctx)   播放收起动画，返回动画时长（秒）。时长结束时 layer 内不应再挡住画面
--   effect.destroy(layer)       可选。换效果前调用，用来断开连接；layer 的子节点由框架清空
--   effect.fillColor            可选。全遮住的停留期间，框架在 layer 上铺一层这个颜色，盖住效果自身的缝隙
-- ctx.alive() 在这次动画被新动画打断后返回 false，延迟执行的回调应先检查它。
-- 收起动画中途可能被新的遮挡打断，此时直接调用 cover，效果要能从任意中间态接上。
local Transition = {}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.ClientUIUtils)
local Colors = UI.Colors

local LocalPlayer = Players.LocalPlayer

local MIN_HOLD = 0.08       -- 全遮住后最少停留（秒）
local WAIT_TIMEOUT = 3      -- waitForNext 的最长等待
local DOTS_DELAY = 0.25     -- 停留超过这个时间才显示加载点

local screenGui = nil
local layer = nil
local fill = nil
local blocker = nil
local dots = nil

local effect = nil
local state = "idle"        -- idle | covering | covered | revealing
local queue = {}
local generation = 0
local waitingForNext = false
local holdStartedAt = 0

-- ===============================
-- 默认效果：一张纸面从右侧推入盖住桌面，收起时继续向左推出
-- ===============================

local function createDefaultEffect()
    local SLIDE_TIME = 0.32
    local sheet

    return {
        fillColor = Colors.Paper,

        init = function(root)
            sheet = Instance.new("Frame")
            sheet.Name = "Sheet"
            sheet.Size = UDim2.new(1, 0, 1, 0)
            sheet.Position = UDim2.new(1, 0, 0, 0)
            sheet.BackgroundColor3 = Colors.Paper
            sheet.BorderSizePixel = 0
            sheet.Parent = root

            -- 前缘的墨线和投影，像一张推过来的卡片
            local edge = Instance.new("Frame")
            edge.Name = "Edge"
            edge.AnchorPoint = Vector2.new(1, 0)
            edge.Size = UDim2.new(0, 6, 1, 0)
            edge.BackgroundColor3 = Colors.Ink
            edge.BorderSizePixel = 0
            edge.Parent = sheet

            local shadow = Instance.new("Frame")
            shadow.Name = "Shadow"
            shadow.AnchorPoint = Vector2.new(1, 0)
            shadow.Position = UDim2.new(0, -6, 0, 0)
            shadow.Size = UDim2.new(0, 24, 1, 0)
            shadow.BackgroundColor3 = Colors.Shadow
            shadow.BackgroundTransparency = 0.6
            shadow.BorderSizePixel = 0
            shadow.Parent = sheet
            local gradient = Instance.new("UIGradient")
            gradient.Transparency = NumberSequence.new(1, 0)
            gradient.Parent = shadow
        end,

        cover = function()
            -- 已完全推出到左侧时，回到右侧重新推入；否则从当前位置折返
            if sheet.Position.X.Scale <= -1 then
                sheet.Position = UDim2.new(1, 0, 0, 0)
            end
            TweenService:Create(sheet, TweenInfo.new(SLIDE_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Position = UDim2.new(0, 0, 0, 0),
            }):Play()
            return SLIDE_TIME
        end,

        reveal = function()
            -- 墨线和投影在纸面左侧，要多走一段才完全离开屏幕
            TweenService:Create(sheet, TweenInfo.new(SLIDE_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Position = UDim2.new(-1, -40, 0, 0),
            }):Play()
            return SLIDE_TIME
        end,
    }
end

-- ===============================
-- 框架
-- ===============================

local function ensureScreen()
    if screenGui and screenGui.Parent then
        return
    end
    screenGui = UI.createScreen("TransitionGui", { DisplayOrder = 900 })

    -- 效果层
    layer = Instance.new("Frame")
    layer.Name = "EffectLayer"
    layer.Size = UDim2.new(1, 0, 1, 0)
    layer.BackgroundTransparency = 1
    layer.ZIndex = 1
    layer.Parent = screenGui

    -- 全遮住时的纯色底
    fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.new(1, 0, 1, 0)
    fill.BorderSizePixel = 0
    fill.Visible = false
    fill.ZIndex = 2
    fill.Parent = screenGui

    -- 转场期间拦截点击
    blocker = Instance.new("TextButton")
    blocker.Name = "Blocker"
    blocker.Size = UDim2.new(1, 0, 1, 0)
    blocker.BackgroundTransparency = 1
    blocker.Text = ""
    blocker.AutoButtonColor = false
    blocker.Visible = false
    blocker.ZIndex = 3
    blocker.Parent = screenGui

    -- 中心加载点
    dots = Instance.new("Frame")
    dots.Name = "Dots"
    dots.AnchorPoint = Vector2.new(0.5, 0.5)
    dots.Position = UDim2.new(0.5, 0, 0.5, 0)
    dots.Size = UDim2.new(0, 108, 0, 40)
    dots.BackgroundColor3 = Colors.Paper
    dots.ZIndex = 10
    dots.Visible = false
    dots.Parent = screenGui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = dots
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 3
    stroke.Color = Colors.Ink
    stroke.Parent = dots
    for i = 1, 3 do
        local dot = Instance.new("Frame")
        dot.Name = "Dot" .. i
        dot.AnchorPoint = Vector2.new(0.5, 0.5)
        dot.Position = UDim2.new(0.5, (i - 2) * 26, 0.5, 0)
        dot.Size = UDim2.new(0, 12, 0, 12)
        dot.BackgroundColor3 = Colors.Ink
        dot.ZIndex = 11
        dot.Parent = dots
        local dotCorner = Instance.new("UICorner")
        dotCorner.CornerRadius = UDim.new(1, 0)
        dotCorner.Parent = dot
    end

    screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    if effect.init then
        effect.init(layer)
    end
end

local function makeContext(gen)
    return {
        alive = function()
            return gen == generation
        end,
    }
end

local function callEffect(name, gen)
    local fn = effect[name]
    if not fn then return 0 end
    local ok, result = pcall(fn, layer, makeContext(gen))
    if not ok then
        warn("[Transition] effect." .. name .. " failed: " .. tostring(result))
        return 0
    end
    return tonumber(result) or 0
end

local function startDots(gen)
    task.spawn(function()
        task.wait(DOTS_DELAY)
        if gen ~= generation or state ~= "covered" then return end
        dots.Visible = true
        local i = 0
        while gen == generation and state == "covered" do
            i += 1
            for k = 1, 3 do
                local dot = dots:FindFirstChild("Dot" .. k)
                if dot then
                    local active = (i % 3) + 1 == k
                    dot.Size = active and UDim2.new(0, 16, 0, 16) or UDim2.new(0, 12, 0, 12)
                    dot.BackgroundColor3 = active and Colors.HoneyDark or Colors.Ink
                end
            end
            task.wait(0.18)
        end
    end)
end

local function runSwitch(fn)
    local ok, err = pcall(fn)
    if not ok then
        warn("[Transition] switch failed: " .. tostring(err))
    end
end

local function holdThenReveal(gen)
    task.spawn(function()
        while gen == generation do
            local elapsed = os.clock() - holdStartedAt
            if elapsed >= MIN_HOLD and (not waitingForNext or elapsed >= WAIT_TIMEOUT) then
                break
            end
            task.wait()
        end
        if gen ~= generation then return end

        waitingForNext = false
        state = "revealing"
        dots.Visible = false
        fill.Visible = false
        local duration = callEffect("reveal", gen)
        task.wait(duration)
        if gen ~= generation then return end
        state = "idle"
        blocker.Visible = false
    end)
end

local function startCover()
    generation += 1
    local gen = generation
    state = "covering"
    ensureScreen()
    blocker.Visible = true

    local duration = callEffect("cover", gen)
    task.delay(duration, function()
        if gen ~= generation then return end
        state = "covered"
        holdStartedAt = os.clock()
        if effect.fillColor then
            fill.BackgroundColor3 = effect.fillColor
            fill.Visible = true
        end
        while #queue > 0 do
            runSwitch(table.remove(queue, 1))
        end
        startDots(gen)
        holdThenReveal(gen)
    end)
end

function Transition.run(fn, options)
    local waitForNext = options and options.waitForNext or false

    if state == "covered" then
        -- 已遮住：直接执行，并重新计算停留时间
        waitingForNext = waitForNext
        holdStartedAt = os.clock()
        runSwitch(fn)
        return
    end

    table.insert(queue, fn)
    waitingForNext = waitForNext
    if state ~= "covering" then
        -- idle 或 revealing：从当前状态重新遮住
        startCover()
    end
end

-- 替换转场效果；传 nil 恢复默认效果。转场进行中调用时，等当前转场结束再换。
function Transition.setEffect(newEffect)
    task.spawn(function()
        while state ~= "idle" do
            task.wait()
        end
        if layer then
            if effect.destroy then
                pcall(effect.destroy, layer)
            end
            layer:ClearAllChildren()
        end
        effect = newEffect or createDefaultEffect()
        if layer and effect.init then
            effect.init(layer)
        end
    end)
end

-- 轻量入场：不遮屏，新界面的画布从略小、略低处弹到原位。用于菜单之间的普通切换。
-- 大转场进行中时界面本就被遮住，不再播放。
local POP_TIME = 0.24
local POP_SCALE = 0.94
local POP_OFFSET = 18

function Transition.pop(screenGui)
    if not screenGui or state ~= "idle" then
        return
    end
    local info = TweenInfo.new(POP_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    for _, stage in ipairs(screenGui:GetChildren()) do
        -- 只处理 UI.createStage 建的画布：动画改倍率，屏幕适配仍由画布自己计算
        local multiplier = stage:IsA("GuiObject") and stage:FindFirstChild("ScaleMultiplier")
        if multiplier and multiplier:IsA("NumberValue") then
            local fitPosition = stage.Position
            multiplier.Value = POP_SCALE
            stage.Position = fitPosition + UDim2.fromOffset(0, POP_OFFSET)
            TweenService:Create(multiplier, info, { Value = 1 }):Play()
            TweenService:Create(stage, info, { Position = fitPosition }):Play()
        end
    end
end

function Transition.isActive()
    return state ~= "idle"
end

effect = createDefaultEffect()

return Transition
