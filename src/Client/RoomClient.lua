-- RoomClient - 房间系统客户端模块（主菜单、房间列表、房间内界面）
local M = {}

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local SignalManager = require(script.Parent.Parent.SignalManager)

-- 远程事件
local RoomCreateRequest = SignalManager.GetRemote("RoomCreateRequest")
local RoomJoinRequest = SignalManager.GetRemote("RoomJoinRequest")
local RoomLeaveRequest = SignalManager.GetRemote("RoomLeaveRequest")
local RoomStartGame = SignalManager.GetRemote("RoomStartGame")
local RoomPlayerUpdate = SignalManager.GetRemote("RoomPlayerUpdate")
local RoomPlayerReady = SignalManager.GetRemote("RoomPlayerReady")
local GetRoomList = SignalManager.GetRemoteFunction("GetRoomList")
local MatchStarted = SignalManager.GetRemote("MatchStarted")
local ReturnToRoomRequest = SignalManager.GetRemote("ReturnToRoomRequest")

local ClientMatchState = require(script.Parent.MatchStateClient)
local LeaderboardClient = require(script.Parent.LeaderboardClient)
local UI = require(script.Parent.ClientUIUtils)
local Transition = require(script.Parent.Transition)
local Config = require(script.Parent.Parent.Config)

local Colors = UI.Colors
local Fonts = UI.Fonts

-- UI状态管理
local currentUI = nil
local currentRoomData = nil
local updateRoomDisplay = nil

local showRoomList
local showRoomInterface

-- 清理当前UI
local function cleanupCurrentUI()
    if currentUI then
        currentUI:Destroy()
        currentUI = nil
    end
    updateRoomDisplay = nil
end

-- 创建一个界面根节点：ScreenGui > Stage。背景由 BackgroundManager 提供。
local function createScreenRoot(name)
    local screenGui = UI.createScreen(name)
    local stage = UI.createStage(screenGui)
    stage.Name = "BackgroundFrame"
    return screenGui, stage
end

-- 界面顶部的大标题和副标题
local function createPageHeading(parent, title, subtitle)
    UI.createLabel({
        name = "TitleLabel",
        parent = parent,
        text = title,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 0, 24),
        size = UDim2.new(1, -240, 0, 60),
        textSize = 50,
        font = Fonts.Display,
        textColor = Colors.Paper,
        textScaled = true,
    })
    if subtitle then
        return UI.createLabel({
            name = "SubtitleLabel",
            parent = parent,
            text = subtitle,
            anchorPoint = Vector2.new(0.5, 0),
            position = UDim2.new(0.5, 0, 0, 84),
            size = UDim2.new(1, -240, 0, 26),
            textSize = 20,
            font = Fonts.Medium,
            textColor = Colors.PaperDeep,
        })
    end
    return nil
end

-- 显示排行榜界面
local function showLeaderboard()
    cleanupCurrentUI()
    LeaderboardClient.ShowLeaderboard()
end

-- ===============================
-- 主菜单
-- ===============================

-- 主菜单右侧留给宿主游戏的展示位。宿主监听 MainMenuCreated，或在启动时查找
-- PlayerGui.RoomSystemGui 下名为 MenuShowcase 的 Frame，在里面画自己的游戏插图。
local MainMenuCreated = SignalManager.GetBindable("MainMenuCreated")

-- 带描边和硬阴影的大标题字
local function createDisplayText(config)
    local holder = UI.createFrame({
        name = config.name or "DisplayText",
        parent = config.parent,
        anchorPoint = config.anchorPoint,
        position = config.position,
        size = config.size,
        backgroundTransparency = 1,
        layoutOrder = config.layoutOrder,
    })
    local depth = config.depth or 6
    for _, layer in ipairs({ "Shadow", "Face" }) do
        local isShadow = layer == "Shadow"
        local label = UI.createLabel({
            name = layer,
            parent = holder,
            text = config.text,
            position = UDim2.new(0, 0, 0, isShadow and depth or 0),
            size = UDim2.new(1, 0, 1, 0),
            textSize = config.textSize,
            textScaled = true,
            font = Fonts.Display,
            textColor = isShadow and Colors.Shadow or config.textColor,
            textXAlignment = config.textXAlignment,
            zIndex = isShadow and 1 or 2,
        })
        if isShadow then
            label.TextTransparency = 0.45
        end
        local stroke = Instance.new("UIStroke")
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
        stroke.Thickness = config.strokeThickness or 4
        stroke.Color = Colors.Ink
        stroke.Transparency = isShadow and 0.45 or 0
        stroke.Parent = label
    end
    return holder
end

local function buildMainMenu()
    cleanupCurrentUI()

    local screenGui, stage = createScreenRoot("RoomSystemGui")
    currentUI = screenGui

    -- 左栏：标题、标语、菜单按钮
    local column = UI.createFrame({
        name = "MenuColumn",
        parent = stage,
        anchorPoint = Vector2.new(0, 0.5),
        position = UDim2.new(0, 96, 0.5, 0),
        size = UDim2.new(0, 520, 0, 600),
        backgroundTransparency = 1,
    })
    UI.addList(column, { padding = 0, verticalAlignment = Enum.VerticalAlignment.Center })

    createDisplayText({
        name = "TitleLabel",
        parent = column,
        text = Config.game.name,
        size = UDim2.new(1, 0, 0, 200),
        textSize = 104,
        textColor = Colors.Honey,
        textXAlignment = Enum.TextXAlignment.Left,
        strokeThickness = 5,
        depth = 8,
        layoutOrder = 1,
    })

    local tagline = Config.game.tagline
    if tagline and tagline ~= "" then
        UI.createLabel({
            name = "TaglineLabel",
            parent = column,
            text = tagline,
            size = UDim2.new(1, 0, 0, 64),
            textSize = 26,
            font = Fonts.Bold,
            textColor = Colors.PaperDeep,
            textXAlignment = Enum.TextXAlignment.Left,
            textYAlignment = Enum.TextYAlignment.Top,
            layoutOrder = 2,
        })
    end

    UI.createFrame({
        name = "Gap",
        parent = column,
        size = UDim2.new(1, 0, 0, 24),
        backgroundTransparency = 1,
        layoutOrder = 3,
    })

    local buttonList = UI.createFrame({
        name = "CenterPanel",
        parent = column,
        size = UDim2.new(0, 400, 0, 0),
        backgroundTransparency = 1,
        layoutOrder = 4,
    })
    buttonList.AutomaticSize = Enum.AutomaticSize.Y
    UI.addList(buttonList, { padding = 14 })

    local buttons = {
        {
            name = "CreateRoomButton",
            text = "Create Room",
            backgroundColor = Colors.Honey,
            size = UDim2.new(1, 0, 0, 84),
            textSize = 36,
            depth = 7,
            onClick = function()
                RoomCreateRequest:FireServer()
            end,
        },
        {
            name = "JoinRoomButton",
            text = "Join Room",
            backgroundColor = Colors.Blue,
            onClick = function()
                showRoomList()
            end,
        },
        {
            name = "LeaderboardButton",
            text = "Leaderboard",
            backgroundColor = Colors.Paper,
            onClick = function()
                showLeaderboard()
            end,
        },
    }

    for index, buttonConfig in ipairs(buttons) do
        buttonConfig.parent = buttonList
        buttonConfig.size = buttonConfig.size or UDim2.new(1, 0, 0, 68)
        buttonConfig.textSize = buttonConfig.textSize or 28
        buttonConfig.depth = buttonConfig.depth or 6
        buttonConfig.layoutOrder = index
        UI.createButton(buttonConfig)
    end

    -- 右侧：宿主游戏的展示位
    local showcase = UI.createFrame({
        name = "MenuShowcase",
        parent = stage,
        anchorPoint = Vector2.new(1, 0.5),
        position = UDim2.new(1, -80, 0.5, 0),
        size = UDim2.new(0, 560, 0, 560),
        backgroundTransparency = 1,
    })

    -- 左下角玩家名牌
    local badge = UI.createPanel({
        name = "PlayerBadge",
        parent = stage,
        anchorPoint = Vector2.new(0, 1),
        position = UDim2.new(0, 24, 1, -20),
        size = UDim2.new(0, 280, 0, 70),
        depth = 4,
        cornerRadius = UDim.new(0, 35),
    })
    UI.createAvatarImage({
        parent = badge,
        userId = LocalPlayer.UserId,
        position = UDim2.new(0, 6, 0, 5),
        size = UDim2.new(0, 56, 0, 56),
        zIndex = 3,
    })
    UI.createLabel({
        name = "PlayerName",
        parent = badge,
        text = LocalPlayer.DisplayName,
        position = UDim2.new(0, 72, 0, 8),
        size = UDim2.new(1, -90, 0, 26),
        textSize = 20,
        font = Fonts.Bold,
        textXAlignment = Enum.TextXAlignment.Left,
        truncate = true,
        textWrapped = false,
        zIndex = 3,
    })
    UI.createLabel({
        name = "PlayerHandle",
        parent = badge,
        text = "@" .. LocalPlayer.Name,
        position = UDim2.new(0, 72, 0, 34),
        size = UDim2.new(1, -90, 0, 20),
        textSize = 15,
        textColor = Colors.InkSoft,
        textXAlignment = Enum.TextXAlignment.Left,
        truncate = true,
        textWrapped = false,
        zIndex = 3,
    })

    screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    MainMenuCreated:Fire(showcase)
end

local function createMainMenu()
    buildMainMenu()
    Transition.pop(currentUI)
end

-- ===============================
-- 房间列表
-- ===============================

local MAX_LIST_AVATARS = 5

-- 创建房间列表项
local function createRoomListItem(parent, roomData, index)
    local isFull = roomData.playerCount >= roomData.maxPlayers

    local roomItem = UI.createFrame({
        name = "RoomItem",
        parent = parent,
        size = UDim2.new(1, -8, 0, 88),
        backgroundColor = index % 2 == 0 and Colors.PaperDark or Colors.Paper,
        corner = true,
        cornerRadius = UDim.new(0, 12),
        stroke = true,
        layoutOrder = index,
    })

    -- 房间名称与房主
    local infoFrame = UI.createFrame({
        name = "InfoFrame",
        parent = roomItem,
        size = UDim2.new(0.38, 0, 1, 0),
        position = UDim2.new(0, 18, 0, 0),
        backgroundTransparency = 1,
    })
    UI.createLabel({
        name = "NameLabel",
        text = roomData.name,
        parent = infoFrame,
        size = UDim2.new(1, 0, 0, 30),
        position = UDim2.new(0, 0, 0, 14),
        textSize = 24,
        font = Fonts.Display,
        textXAlignment = Enum.TextXAlignment.Left,
        truncate = true,
        textWrapped = false,
    })
    local hostName = roomData.host and (roomData.host.displayName or roomData.host.name) or "—"
    UI.createLabel({
        name = "HostLabel",
        text = "Host: " .. hostName,
        parent = infoFrame,
        size = UDim2.new(1, 0, 0, 22),
        position = UDim2.new(0, 0, 0, 48),
        textSize = 17,
        textColor = Colors.InkSoft,
        textXAlignment = Enum.TextXAlignment.Left,
        truncate = true,
        textWrapped = false,
    })

    -- 玩家头像，房主头像用蜂蜜色描边
    local avatarFrame = UI.createFrame({
        name = "AvatarFrame",
        parent = roomItem,
        size = UDim2.new(0, 260, 0, 52),
        position = UDim2.new(0.42, 0, 0.5, -26),
        backgroundTransparency = 1,
    })
    UI.addList(avatarFrame, {
        direction = Enum.FillDirection.Horizontal,
        padding = -10,
        verticalAlignment = Enum.VerticalAlignment.Center,
    })
    for i, playerData in ipairs(roomData.players) do
        if i > MAX_LIST_AVATARS then
            UI.createPill({
                name = "MoreLabel",
                parent = avatarFrame,
                text = "+" .. (#roomData.players - MAX_LIST_AVATARS),
                size = UDim2.new(0, 52, 0, 30),
                layoutOrder = i,
            })
            break
        end
        local avatar = UI.createAvatarImage({
            parent = avatarFrame,
            userId = playerData.userId,
            size = UDim2.new(0, 50, 0, 50),
            layoutOrder = i,
            zIndex = MAX_LIST_AVATARS - i + 2,
        })
        if roomData.host and playerData.userId == roomData.host.userId then
            UI.setAvatarRing(avatar, Colors.HoneyDark, 3)
        end
    end

    -- 人数
    UI.createPill({
        name = "PlayerCountLabel",
        parent = roomItem,
        text = string.format("%d / %d", roomData.playerCount, roomData.maxPlayers),
        anchorPoint = Vector2.new(1, 0.5),
        position = UDim2.new(1, -170, 0.5, 0),
        size = UDim2.new(0, 84, 0, 32),
        textSize = 18,
        backgroundColor = isFull and Colors.PaperDeep or Colors.Honey,
    })

    -- 加入按钮
    local joinButton = UI.createButton({
        name = "JoinButton",
        parent = roomItem,
        anchorPoint = Vector2.new(1, 0.5),
        position = UDim2.new(1, -16, 0.5, 2),
        size = UDim2.new(0, 136, 0, 58),
        textSize = 24,
        text = isFull and "Full" or "Join",
        backgroundColor = Colors.Blue,
        onClick = function()
            RoomJoinRequest:FireServer(roomData.id)
        end,
    })
    if isFull then
        UI.setButtonEnabled(joinButton, false)
    end
end

local function buildRoomList()
    cleanupCurrentUI()

    local screenGui, stage = createScreenRoot("RoomListGui")
    currentUI = screenGui

    local subtitle = createPageHeading(stage, "Room List", "Loading rooms...")

    local listPanel = UI.createPanel({
        name = "ListPanel",
        parent = stage,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 0, 128),
        size = UDim2.new(0, 900, 1, -250),
    })

    local listFrame = UI.createScrollingFrame({
        name = "RoomListFrame",
        parent = listPanel,
        size = UDim2.new(1, -24, 1, -24),
        position = UDim2.new(0, 12, 0, 12),
        backgroundTransparency = 1,
        listLayout = true,
        listPadding = UDim.new(0, 10),
        zIndex = 3,
    })
    UI.addPadding(listFrame, 4, 4)

    local function showListMessage(name, text, color)
        UI.createLabel({
            name = name,
            text = text,
            parent = listFrame,
            size = UDim2.new(1, 0, 0, 120),
            textSize = 24,
            font = Fonts.Bold,
            textColor = color,
        })
    end

    -- 刷新房间列表
    local function refreshRoomList()
        for _, child in ipairs(listFrame:GetChildren()) do
            if child:IsA("GuiObject") then
                child:Destroy()
            end
        end

        local success, roomList = pcall(function()
            return GetRoomList:Invoke()
        end)
        if not listFrame.Parent then
            return
        end

        if success and roomList then
            if #roomList == 0 then
                subtitle.Text = "No open rooms"
                showListMessage("NoRoomsLabel", "No available rooms. Why not create one?", Colors.InkSoft)
            else
                subtitle.Text = string.format("%d room%s open", #roomList, #roomList == 1 and "" or "s")
                for i, roomData in ipairs(roomList) do
                    createRoomListItem(listFrame, roomData, i)
                end
            end
        else
            subtitle.Text = "Could not reach the server"
            showListMessage("ErrorLabel", "Error loading rooms.", Colors.TextError)
            warn("Failed to get room list:", roomList)
        end
    end

    -- 底部按钮
    local bottomFrame = UI.createFrame({
        name = "BottomFrame",
        parent = stage,
        anchorPoint = Vector2.new(0.5, 1),
        position = UDim2.new(0.5, 0, 1, -28),
        size = UDim2.new(0, 900, 0, 70),
        backgroundTransparency = 1,
    })

    UI.createButton({
        name = "BackButton",
        text = "Back",
        parent = bottomFrame,
        size = UDim2.new(0, 220, 1, 0),
        backgroundColor = Colors.Paper,
        onClick = createMainMenu,
    })

    UI.createButton({
        name = "RefreshButton",
        text = "Refresh",
        parent = bottomFrame,
        anchorPoint = Vector2.new(1, 0),
        position = UDim2.new(1, 0, 0, 0),
        size = UDim2.new(0, 220, 1, 0),
        backgroundColor = Colors.Blue,
        onClick = refreshRoomList,
    })

    screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    -- 列表要等服务器返回，放到后台加载，界面先建好并播放入场动画
    task.spawn(refreshRoomList)
end

function showRoomList()
    buildRoomList()
    Transition.pop(currentUI)
end

-- ===============================
-- 房间内界面
-- ===============================

local function isRoomHost(roomData, userId)
    return roomData.host ~= nil and roomData.host.userId == userId
end

-- 座位卡片底部的状态条
local SEAT_STATUS = {
    host = { text = "HOST", color = Colors.Honey },
    ready = { text = "READY", color = Colors.Green },
    waiting = { text = "NOT READY", color = Colors.PaperDeep },
}

-- 玩家座位卡片：头像、名字，底部状态条。房主金边，自己的头像蓝圈。
local function createPlayerCard(parent, playerData, index, isHost)
    local isSelf = playerData.userId == LocalPlayer.UserId
    local status = isHost and SEAT_STATUS.host or (playerData.isReady and SEAT_STATUS.ready or SEAT_STATUS.waiting)

    local card = UI.createFrame({
        name = "PlayerCard",
        parent = parent,
        backgroundColor = Colors.Paper,
        corner = true,
        cornerRadius = UDim.new(0, 14),
        layoutOrder = index,
    })
    card.ClipsDescendants = true
    UI.addStroke(card, isHost and 4 or 3, isHost and Colors.HoneyDark or Colors.Outline)

    -- 头像
    local avatar = UI.createAvatarImage({
        parent = card,
        userId = playerData.userId,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 0, 16),
        size = UDim2.new(1, -32, 1, -100),
        strokeThickness = 3,
        zIndex = 2,
    })
    if isSelf then
        UI.setAvatarRing(avatar, Colors.Blue, 4)
    end

    -- 名字
    UI.createLabel({
        name = "NameLabel",
        text = playerData.displayName,
        parent = card,
        anchorPoint = Vector2.new(0.5, 1),
        position = UDim2.new(0.5, 0, 1, -42),
        size = UDim2.new(1, -20, 0, 34),
        textSize = 22,
        font = Fonts.Bold,
        textScaled = true,
        truncate = true,
        zIndex = 2,
    })

    -- 底部状态条
    local strip = UI.createFrame({
        name = "StatusStrip",
        parent = card,
        anchorPoint = Vector2.new(0, 1),
        position = UDim2.new(0, 0, 1, 0),
        size = UDim2.new(1, 0, 0, 36),
        backgroundColor = status.color,
        zIndex = 2,
    })
    UI.createFrame({
        name = "StripEdge",
        parent = strip,
        size = UDim2.new(1, 0, 0, 3),
        backgroundColor = isHost and Colors.HoneyDark or Colors.Outline,
        zIndex = 3,
    })
    UI.createLabel({
        name = "ReadyLabel",
        parent = strip,
        text = status.text,
        position = UDim2.new(0, 0, 0, 3),
        size = UDim2.new(1, 0, 1, -3),
        textSize = 18,
        font = Fonts.Display,
        textColor = UI.textColorFor(status.color),
        zIndex = 3,
    })

    -- 自己的卡片右上角标 YOU
    if isSelf then
        UI.createPill({
            name = "YouLabel",
            parent = card,
            text = "YOU",
            anchorPoint = Vector2.new(1, 0),
            position = UDim2.new(1, -8, 0, 8),
            size = UDim2.new(0, 52, 0, 24),
            textSize = 14,
            backgroundColor = Colors.Blue,
            zIndex = 4,
        })
    end
end

-- 空座位：半透明纸面，中间一个虚线感的空头像位
local function createEmptySeat(parent, index)
    local seat = UI.createFrame({
        name = "EmptySeat",
        parent = parent,
        backgroundColor = Colors.Paper,
        backgroundTransparency = 0.82,
        corner = true,
        cornerRadius = UDim.new(0, 14),
        layoutOrder = index,
    })
    UI.addStroke(seat, 3, Colors.PaperDeep, 0.55)

    local slot = UI.createFrame({
        name = "AvatarSlot",
        parent = seat,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 0, 16),
        size = UDim2.new(1, -32, 1, -100),
        backgroundTransparency = 1,
    })
    local circle = UI.createFrame({
        name = "Circle",
        parent = slot,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.new(0.5, 0, 0.5, 0),
        backgroundColor = Colors.Shadow,
        backgroundTransparency = 0.75,
        corner = true,
        cornerRadius = UDim.new(0.5, 0),
    })
    local aspect = Instance.new("UIAspectRatioConstraint")
    aspect.AspectType = Enum.AspectType.FitWithinMaxSize
    aspect.Parent = circle
    UI.addStroke(circle, 3, Colors.PaperDeep, 0.55)
    UI.createLabel({
        name = "PlusLabel",
        parent = circle,
        text = "+",
        size = UDim2.new(1, 0, 1, 0),
        textSize = 56,
        textScaled = true,
        font = Fonts.Display,
        textColor = Colors.PaperDeep,
    }).TextTransparency = 0.4

    UI.createLabel({
        name = "SeatLabel",
        parent = seat,
        text = "Open Seat",
        anchorPoint = Vector2.new(0.5, 1),
        position = UDim2.new(0.5, 0, 1, -24),
        size = UDim2.new(1, -20, 0, 30),
        textSize = 20,
        font = Fonts.Bold,
        textColor = Colors.PaperDeep,
    }).TextTransparency = 0.25
end

local function buildRoomInterface(roomData)
    cleanupCurrentUI()
    currentRoomData = roomData

    local screenGui, stage = createScreenRoot("RoomInterfaceGui")
    currentUI = screenGui

    local maxSeats = math.max(roomData.maxPlayers or Config.game.maxPlayers, 1)
    local columns = math.min(maxSeats, 4)
    local rows = math.ceil(maxSeats / columns)

    -- 顶部：房名牌
    local plate = UI.createPanel({
        name = "RoomPlate",
        parent = stage,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 0, 20),
        size = UDim2.new(0, 560, 0, 96),
        backgroundColor = Colors.Honey,
        depth = 6,
        cornerRadius = UDim.new(0, 18),
    })
    UI.createLabel({
        name = "TitleLabel",
        parent = plate,
        text = roomData.name,
        position = UDim2.new(0, 24, 0, 8),
        size = UDim2.new(1, -48, 0, 46),
        textSize = 38,
        textScaled = true,
        font = Fonts.Display,
        zIndex = 3,
    })
    local subtitle = UI.createLabel({
        name = "SubtitleLabel",
        parent = plate,
        text = "",
        position = UDim2.new(0, 24, 0, 54),
        size = UDim2.new(1, -48, 0, 24),
        textSize = 19,
        font = Fonts.Bold,
        textColor = Colors.Ink,
        zIndex = 3,
    })

    -- 中部：座位面板
    local seatsPanel = UI.createPanel({
        name = "PlayersFrame",
        parent = stage,
        anchorPoint = Vector2.new(0.5, 0),
        position = UDim2.new(0.5, 0, 0, 136),
        size = UDim2.new(0, 1040, 1, -270),
        backgroundColor = Colors.Table,
        strokeColor = Colors.Shadow,
        depth = 6,
        cornerRadius = UDim.new(0, 20),
    })
    -- 桌面毛毡：深色面板内再嵌一层略亮的底
    local felt = UI.createFrame({
        name = "Felt",
        parent = seatsPanel,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.new(0.5, 0, 0.5, 0),
        size = UDim2.new(1, -20, 1, -20),
        backgroundColor = UI.lighten(Colors.Table, 0.06),
        corner = true,
        cornerRadius = UDim.new(0, 14),
        zIndex = 2,
    })
    UI.addStroke(felt, 2, Colors.Shadow, 0.4)

    local seatsFrame = UI.createFrame({
        name = "Seats",
        parent = felt,
        anchorPoint = Vector2.new(0.5, 0.5),
        position = UDim2.new(0.5, 0, 0.5, 0),
        size = UDim2.new(1, -40, 1, -40),
        backgroundTransparency = 1,
        zIndex = 3,
    })
    local grid = Instance.new("UIGridLayout")
    grid.CellPadding = UDim2.new(0, 20, 0, 20)
    grid.CellSize = UDim2.new(1 / columns, -20 * (columns - 1) / columns, 1 / rows, -20 * (rows - 1) / rows)
    grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
    grid.VerticalAlignment = Enum.VerticalAlignment.Center
    grid.SortOrder = Enum.SortOrder.LayoutOrder
    grid.Parent = seatsFrame
    -- 单行座位不要拉得太高
    if rows == 1 then
        local cellLimit = Instance.new("UIAspectRatioConstraint")
        cellLimit.AspectRatio = 0.8
        cellLimit.AspectType = Enum.AspectType.FitWithinMaxSize
        cellLimit.Parent = grid
    end

    -- 底部：离开、状态提示、主操作
    local bottomBar = UI.createFrame({
        name = "ButtonFrame",
        parent = stage,
        anchorPoint = Vector2.new(0.5, 1),
        position = UDim2.new(0.5, 0, 1, -24),
        size = UDim2.new(0, 1040, 0, 80),
        backgroundTransparency = 1,
    })

    local leaveButton = UI.createButton({
        name = "LeaveButton",
        text = "Leave",
        parent = bottomBar,
        anchorPoint = Vector2.new(0, 0.5),
        position = UDim2.new(0, 0, 0.5, 0),
        size = UDim2.new(0, 180, 0, 68),
        textSize = 26,
        backgroundColor = Colors.Red,
        onClick = function()
            RoomLeaveRequest:FireServer()
            createMainMenu()
        end,
    })
    leaveButton:SetAttribute("buttonType", "leave")

    -- 状态提示条
    local hintBody = UI.createPanel({
        name = "HintPanel",
        parent = bottomBar,
        anchorPoint = Vector2.new(0, 0.5),
        position = UDim2.new(0, 200, 0.5, 0),
        size = UDim2.new(0, 480, 0, 64),
        depth = 4,
        cornerRadius = UDim.new(0, 32),
    })
    local readyCount = UI.createPill({
        name = "ReadyCount",
        parent = hintBody,
        text = "",
        anchorPoint = Vector2.new(0, 0.5),
        position = UDim2.new(0, 10, 0.5, 0),
        size = UDim2.new(0, 96, 0, 40),
        textSize = 20,
        font = Fonts.Display,
        zIndex = 3,
    })
    local hintLabel = UI.createLabel({
        name = "HintLabel",
        parent = hintBody,
        text = "",
        position = UDim2.new(0, 120, 0, 0),
        size = UDim2.new(1, -140, 1, 0),
        textSize = 20,
        textScaled = true,
        font = Fonts.Bold,
        textXAlignment = Enum.TextXAlignment.Left,
        zIndex = 3,
    })

    local readyButton = UI.createButton({
        name = "ReadyButton",
        text = "Ready",
        parent = bottomBar,
        anchorPoint = Vector2.new(1, 0.5),
        position = UDim2.new(1, 0, 0.5, 0),
        size = UDim2.new(0, 340, 0, 76),
        textSize = 34,
        depth = 7,
        backgroundColor = Colors.Green,
        onClick = function()
            RoomPlayerReady:FireServer()
        end,
    })
    readyButton:SetAttribute("buttonType", "ready")

    local startButton = UI.createButton({
        name = "StartButton",
        text = "Start Game",
        parent = bottomBar,
        anchorPoint = Vector2.new(1, 0.5),
        position = UDim2.new(1, 0, 0.5, 0),
        size = UDim2.new(0, 340, 0, 76),
        textSize = 34,
        depth = 7,
        backgroundColor = Colors.Honey,
        onClick = function()
            if currentRoomData and isRoomHost(currentRoomData, LocalPlayer.UserId) then
                RoomStartGame:FireServer(currentRoomData.id)
            end
        end,
    })
    startButton:SetAttribute("buttonType", "start")

    -- 更新玩家与按钮
    local function updatePlayerDisplay(data)
        for _, child in ipairs(seatsFrame:GetChildren()) do
            if child:IsA("GuiObject") then
                child:Destroy()
            end
        end

        for i, playerData in ipairs(data.players) do
            createPlayerCard(seatsFrame, playerData, i, isRoomHost(data, playerData.userId))
        end
        for i = #data.players + 1, maxSeats do
            createEmptySeat(seatsFrame, i)
        end

        local playerCount = #data.players
        local hostName = data.host and (data.host.displayName or data.host.name) or "—"
        subtitle.Text = string.format("Host: %s  ·  %d / %d players", hostName, playerCount, data.maxPlayers or maxSeats)

        local isHost = isRoomHost(data, LocalPlayer.UserId)
        local hasEnoughPlayers = playerCount >= Config.game.minPlayers

        -- 房主无需准备，计入已准备
        local readyPlayers = 0
        local localPlayerReady = false
        for _, playerData in ipairs(data.players) do
            if isRoomHost(data, playerData.userId) or playerData.isReady then
                readyPlayers = readyPlayers + 1
            end
            if playerData.userId == LocalPlayer.UserId then
                localPlayerReady = playerData.isReady or false
            end
        end
        local notReadyCount = playerCount - readyPlayers
        local allPlayersReady = notReadyCount == 0

        UI.setPill(readyCount, string.format("%d/%d", readyPlayers, playerCount),
            allPlayersReady and Colors.Green or Colors.PaperDark)

        local hint
        if not hasEnoughPlayers then
            local missing = Config.game.minPlayers - playerCount
            hint = string.format("Waiting for %d more player%s to join", missing, missing == 1 and "" or "s")
        elseif not allPlayersReady then
            if isHost then
                hint = string.format("Waiting for %d player%s to get ready", notReadyCount, notReadyCount == 1 and "" or "s")
            elseif localPlayerReady then
                hint = "You're ready. Waiting for others..."
            else
                hint = "Press Ready when you're set!"
            end
        elseif isHost then
            hint = "Everyone is ready. Start the game!"
        else
            hint = "Everyone is ready. Waiting for the host..."
        end
        hintLabel.Text = hint

        startButton.Visible = isHost
        UI.setButtonEnabled(startButton, isHost and hasEnoughPlayers and allPlayersReady)

        readyButton.Visible = not isHost
        if not isHost then
            UI.setButtonText(readyButton, localPlayerReady and "Cancel Ready" or "Ready")
            UI.styleButton(readyButton, localPlayerReady and "danger" or "success")
        end
    end

    screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    updatePlayerDisplay(roomData)
    updateRoomDisplay = updatePlayerDisplay

    return updatePlayerDisplay
end

function showRoomInterface(roomData)
    buildRoomInterface(roomData)
    Transition.pop(currentUI)
end

-- ===============================
-- 事件
-- ===============================

-- 房间玩家更新：已在房间界面时就地刷新，否则说明刚加入房间
RoomPlayerUpdate:Connect(function(roomData)
    if currentUI and currentUI.Name == "RoomInterfaceGui" and updateRoomDisplay then
        currentRoomData = roomData
        updateRoomDisplay(roomData)
    else
        showRoomInterface(roomData)
    end
end)

-- 比赛开始
MatchStarted:Connect(function(data)
    if not data then
        warn("MatchStarted received nil data")
        return
    end

    -- 遮住后再拆房间界面，并保持遮挡直到对局界面就绪
    Transition.run(cleanupCurrentUI, { waitForNext = true })
    currentRoomData = nil

    if not data.matchId or not data.playerUserId or not data.opponentUserIds then
        warn("Invalid match data received")
        return
    end

    ClientMatchState.SetMatchId(data.matchId)
    ClientMatchState.SetPlayerUserIds(data.playerUserId, data.opponentUserIds)
end)

-- 排行榜关闭后回到主菜单
local LeaderboardClosed = SignalManager.GetBindable("LeaderboardClosed")
LeaderboardClosed:Connect(function()
    createMainMenu()
end)

-- 返回房间响应：从对局回来，与开局对应使用大转场
ReturnToRoomRequest:Connect(function(data)
    Transition.run(function()
        if data.type == "return_to_room" and data.roomData then
            currentRoomData = data.roomData
            buildRoomInterface(data.roomData)
        else
            buildMainMenu()
        end
    end)
    if data.type == "return_to_main" and data.message then
        UI.showToast(data.message, "warning", 3)
    end
end)

-- 初始化主菜单（首次进入直接显示，不播放转场）
buildMainMenu()

return M
