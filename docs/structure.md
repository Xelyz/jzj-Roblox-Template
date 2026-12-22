# Template 结构

`init.lua` 按运行环境初始化服务端管理器或客户端界面。`Config` 将宿主游戏的 `GameConfig` 与默认配置合并。

- **信号。** `SignalManager` 在服务端按需创建 RemoteEvent 和 RemoteFunction。客户端等待复制并校验类型。同一运行环境内的事件使用 BindableEvent。
- **房间和比赛。** `RoomManager` 管理成员、房主、准备、开局和回房。房名由服务器根据房主创建时的 Roblox 显示名生成。开局由 `MatchService` 登记比赛，之后发出 `MatchStarted` 和 `GameInitRequest`。宿主开启 `game.abortOnPlayerLeave` 时，任意玩家掉线都会结束当前对局。默认仍使用最少玩家数判断是否中止。
- **大世界模式。** `SessionMode` 判断本服务器是否由小岛用保留服务器开启（Studio 里用 `ServerStorage` 的 `ForceHubSession` 属性模拟），并写进 ReplicatedStorage 属性供客户端读取。大世界模式用 `HubSessionManager` 代替 `RoomManager`，用 `HubClient` 代替菜单；对宿主游戏的接口不变。两种模式都经 `MatchStarter` 开局。结果页按钮统一由 `ResultActions` 提供。
- **聊天。** `ChatManager` 为每场比赛创建独立 TextChannel 并登记参赛玩家，服务器校验发送者和接收者属于同一场比赛。客户端在对局界面挂载 TextChannelWindow，并通过 TextChannel.SendAsync 提交消息。Roblox 负责消息过滤、显示和聊天权限。比赛移除时销毁频道。
- **排行榜。** 服务端模块提供读取排名和记录结果的接口，客户端通过远程函数读取并绘制排行榜。宿主用 `Config.leaderboard.boards` 选择启用胜场榜（`wins`）和最高分榜（`score`）。
- **界面。** `ClientUIUtils` 提供桌游风格主题（`UI.Colors`、`UI.Fonts`）和组件：纸面面板、带硬阴影的按钮、圆角标签、头像和顶部提示（`UI.showToast`）。各界面放在 `UI.createStage` 画布上，按 1280×720 设计尺寸等比缩放，长边扩展，覆盖整个屏幕（不留 Roblox 顶栏安全区），顶部元素需居中放置。`BackgroundManager` 绘制常驻桌面背景，主菜单、房间列表、房间和排行榜本身不再绘制底色。宿主对局界面可提供名为 `ChatSlot` 的 Frame 指定聊天框位置。
- **转场。** `Transition.run(fn)` 先用转场效果遮住屏幕，再执行切换函数，然后收起；遮挡期间拦截点击，停留较久时显示加载点。动画中多次调用时，切换函数按顺序在全遮住后执行。`waitForNext` 让遮挡保持到下一次切换（最多 3 秒），用于等待服务器回应。只有开局和从对局回房走这种大转场。主菜单、房间列表、房间、排行榜之间的普通切换用 `Transition.pop(screenGui)`：新界面的画布从略小略低处弹到原位，不遮屏；首次进入主菜单不播放动画。默认效果是一张纸面从右推入再向左推出；宿主可用 `Transition.setEffect` 换成自己的效果，接口写在模块开头的注释里。
