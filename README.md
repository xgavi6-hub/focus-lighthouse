# Focus Lighthouse（专注灯塔）

跨平台专注力管理应用，通过番茄钟计时、任务管理和 AI 洞察帮助用户提升工作效率。

## 功能

- **专注计时** — 自定义时长番茄钟，支持暂停、恢复、完成
- **任务管理** — 分组、拖拽排序、优先级设置
- **组流（Group Flow）** — 多任务串联自动执行，任务间自动休息
- **堡垒系统（Fortress）** — 跨设备强制锁屏，防分心
- **数据统计** — 专注时长、任务完成率、连续打卡天数
- **灯塔 AI** — 基于专注数据的 AI 洞察与任务规划建议
- **跨设备同步** — Supabase 实时同步，Android + Windows 双端

## 技术栈

| 层 | 技术 |
|---|---|
| 框架 | Flutter 3.x + Dart |
| 状态管理 | Riverpod 2.x |
| 本地数据库 | Isar 3.x |
| 后端 | Supabase（PostgreSQL + Realtime + Auth） |
| Android 原生 | Kotlin（MethodChannel / EventChannel / ForegroundService） |
| Windows 桌面 | window_manager |

## 开始

### 环境要求

- Flutter SDK 3.x
- Android Studio（Android 开发）或 Visual Studio 2022（Windows 桌面开发）
- Supabase 项目（注册免费账号：[supabase.com](https://supabase.com)）

### 克隆项目

```bash
git clone https://github.com/xgavi6-hub/focus-lighthouse.git
cd focus-lighthouse
flutter pub get
```

### 配置 Supabase

在 `lib/main.dart` 中找到 Supabase 初始化配置，填入你的项目信息：

```dart
await Supabase.initialize(
  url: 'https://你的项目ID.supabase.co',
  anonKey: '你的anon key',
);
```

### 运行

```bash
# Android
flutter run

# Windows
flutter run -d windows
```

## 项目结构

```
lib/
├── app/                    # 应用入口、主题
├── core/                   # 核心基础设施
│   ├── auth/               # 认证（Supabase Auth）
│   ├── domain/entities/    # 核心实体定义
│   ├── services/           # 云同步、堡垒管理、AI、通知
│   └── overlay/            # 堡垒覆盖层（悬浮窗/全屏锁屏）
├── features/               # 功能模块（Clean Architecture）
│   ├── ai/                 # AI 规划
│   ├── focus/              # 专注计时
│   ├── fortress/           # 堡垒系统
│   ├── lighthouse/         # 灯塔洞察
│   ├── onboarding/         # 新手引导
│   ├── settings/           # 用户设置
│   ├── stats/              # 数据统计
│   └── task/               # 任务管理 + 组流
└── shared/                 # 共享组件
```

## 许可证

MIT
