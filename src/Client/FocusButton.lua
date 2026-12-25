-- FocusButton - 用手柄时，界面出现就选中第一个按钮。

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

return function(button: GuiButton)
    local input = UserInputService.PreferredInput
    if input == Enum.PreferredInput.Gamepad or input == Enum.PreferredInput.MicroGamepad then
        GuiService.SelectedObject = button
    end
end
