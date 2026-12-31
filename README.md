# Focus Lighthouse

专注灯塔是一款面向 Android 和 Windows 的 Flutter 应用。你可以把任务拆成多轮专注，按任务组依次执行，再通过每日目标和周报回顾进度。

[更新日志](CHANGELOG.md) · [开始使用](#开始使用) · [重复任务与数据库升级](docs/task_schedule.md#升级说明) · [Android 白名单](docs/fortress_app_whitelist.md)

---

## 核心功能

### 专注计时与任务管理

- **单轮专注**。点击任务名称，选择专注时长。正常结束时自动勾选任务。
- **[多轮专注](docs/multi_round_focus.md)**。适合需要分几次完成的任务。每轮可选 1–180 分钟，任务卡累计已完成的专注时长，最后由你手动勾选。例如，预估 90 分钟的任务完成两轮 25 分钟后，会显示已专注 50 分钟。
- **[截止日期与重复任务](docs/task_schedule.md)**。支持每日或每周重复。完成本期后，到下一个计划日才生成新任务。逾期未完成的任务会保留，避免每天新增一条相同待办。
- **任务分组**。按优先级管理任务，拖拽调整执行顺序。计时支持暂停、继续和重启恢复。

### Group Flow

多个任务组成执行链路：

```
任务 A
  ↓
休息
  ↓
任务 B
  ↓
休息
  ↓
任务 C
```

支持自动推进与自动休息。

### Fortress System（堡垒系统）

专注期间限制用户退出：

- 全屏覆盖层
- 前台服务保活
- 密码退出机制
- 多次确认机制
- 强制退出统计

Android 可在「设置 → 专注 → 专注时允许指定应用」开启[应用白名单](docs/fortress_app_whitelist.md)，授予悬浮窗和使用情况访问权限后，从锁屏界面打开选定应用。专注继续计时，检测到切出时恢复遮罩。系统事件可能延迟或漏报。Windows 保留全屏锁定，不支持按应用放行。

退出密码按设备保存。首次使用的初始密码为 `0000`，建议在设置中更改。升级时会自动迁移旧密码。Android 使用 Android Keystore 中的密钥生成 HMAC 校验值，Windows 将带随机盐的 PBKDF2-SHA256 校验值保存在系统安全存储中。密码不会同步到其他设备。若系统安全存储暂时无法访问，请稍后重试，专注倒计时仍会正常结束。

### 数据统计

- **[每日目标与周报](docs/daily_focus_weekly_review.md)**。在统计页设置每日目标，按本地完成日期累计专注分钟。周报对比本周和上周同期。点击生成 AI 建议后，才会向配置的服务商发送周报汇总和当前目标，可能产生费用。
- **[中断记录](docs/focus_interruption_history.md)**。默认关闭。开启后可回顾提前结束的专注并自愿填写原因。暂停时长不计入中断前的活跃时间，中断不计入已完成专注或 XP。另行开启 AI 分享后，分析和洞察只使用中断次数和活跃秒数，不发送中断原因。
- 查看连续专注天数、任务完成率和 XP 成长。

连续专注达到 2 天后，开启通知可接收连续记录提醒。Android 使用 `RECEIVE_BOOT_COMPLETED` 权限，让通知插件在设备重启或应用更新后重新安排已保存的提醒。此接收器不启动专注计时或锁屏。关闭通知会取消已安排的提醒，实际送达时间受系统省电策略影响。

### Lighthouse AI

在「设置 → AI 服务配置」中自行填写提供商名称、HTTPS API 地址、模型 ID 和 API Key。支持 OpenAI 兼容的 Chat Completions 接口。密钥按账号保存在本机。使用 AI 时，输入、任务和专注数据会发送给所选服务商。

提供商名称仅用于显示。接口地址可以是基础地址（如 `https://example.com/v1`），也可以是完整的 `https://example.com/v1/chat/completions`。只填写域名时默认使用 `/v1/chat/completions`。切换接口地址需要重新填写密钥。测试连接会使用填写的模型发送一条简短请求，可能产生费用。未配置时仍可使用非 AI 功能。

规划支持流式显示和多轮调整。可以输入“安排三轮，每轮 25 分钟”，也可以明确指定总专注预算。休息时间单独计算。确认计划后可沿用原有流程导入任务。

### 跨设备同步

同一账号的 Android 和 Windows 客户端通过 Supabase 同步任务、分组和已完成的计时记录。离线修改会在恢复联网后重试。每日目标、中断历史和 AI 密钥按账号保存在本机，Android 白名单按设备保存。

---

## 技术亮点

### Android 原生锁屏系统

使用：

- Foreground Service
- MethodChannel
- EventChannel

实现专注期间全屏覆盖与状态同步。

### Session 状态恢复

同一账号重新打开应用时，会按本机保存的进度恢复当前任务、剩余时间和任务组队列。暂停期间不扣时间。休息在应用关闭期间结束时，下一项任务等待用户点继续。退出账号会清除正在进行的本机计时。

### Clean Architecture

项目采用模块化设计：

- Domain
- Application
- Infrastructure
- Presentation

降低模块耦合度，提高可维护性。

---

## 技术栈

| 分类 | 技术 |
|--------|--------|
| Framework | Flutter 3.x |
| Language | Dart |
| State Management | Riverpod |
| Local Database | Isar |
| Backend | Supabase |
| Realtime Sync | Supabase Realtime |
| Android Native | Kotlin |
| Authentication | Supabase Auth |
| Desktop | Windows |
| AI 接口 | OpenAI 兼容接口，用户自行配置提供商和模型 |

---

## 系统架构

```text
UI Layer
    ↓
Riverpod State Layer
    ↓
Use Cases
    ↓
Repository
    ↓
Isar + Supabase
```

---

## 项目结构

```text
lib/
├── app/
├── core/
│   ├── auth/
│   ├── domain/
│   ├── services/
│   └── overlay/
│
├── features/
│   ├── ai/
│   ├── focus/
│   ├── fortress/
│   ├── lighthouse/
│   ├── onboarding/
│   ├── settings/
│   ├── stats/
│   └── task/
│
└── shared/
```

---

## 开始使用

### 环境要求

- 推荐使用 Flutter SDK 3.44.0（已验证，任务拖拽排序使用 `onReorderItem`）
- Android Studio
- Visual Studio 2022（Windows）
- Supabase 账号

### 克隆项目

```bash
git clone https://github.com/xgavi6-hub/focus-lighthouse.git

cd focus-lighthouse

flutter pub get
```

### 配置 Supabase

已有项目请先备份，按[数据库说明](docs/firebase_schema.md#升级多设备同步)核对表结构、按账号隔离的 RLS 策略和 Realtime 配置。在测试库确认后，按顺序应用尚未部署的迁移。

1. [离线同步保护](docs/migration_offline_sync.sql)为任务、专注记录和分组增加版本保护，防止旧数据覆盖新记录。
2. [任务计划](docs/migration_task_schedule.sql)增加日期和重复规则字段、唯一索引及约束。
3. [重复任务保护](docs/migration_recurring_guard.sql)安装 `create_task_successor` 函数。缺少该函数时，自动生成且未经编辑的下一期任务会留在本机等待重试。

同一账号的设备请一起升级。详见[重复任务升级说明](docs/task_schedule.md#升级说明)。

跨设备锁屏的暂停和继续还需要在已有的 `fortress_sessions` 表上执行[计时同步迁移](docs/migration_fortress_clock.sql)。迁移会增加心跳和计时快照字段，不会更改访问权限。未迁移时，本机暂停仍然可用，其他设备可能按原定时间结束。详见[部署和验证步骤](docs/firebase_schema.md#跨设备锁屏计时)。

```dart
await Supabase.initialize(
  url: 'YOUR_URL',
  anonKey: 'YOUR_KEY',
);
```

### 运行

Android：

```bash
flutter run
```

Windows：

```bash
flutter run -d windows
```

---

## 项目截图

### Tasks

![Tasks](tasks.jpg)

### Focus Mode

![Focus Mode](focus.jpg)

### Fortress Mode

![Fortress Mode](fortress.jpg)

### Statistics

![Statistics 1](stats1.jpg)

![Statistics 2](stasts2.jpg)

---

## 开发进度

- [x] AI 任务规划与导入
- [ ] Personal Agent
- [ ] Agent Memory
- [x] AI 周报生成
- [ ] 多设备同步优化
- [ ] Web 版本
- [ ] AI 专注教练

---

## 项目收获

通过 Focus Lighthouse 项目实践：

- Flutter 跨平台开发
- Riverpod 状态管理
- Isar 本地数据库
- Supabase 云同步
- Android 原生开发
- Clean Architecture
- AI Assisted Development Workflow

并探索 AI Agent 与生产力工具结合的落地场景。

---

## License

MIT License
