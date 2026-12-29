# Focus Lighthouse

> A Cross-Platform Productivity Agent Prototype Built with Flutter

Focus Lighthouse（专注灯塔）是一款融合行为约束机制（Behavior Constraint）、任务执行系统（Task Execution System）与 AI 洞察能力（AI Insights）的跨平台专注力管理应用。

项目旨在解决传统番茄钟应用无法有效防止用户分心的问题，通过任务管理、组流执行、堡垒锁屏和 AI 辅助规划，帮助用户建立长期稳定的专注习惯。

支持 Android 与 Windows 双端。

[更新日志](CHANGELOG.md) · [数据库升级说明](docs/firebase_schema.md#升级多设备同步) · [仿真与测试报告](docs/simulation_review_2026-12-27.md)

---

## 项目背景

现有专注类应用大多只能记录时间，却无法真正影响用户行为。

Focus Lighthouse 尝试从"执行力"而非"记录"出发，通过：

- 行为约束（Fortress）
- 任务流管理（Group Flow）
- AI 数据分析（Lighthouse AI）

构建一个能够帮助用户完成任务的个人生产力系统（Personal Productivity System）。

---

## 核心功能

### 专注计时（Focus Session）

- 自定义专注时长
- 暂停 / 恢复
- 自动完成记录
- Session 状态持久化

### 任务管理（Task Management）

- 创建任务与任务组
- 优先级设置
- 拖拽排序
- 状态跟踪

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

用于降低用户中途放弃专注的概率。

退出密码按设备保存。首次使用的初始密码为 `0000`，建议在设置中更改。升级时会自动迁移旧密码。Android 使用 Android Keystore 中的密钥生成 HMAC 校验值，Windows 将带随机盐的 PBKDF2-SHA256 校验值保存在系统安全存储中。密码不会同步到其他设备。若系统安全存储暂时无法访问，请稍后重试，专注倒计时仍会正常结束。

### 数据统计

- 总专注时长
- 连续专注天数
- 任务完成率
- XP 成长系统

连续专注达到 2 天后，开启通知可接收连续记录提醒。Android 使用 `RECEIVE_BOOT_COMPLETED` 权限，让通知插件在设备重启或应用更新后重新安排已保存的提醒。此接收器不启动专注计时或锁屏。关闭通知会取消已安排的提醒，实际送达时间受系统省电策略影响。

### Lighthouse AI

在「设置 → AI 服务配置」中自行填写提供商名称、HTTPS API 地址、模型 ID 和 API Key。支持 OpenAI 兼容的 Chat Completions 接口。密钥按账号保存在本机。使用 AI 时，输入、任务和专注数据会发送给所选服务商。

提供商名称仅用于显示。接口地址可以是基础地址（如 `https://example.com/v1`），也可以是完整的 `https://example.com/v1/chat/completions`。只填写域名时默认使用 `/v1/chat/completions`。切换接口地址需要重新填写密钥。测试连接会使用填写的模型发送一条简短请求，可能产生费用。未配置时仍可使用非 AI 功能。

基于用户历史专注数据：

- 分析专注模式
- 输出专注洞察
- 提供任务规划建议
- 推荐最佳专注时间段

### 跨设备同步

基于 Supabase Realtime：

- Android
- Windows

实时同步用户数据。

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

升级多设备同步前，请先按[数据库说明](docs/firebase_schema.md#升级多设备同步)核对表和权限，再执行[同步迁移脚本](docs/migration_offline_sync.sql)。新客户端依赖 `tasks.deleted_at`。同一账号的设备应一起升级，旧版无法识别删除标记。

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

## Roadmap

未来计划：

- [ ] AI 自动任务规划
- [ ] Personal Agent
- [ ] Agent Memory
- [ ] AI 周报生成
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
