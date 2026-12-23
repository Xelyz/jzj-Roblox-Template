# Template 变更记录

## 2026-12-23

用户要求玩家能反馈 bug。

- 新增 `FeedbackButton`，点了打开 Roblox 官方反馈弹窗（`SocialService:PromptFeedbackSubmissionAsync`），并提示玩家写明是哪个游戏。小岛和结果页共用。官方弹窗要发布后才能试，体验所有者自己不能提交。

## 2026-12-22

用户要求小岛加排位：按等级分匹配，每个游戏各有 Elo、胜率、最高分榜。

- 开局名单可以带 `ranked`。排位局不投票，打完或只剩一人时结算，然后各自回岛。中途退出的人算最后一名，其他人接着打。
- 新增 `RatingRules`（名次换等级分，纯计算）、`Server/RankedStore`（等级分和榜的存取）、`Server/RankedSession`（一局的结算）。
- 宿主要在 `GameFinishedNotification` 里带 `standings = { { userId, rank } }`，同分同名次。没带时本局不计分并告警。
- 结果页在排位局显示新的 Elo 和变化，代替「Play again」。
- Studio 里测排位：Play 之前给 `ReplicatedStorage` 设属性 `JZJRanked = true`。

用户确认房间系统不再使用，要求留档后移除。

- 移除 `RoomManager`、`RoomClient`、`SessionMode`、`Config.room` 和房间专用的工具函数，源码留在知识库 `gamedev/roblox/code/room-system`。旧的独立体验仍运行已发布的旧版本，要修它们得从提交 `4aec8ff` 开分支。
- 小岛的 Place ID 写进 `HubContract.HUB_PLACE_ID`。直接打开游戏 Place 的人会被送去小岛。
- Studio 测试不再需要 `ForceHubSession` 属性，总是按小岛送来的一局处理。

用户要求新建大世界入口「桌游小岛」，匹配和房间都由大世界处理，四个游戏作为同一体验的子 Place。

- 新增大世界模式。由保留服务器启动时，`SessionMode` 改用 `HubSessionManager` 和 `HubClient`，不显示主菜单和房间列表：人到齐直接开局，结果页投票，全员选再来一局就重开，否则一起回小岛。其他情况仍走原来的房间流程。
- 新增 `HubContract`，记录小岛和游戏 Place 共用的名单存放位置。
- 开局和掉线中止从 `RoomManager` 抽到 `MatchStarter`，两种模式共用。
- 新增 `ResultActions`，结果页按钮由各游戏自写改为共用。宿主在界面加载完后要调用 `TemplateJZJ.ClientReady()`。
- 结果页有 30 秒倒数，到时没选的人算回小岛。对局中才到的人看到提示，下一局加入，不计入当局的选择人数。
- 回小岛传送失败时可以重试：有结果页时按钮变成「Try again」，中途有人退出（没有结果页）时由 `HubClient` 的卡片显示提示和重试按钮。
- 新增 `Config.leaderboard.storePrefix`，同一体验里的多个游戏用它分开存储，默认空字符串，保持旧名称。

## 2026-11-15

用户要求 Bid、Treasure、TreasureCE 不要最高分榜。

- 新增 `Config.leaderboard.boards`，宿主选择启用哪些排行榜及页签顺序，默认 `{ "wins", "score" }`。只启用一张榜时隐藏页签；未启用最高分榜时 `RecordScore` 不写入，玩家列表也不显示 Best。

用户要求在主界面、房间和对局界面之间加通用转场，并把转场逻辑放进模板，允许各游戏自定义效果。

随后用户要求房间和排行榜的进出只用小动画，进入对局才用大转场。

- 新增 `Transition.pop`，菜单之间切换时新界面弹入，不遮屏。大转场只用于开局和从对局回房。
- 房间列表改为后台加载，避免界面先直接出现、等列表返回后再弹一次。

- 新增 `Transition`：负责遮挡、切换、收起的流程，转场期间拦截点击、显示加载点。效果可由宿主通过 `Transition.setEffect` 替换，默认是纸面推入推出。
- 主菜单、房间列表、房间、排行榜和开局/回房的界面切换改走转场。

## 2026-11-09

用户要求重新设计全部 UI，保留现有元素和功能，可以增加内容。

- `ClientUIUtils` 改为桌游风格主题，原有接口保持兼容，新增面板、标签、画布缩放和顶部提示。
- 重做主菜单、房间列表、房间和排行榜。房间界面按最大人数显示空座位，排行榜显示头像、奖牌并高亮本人。
- 统一房间更新逻辑，开局人数检查改用 `Config.game.minPlayers`。房主卡片的准备状态显示为已准备。
- 界面不再使用 Roblox 顶栏安全区，元素居中放置避开顶部按钮。头像在正方形约束下居中，房间卡片头像位于正中，名字在上、准备状态在下。
- 聊天框改为深色面板，可挂到宿主提供的 `ChatSlot`。系统 `Message` 提示改为顶部提示条。


按用户要求通过 Rojo 和 Studio MCP 重构及验证 Template。按确认方案使用 Roblox 聊天，并将比赛聊天限定为该场比赛的玩家。

- 远程实例改由服务器创建，客户端等待复制对象。修复排除指定玩家的广播方法。
- 使用原生 `TextChannel` 和 `TextChannelWindow`，移除原文转发 Remote。比赛销毁时清理频道。
- 比赛和房间 ID 改用 GUID。掉线处理基于房间当前关联的对局，支持宿主指定掉线中止策略。
- 房名由服务器根据 Roblox 显示名生成。大厅继续使用原有的默认命名，创建 Remote 的客户端文本不参与命名。
