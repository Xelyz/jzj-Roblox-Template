-- FeedbackButton - 打开 Roblox 官方反馈弹窗的按钮。
-- 玩家写的内容在 Creator Hub 的 Audience > Feedback 里看。同一体验的所有 Place 共用一张表，
-- 表里不分 Place，所以用 notice 提醒玩家写明是哪个游戏。
-- 官方弹窗在 Studio 里不工作，要发布后在 Roblox 客户端里试。
--
-- 用法：
--   FeedbackButton.create({ parent = stage, position = ..., size = ..., notice = "Please mention ..." })

local SocialService = game:GetService("SocialService")

local UI = require(script.Parent.ClientUIUtils)

local FeedbackButton = {}

local NOTICE_SECONDS = 8

-- config: parent、anchorPoint、position、size；notice 打开弹窗时显示的提示
function FeedbackButton.create(config)
    local button
    button = UI.createButton({
        name = "FeedbackButton",
        parent = config.parent,
        anchorPoint = config.anchorPoint,
        position = config.position,
        size = config.size,
        text = "Feedback",
        textSize = 24,
        backgroundColor = UI.Colors.Sand,
        onClick = function()
            UI.setButtonEnabled(button, false) -- 弹窗关闭前不能再点
            UI.showToast(config.notice, "info", NOTICE_SECONDS)
            -- 等到玩家提交、关掉弹窗或超时才返回；没有资格的玩家由官方弹窗说明，不报错
            local ok, err = pcall(function()
                SocialService:PromptFeedbackSubmissionAsync()
            end)
            if not ok then
                warn("[FeedbackButton] " .. tostring(err))
                UI.showToast("Feedback is not available right now", "error", 4)
            end
            UI.setButtonEnabled(button, true)
        end,
    })
    return button
end

return FeedbackButton
