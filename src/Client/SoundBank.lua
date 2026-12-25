-- SoundBank - 按名字播放一组音效。用法：
--   local play = SoundBank({ card = { id = "rbxassetid://1", volume = 0.5 } })
--   play("card")
-- 建的时候就开始加载素材，免得第一声迟到。id 为空字符串的不出声，方便素材还没上传时先接好。

local SoundService = game:GetService("SoundService")

type Sound = { id: string, volume: number }

return function(sounds: { [string]: Sound }): (string) -> ()
    local output = Instance.new("AudioDeviceOutput")
    output.Name = "SoundBankOutput"
    output.Parent = SoundService

    local players: { [string]: AudioPlayer } = {}
    for name, sound in sounds do
        if sound.id ~= "" then
            local player = Instance.new("AudioPlayer")
            player.Name = name
            player.Asset = sound.id
            player.Volume = sound.volume
            local wire = Instance.new("Wire")
            wire.SourceInstance = player
            wire.TargetInstance = output
            wire.Parent = player
            player.Parent = SoundService
            players[name] = player
        end
    end

    return function(name: string)
        assert(sounds[name], "unknown sound " .. name)
        local player = players[name]
        if player then
            player.TimePosition = 0
            player:Play()
        end
    end
end
