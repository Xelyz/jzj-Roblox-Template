-- StandingsGame - 多人名次局的客户端组装：收状态，开对局界面，淘汰提示，名次结果页，把操作发给服务端。
-- 配合服务端的 TimedMatch + StandingsResult。对局界面本身由游戏的 createView 给。

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local LocalPlayer = Players.LocalPlayer

local UI = require(script.Parent.ClientUIUtils)
local Config = require(script.Parent.Parent.Config)
local MatchState = require(script.Parent.MatchStateClient)
local OutDialog = require(script.Parent.OutDialog)
local SignalManager = require(script.Parent.Parent.SignalManager)
local StandingsCard = require(script.Parent.StandingsCard)
local Transition = require(script.Parent.Transition)

local StandingsGame = {}

-- config:
--   canvas: Vector2  对局界面的设计尺寸
--   resultCaption: string  结果页右侧数值的含义
--   resultValue(player, finalView): string
--   timeoutText: string  超时代选时的提示
--   createView(view config)  返回 { update(view), destroy() }；view config 见下面的 createView 调用
-- 视图里的 players 每项要有 id、rank、outRound
-- 连好事件后由游戏自己调 TemplateJZJ.ClientReady()
function StandingsGame.start(config)
    local PlayerInput = SignalManager.GetRemote("PlayerInput")
    local myId = tostring(LocalPlayer.UserId)
    -- 桌上已经列出所有人，右上角的玩家列表会挡住座位
    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

    local match = nil -- 当前一局的界面：{ gui, view, closeOut }
    local names = {} -- [id] = 名字。提前离开的人也要能显示，所以见到就记下

    local function nameOf(id: string): string
        local player = Players:GetPlayerByUserId(tonumber(id) :: number)
        if player then
            names[id] = player.DisplayName
        end
        return names[id] or "Player"
    end

    local function send(input)
        local matchId = MatchState.GetMatchId()
        if matchId then
            PlayerInput:FireServer({ matchId = matchId, input = input })
        end
    end

    local function leave()
        send({ type = "leave" })
    end

    -- 拆对局界面，保持遮挡直到下一个界面出现
    local function cleanup()
        MatchState.Clear()
        local old = match
        match = nil
        if old then
            old.view:destroy()
            Transition.run(function()
                old.gui:Destroy()
            end, { waitForNext = true })
        end
    end

    local function showResult(gui, final)
        local entries = {}
        for _, player in final.players do
            table.insert(entries, {
                userId = tonumber(player.id),
                name = nameOf(player.id),
                rank = player.rank,
                value = config.resultValue(player, final),
                isMe = player.id == myId,
            })
        end
        StandingsCard.create({ parent = gui, caption = config.resultCaption, entries = entries, cleanup = cleanup })
    end

    local function openMatch(firstView)
        local gui = UI.createScreen("GameGui")
        local content = UI.createFrame({
            name = "Content",
            parent = UI.createStage(gui),
            anchorPoint = Vector2.new(0.5, 0.5),
            position = UDim2.fromScale(0.5, 0.5),
            size = UDim2.fromOffset(config.canvas.X, config.canvas.Y),
            backgroundTransparency = 1,
        })
        local opened = { gui = gui, view = nil, closeOut = nil }
        opened.view = config.createView({
            content = content,
            view = firstView,
            myId = myId,
            rules = Config.game,
            nameOf = nameOf,
            send = send,
            onLeave = leave,
            onTimedOut = function()
                UI.showToast(config.timeoutText, "warning", 3)
            end,
            onOut = function(rank: number)
                opened.closeOut = OutDialog.open({
                    parent = gui,
                    title = string.format("You're out! #%d", rank),
                    onLeave = leave,
                })
            end,
            onFinished = function(final)
                if opened.closeOut then
                    opened.closeOut()
                end
                showResult(gui, final)
            end,
        })
        -- 先隐藏，转场遮住屏幕后再显示
        gui.Enabled = false
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
        Transition.run(function()
            gui.Enabled = true
        end)
        return opened
    end

    SignalManager.GetRemote("GameStateUpdate"):Connect(function(data)
        if type(data) ~= "table" or data.matchId ~= MatchState.GetMatchId() then
            return
        end
        if not match then
            match = openMatch(data.view)
        end
        match.view:update(data.view)
    end)

    SignalManager.GetRemote("MatchStarted"):Connect(function(data)
        MatchState.SetMatchId(data.matchId)
    end)

    SignalManager.GetRemote("GameAborted"):Connect(function(data)
        if data.matchId ~= MatchState.GetMatchId() then
            return
        end
        cleanup()
        if data.message then
            UI.showToast(data.message, "warning", 3)
        end
    end)
end

return StandingsGame
