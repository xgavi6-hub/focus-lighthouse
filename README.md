# Focus Lighthouse

> A Cross-Platform Productivity Agent Prototype Built with Flutter

Focus Lighthouse（专注灯塔）是一款融合行为约束机制（Behavior Constraint）、任务执行系统（Task Execution System）与 AI 洞察能力（AI Insights）的跨平台专注力管理应用。

项目旨在解决传统番茄钟应用无法有效防止用户分心的问题，通过任务管理、组流执行、堡垒锁屏和 AI 辅助规划，帮助用户建立长期稳定的专注习惯。

支持 Android 与 Windows 双端。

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

### 数据统计

- 总专注时长
- 连续专注天数
- 任务完成率
- XP 成长系统

### Lighthouse AI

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

应用异常退出后：

- 自动恢复专注状态
- 自动恢复剩余时间
- 自动恢复任务关联关系

保证专注过程连续性。

### Clean Architecture

项目采用模块化设计：

- Domain
- Application
- Infrastructure
- Presentation

降低模块耦合度，提高可维护性。

### AI Assisted Development

项目开发过程中结合：

- Claude Code
- DeepSeek
- Agent Workflow

完成：

- 架构设计
- Bug 定位
- 功能开发
- 重构优化

探索 AI 协同软件开发模式。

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
| AI Workflow | Claude + DeepSeek |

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

- Flutter SDK 3.x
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
