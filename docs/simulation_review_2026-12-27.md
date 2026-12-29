# Focus Lighthouse 代码审查与仿真记录

2026 年 12 月 27 至 29 日

## 结论

本轮在此前 18 项修复的基础上，又修复了重启后两端暂停不同步、设备接手后本机旧锁屏残留、加载任务组时漏算时间和 Android 重启后提醒丢失 4 个问题。完整 Flutter 回归 **127 项通过**，Android JVM 单测 **10 项通过**。Dart 严格静态分析和 Git 差异检查通过。两份 SQL 迁移已在独立的临时 PostgreSQL 环境测试。没有连接生产数据库或真实 AI 服务。

本报告记录首轮 7 项修复之后的 22 项修复。旧版行号以本地审查快照 `913f64f` 为准。12 月 27 日交付的版本通过了 115 项 Flutter 回归，此后增加了 12 项用例。

**部署前先看** [跨设备锁屏计时](firebase_schema.md#跨设备锁屏计时)。同一账号的两端都要升级，跨设备暂停还依赖 [migration_fortress_clock.sql](migration_fortress_clock.sql)。尚未执行线上的迁移。此前版本的离线同步脚本有独立的部署要求。

## 复现记录

高优先级表示会影响计时结果、锁屏、用户数据或任务推进。中优先级表示特定操作下功能受阻或结果误导。低优先级表示视觉一致性问题。下表中的日志文件均收录在证据包中。带 `red` 的是修改前的失败样本，最终结果以 `final-suite.log`、`jvm-final.log` 和 `sql-final.log` 为准。

### 计时与锁屏

| 优先级 | 复现方式与影响 | 修改与源码位置 | 测试证据 |
|---|---|---|---|
| 高 | 让计时回调晚到 7 秒。旧计时器把应剩 3 秒显示成 9 秒。暂停前已运行的不足 1 秒也会丢失。 | 按实际经过的活动时间计算，暂停时保留不足一秒的部分。[`countdown_clock.dart:48`](../lib/core/services/countdown_clock.dart#L48)，[`focus_timer_service_impl.dart:9`](../lib/features/focus/data/services/focus_timer_service_impl.dart#L9) | `green2redtimer.log`、`timer_clock_test.dart` |
| 高 | Windows 独立锁屏启动 1 分钟后，第一帧找不到 `01:00`。5 分钟休息延迟 125 秒才收到回调，显示 299 秒，正确值是 175 秒。 | Windows 本机锁屏直接读取主计时，远端锁屏使用截止时间，休息复用计时逻辑。旧版 `system_overlay_widget.dart:60–74`，现见 [`app.dart:306`](../lib/app/app.dart#L306)，[`fortress_platform_windows.dart:113`](../lib/core/services/platform/fortress_platform_windows.dart#L113) | `red-windows.log`、`overlay_clock_test.dart`、`overlay_integration_test.dart` |
| 高 | 恢复原长 45 分钟、暂停在 83 秒的专注。旧 Android 非组任务用完整分钟重启，空服务参数还能生成默认 25 分钟。 | 恢复精确秒数、暂停状态与会话标识，使用系统单调时钟。缺失或过期请求不会自建新锁。旧版 `FortressOverlayService.kt:166–196`，现见 [`FortressOverlayService.kt:162`](../android/app/src/main/kotlin/com/example/focus_lighthouse/FortressOverlayService.kt#L162)，[`OverlayCountdown.kt:60`](../android/app/src/main/kotlin/com/example/focus_lighthouse/OverlayCountdown.kt#L60) | `OverlayCountdownTest.kt`、`jvm-final.log`、`overlay_integration_test.dart` |
| 高 | 同时挂载两个专注页面，连续发送旧计时退出、暂停、结束和休息结束事件。重复监听或错误归类可结束另一项任务。 | 统一订阅，按事件类型与会话 ID 过滤。锁屏关闭只移除对应页面。[`fortress_overlay_controller.dart:48`](../lib/core/services/platform/fortress_overlay_controller.dart#L48)，[`focus_provider.dart:470`](../lib/features/focus/presentation/providers/focus_provider.dart#L470)，[`app.dart:229`](../lib/app/app.dart#L229) | `overlay_integration_test.dart`，覆盖重复退出、休息结束晚到及单任务和任务组 |
| 高 | 首次保存人为延迟 4.35 秒，主计时已剩 116 秒却没有锁屏。拒绝保存后任务组仍显示进行中。 | 计时、锁屏、首次写入同时开始。写入失败时重置计时器、清理匹配的任务组并显示错误。[`focus_provider.dart:347`](../lib/features/focus/presentation/providers/focus_provider.dart#L347)，[`focus_provider.dart:205`](../lib/features/focus/presentation/providers/focus_provider.dart#L205) | `red-checkpoint.log`、`green-checkpoint.log` |
| 高 | Android 拒绝启动休息服务，或启动后没有回调。经过 3 秒仍显示 300 秒，任务组停滞。 | 应用进程存活时维护休息计时。两种来源仅接受更小的剩余秒数，暂停期间不推进。[`fortress_overlay_controller.dart:237`](../lib/core/services/platform/fortress_overlay_controller.dart#L237)，[`group_flow_provider.dart:104`](../lib/features/task/presentation/providers/group_flow_provider.dart#L104) | `red-break.log`、`green-break.log` |
| 低 | Android 原生进度条曾把已是秒数的值再次乘 60。长时长和大字体容易挤压数字。 | 按总秒数设定进度，暂停状态可见。Android 8 以上支持单行自动缩放。旧版 `FortressOverlayService.kt:302`，现见 [`FortressOverlayService.kt:301`](../android/app/src/main/kotlin/com/example/focus_lighthouse/FortressOverlayService.kt#L301)，[`timer_display.dart:62`](../lib/features/focus/presentation/widgets/timer_display.dart#L62) | Kotlin 编译和 320 × 568 Flutter 组件测试。Android 原生视觉效果需真机确认 |

### 重启、同步与任务

| 优先级 | 复现方式与影响 | 修改与源码位置 | 测试证据 |
|---|---|---|---|
| 高 | 计时中或暂停后关掉进程，重新打开本地库。离线跨天到期时可能丢失进度，或把完成归到重开当天。 | 仅恢复同账号有效检查点。按实际到期时间结算，专注完成、关联任务完成和待同步标记在同一 Isar 事务写入。[`focus_isar_datasource.dart:19`](../lib/features/focus/data/datasource/focus_isar_datasource.dart#L19)，[`focus_isar_datasource.dart:79`](../lib/features/focus/data/datasource/focus_isar_datasource.dart#L79) | `red-restart.log`、`account_sync_test.dart` 的真实数据库重开用例 |
| 高 | 任务组暂停后重启，原来只恢复当前任务，后续队列为空。运行 2 分钟专注后离线至第 150 秒，休息进度也会丢失。 | 仅在本机按账号记录 ID、顺序及进度，恢复时重新读取仍归本人的任务。上述用例恢复为剩余 270 秒。休息已过期时等待用户继续，防止擅自启动下一次锁屏。[`group_run_checkpoint.dart:86`](../lib/features/task/presentation/providers/group_run_checkpoint.dart#L86)，[`group_flow_provider.dart:135`](../lib/features/task/presentation/providers/group_flow_provider.dart#L135) | `boundaries.log` B1、`red-group-recovery.log`、`account_sync_test.dart`，包含删除、损坏数据、退出账号及暂停重开 |
| 高 | 发起锁屏，立即取消，再让网络请求成功。旧响应可能复活已取消的锁。空闲设备停止计时可能清除其他设备的锁。 | 按发布顺序处理请求，心跳和解除必须匹配用户、活动标记、发起设备和开始时间。退出指令匹配已验证的那一轮锁。[`fortress_session_manager.dart:68`](../lib/core/services/fortress/fortress_session_manager.dart#L68)，[`fortress_sync_service_impl.dart:173`](../lib/core/services/firebase/fortress_sync_service_impl.dart#L173) | `red-sync.log`、`fortress_sync_timing_test.dart`、`fortress_requests_test.dart` |
| 高 | 2 分钟计时开始 90 秒后另一设备上线，旧逻辑重新从 2 分钟开始。重复通知和重启还可能误判发起设备。 | 持久化本机安装标识，从开始时间计算剩余 30 秒。跳过缺少身份、过期和重复的锁。[`device_identity.dart:8`](../lib/core/services/fortress/device_identity.dart#L8)，[`fortress_session_entity.dart:77`](../lib/core/domain/entities/fortress_session_entity.dart#L77)，[`fortress_overlay_controller.dart:92`](../lib/core/services/platform/fortress_overlay_controller.dart#L92) | `red-sync.log`、`fortress_requests_test.dart`、`error_handling_test.dart` |
| 高 | 专注到第 90 秒暂停，等待 60 秒。本机还剩 30 秒，另一设备已到期。 | 发起端在暂停和继续时上传同一轮的计时快照。接收端冻结在 30 秒，继续 7 秒后剩 23 秒。失去心跳 30 秒会关闭远端暂停锁。[`fortress_session_manager.dart:185`](../lib/core/services/fortress/fortress_session_manager.dart#L185)，[`fortress_sync_service_impl.dart:206`](../lib/core/services/firebase/fortress_sync_service_impl.dart#L206)，[`fortress_sync_service_impl.dart:246`](../lib/core/services/firebase/fortress_sync_service_impl.dart#L246) | `boundaries.log` B2、`red-remote-pause.log`、`green-remote-pause.log`、`sql-final.log`。需要部署迁移 |
| 高 | 2 分钟专注在第 5 秒关闭、第 7 秒重开，第 10 秒暂停。第 15 秒本机剩 110 秒，另一端剩 105 秒。提前重置也未解除原锁。 | 本地与云端共享开始时间。重启时核对账号、设备、精确开始时间、任务、时长、心跳和有效期。只续接匹配的原锁，等待期间保留最新暂停操作。复测两端都为 110 秒，重置后原锁失效。[`fortress_session_manager.dart:107`](../lib/core/services/fortress/fortress_session_manager.dart#L107)，[`focus_provider.dart:386`](../lib/features/focus/presentation/providers/focus_provider.dart#L386) | `red-restart-sync.log`、`green-restart-sync.log`、`account_sync_test.dart`、`fortress_sync_timing_test.dart`、`account_isolation_test.dart`，含读取失败、延迟、快速重置、过期和切换账号 |
| 高 | 本机暂停后退出，另一设备开始新专注。本机重开并结束旧专注后，主计时已空闲，旧锁屏仍在。 | 分别跟踪本机锁屏和已确认的云端计时。退出后关闭旧界面，再读取最新状态。有效的新计时正常显示，过期的计时不会重开。[`fortress_session_manager.dart:242`](../lib/core/services/fortress/fortress_session_manager.dart#L242)，[`fortress_overlay_controller.dart:111`](../lib/core/services/platform/fortress_overlay_controller.dart#L111) | `red-takeover.log`、`green-takeover.log`、`overlay_integration_test.dart`，核对本机关闭、远端接手及超时 |
| 高 | 运行 10 秒后重开 2 分钟的任务组专注，读取队列耗时 7 秒，界面误显示 110 秒。若在第 118 秒读取，过了截止时间还在专注。 | 先读取有效任务队列，再核对计时。首例恢复为 103 秒。第二例按原截止时间完成一次，任务同步标记完成，进入剩余 295 秒的休息。[`focus_provider.dart:138`](../lib/features/focus/presentation/providers/focus_provider.dart#L138)，[`group_run_checkpoint.dart:43`](../lib/features/task/presentation/providers/group_run_checkpoint.dart#L43) | `red-load.log`、`green-load.log`、`account_sync_test.dart`，使用虚拟时钟和重开后的 Isar |
| 中 | Android 重启时系统会清除待发的闹钟。旧清单只登记了通知展示接收器，缺少插件恢复提醒所需的权限和接收器。 | 添加 `RECEIVE_BOOT_COMPLETED` 和不对外开放的接收器。仅订阅正常开机与当前应用更新，调用插件恢复已安排的提醒，不启动专注或锁屏。[`AndroidManifest.xml:50`](../android/app/src/main/AndroidManifest.xml#L50) | `red-notification-manifest.log`、`green-notification-manifest.log`、`boot-dispatch.log`。核对声明并执行真实插件接收器，系统调度器使用替身。仍需设备重启实测 |
| 高 | 拖动两条旧任务，原创建日期被改成当前时间附近，两条都标为待上传。 | 顺序保存在现有分组 JSON 的 `taskOrder`，仅保留当前账号的有效 ID，离线重开和联网重试均保留顺序。旧版 `task_provider.dart:124`，现见 [`task_provider.dart:120`](../lib/features/task/presentation/providers/task_provider.dart#L120)，[`task_group_provider.dart:109`](../lib/features/task/presentation/providers/task_group_provider.dart#L109) | `boundaries.log` B3、`red-order.log`、`green-order.log` |
| 中 | 启动单独计时后点击组播放，组状态变成运行中。新增或编辑任务填 0、负数、181 或文本，原来可保存，清空时长也不会清空旧值。 | 启动前和选择后再次确认空闲。允许留空或整数 1–180。旧数据越界时回退到设置值。[`task_page.dart:56`](../lib/features/task/presentation/pages/task_page.dart#L56)，[`task_entity.dart:36`](../lib/features/task/domain/entities/task_entity.dart#L36) | `red-entry.log`、`timer_entry_test.dart` |
| 中 | 宽高 320 × 568、字体 120% 时任务计时面板底部溢出 461 像素，开始按钮在首屏点不到。 | 面板支持滚动，缩小顶部空白，操作按钮可换行。[`task_timer_sheet.dart:19`](../lib/features/task/presentation/widgets/task_timer_sheet.dart#L19)，[`focus_control_buttons.dart:27`](../lib/features/focus/presentation/widgets/focus_control_buttons.dart#L27)，[`focus_page.dart:131`](../lib/features/focus/presentation/pages/focus_page.dart#L131) | `red-entry.log`、`green-entry.log`，包含 180 分钟显示与按钮命中测试 |

### 设置、统计和分析

| 优先级 | 复现方式与影响 | 修改与源码位置 | 测试证据 |
|---|---|---|---|
| 中 | 快速连续修改多个选项再重开，后写入可能覆盖先前选择。跟随系统主题、无效预设、关闭通知也有异常。 | 串行保存设置，独立校验预设，关闭通知时取消旧提醒。[`settings_provider.dart:42`](../lib/features/settings/presentation/providers/settings_provider.dart#L42)，[`settings_repository_impl.dart:19`](../lib/features/settings/data/repository_impl/settings_repository_impl.dart#L19)，[`reminder_scheduler_impl.dart:53`](../lib/core/services/reminder_scheduler_impl.dart#L53) | `red1.log`、`settings_persistence_test.dart`、`calendar_notifications_test.dart` |
| 中 | 插入本地零点、未来时间、暂停、普通计时和昨天完成的记录。统计、连续天数及分析存在不同口径。 | 按本地自然日和实际完成时间筛选，排除未来记录。专注统计不包含普通计时或暂停。[`completed_sessions.dart:11`](../lib/core/storage/completed_sessions.dart#L11)，[`focus_calendar.dart:2`](../lib/core/domain/focus_calendar.dart#L2)，[`local_day_provider.dart:14`](../lib/core/providers/local_day_provider.dart#L14) | `red1.log`、`account_sync_test.dart`、`calendar_notifications_test.dart` |
| 中 | 完成 1 次再取消 1 次，本地分析误报 100%。另用两条 15 和 25 分钟的记录，让模拟模型返回总计 999 分钟，旧界面采用了 999。 | 不额外保留取消记录。无可靠分母时展示完成次数，时长和均值从已完成记录计算，上例得到 2 次、40 分钟、平均 20 分钟。[`ai_service.dart:77`](../lib/core/services/ai/ai_service.dart#L77)，[`openai_compatible_provider.dart:277`](../lib/core/services/ai/providers/openai_compatible_provider.dart#L277)，[`ai_analysis_view.dart:94`](../lib/features/ai/presentation/widgets/ai_analysis_view.dart#L94) | `boundaries.log` B4、`red-analysis.log`、`green-analysis.log`。含模拟异常响应与组件显示 |

## 验证范围

| 检查 | 方法及结果 |
|---|---|
| Flutter | Linux x64，Flutter 3.44.0、Dart 3.12.0。从干净副本离线解析依赖，锁文件未变化。18 个测试文件，最终一次串行运行 127 项全部通过。包含虚拟时钟、Flutter 组件、Android 通道模拟、Windows 视图、临时 Isar 数据库实际关闭重开、Supabase SDK 配合 HTTP 模拟响应，以及账号与 PIN 回归。另以 `Asia/Shanghai`、`America/New_York` 时区各复测 51 项数据、跨日和锁屏用例，均通过，不重复计入总数。 |
| Android | 使用独立 Kotlin JVM 编译器、JDK 21 和 JVM 17 目标编译原生计时、服务、插件和 PIN 存储。Android 14 类库、Flutter embedding、AndroidX 参与编译。仅资源 ID 使用占位定义。JUnit 4.13.2 的 7 项测试覆盖计时和请求解析。另有 3 项 JVM 测试编译并调用 `flutter_local_notifications 17.2.4` 的接收器，核对开机、应用更新与无关事件。仅记录调度请求，不发送通知。 |
| 编译 | 以 `lib/main.dart` 为入口。在 Linux 上用 Flutter 3.44.0 与 Android Platform Tools 37.0.3 生成 Android ARM64 调试资源包，核对代码、快照和 3 张图片。Windows x64 目标通过 Dart 内核编译，原生资源打包需要 Windows 与 Visual Studio。本次未生成 APK 或 EXE。 |
| 数据库 | 在隔离的 PGlite 中，分别从有、无 `heartbeat_at` 的表开始，各连续执行两次离线同步和计时迁移。两种起点下的合并、用户隔离、时间戳条件和快照写入断言通过。 |
| 静态检查 | `dart analyze --fatal-infos` 无问题，`git diff --check` 通过。 |
| 早期失败 | `boundaries.log` 的 4 条断言用于证明修改前的异常行为存在，不能计入最终通过总数。首次完整回归的一条旧测试缺少开始时间，补齐合法输入后保留断网保护断言并增加了剩余秒数核对。最终套件另行覆盖缺失时间的无效锁。`red-load.log` 另含一条测试自身的时序错误。等待异步事件入队后再核对心跳，未改动这一路径的业务逻辑。日志内的存储拒绝、数据损坏、服务拒绝和缺列报错来自主动注入的异常。 |

从项目根目录复测。前 3 条命令需要 Flutter 和测试平台支持，Android 调试资源构建还需配置 Android SDK。最后一条只编译 Windows 目标的 Dart 代码。

```sh
flutter pub get
dart analyze --fatal-infos
flutter test --no-pub -j 1 -r expanded test
flutter build bundle --no-pub --debug --target-platform=android-arm64 --asset-dir=build/android-arm64
flutter assemble --output=build/windows-kernel -dTargetFile=lib/main.dart -dBuildMode=debug -dTargetPlatform=windows-x64 kernel_snapshot_program
```

在配好 Android SDK、Flutter 与项目所需 Gradle 的环境中，可从 `android` 目录运行下列模块测试。本次 Cloud 使用前述独立 JVM 编译验证。

```sh
gradle :app:testDebugUnitTest --tests com.example.focus_lighthouse.OverlayCountdownTest
```

SQL 的独立测试命令见 [数据库说明](firebase_schema.md#在独立的空测试库验证迁移)。`test/sql/fixture.sql` 只适用于可丢弃的空测试库。

## 发布前仍需确认

1. **高，Android 发布签名。** 静态检查发现 [`build.gradle.kts:38`](../android/app/build.gradle.kts#L38) 的 release 构建仍引用调试签名。当前没有项目方的发布签名配置，本轮保持原配置。正式分发前应由项目方配置安全的发布签名，在受控环境核验证书。没有制作或发布安装包。
2. **高，数据库与双端实机。** 没有修改线上 Supabase、验证生产 RLS 或连接真实服务商。缺计时列的旧库只保留基础心跳。云端计时暂停需要两端升级并执行迁移。两台设备宜开启自动校时。应用重启优先恢复本机进度。远端心跳满 30 秒、另一台设备已接手或旧版开始时间不精确匹配时，仅保留本机计时。
3. **中，设备生命周期。** 本次 Cloud 仅使用 Android Platform Tools 和独立 JVM 工具，缺少完整 Android 构建工具链、硬件加速模拟器和 Windows 桌面，尚未实测 Android 悬浮窗授权、系统杀进程、休眠唤醒、厂商后台限制及 Windows 窗口置顶和退出。应用内休息兜底依赖进程存活。建议在 Android 与 Windows 各验证一次暂停、休眠、恢复、切号、正确密码退出及网络中断。Android 再核对重启后能收到原定提醒，关闭通知后重启不再提醒。
4. **数据边界。** 旧版本已覆盖的创建时间没有独立历史副本，无法在本地还原。旧计时缺少可信的检查点时不会自动恢复。任务组恢复会跳过已删除或不属于当前账号的任务。执行队列仅在当前设备保存。新的 AI 数字来自本机可见的完成记录，文字建议仍取决于用户所选服务商。

## 复测资料

仓库提供 [Flutter 测试](../test/)、[Android 单元测试](../android/app/src/test/) 和 [SQL 迁移验证说明](firebase_schema.md#在独立的空测试库验证迁移)。文中的日志文件名用于标识审查记录，原始日志未随源码发布。
