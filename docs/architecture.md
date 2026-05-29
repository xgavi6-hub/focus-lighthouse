# Focus Lighthouse Architecture

## Project Structure

lib/
├── app/
├── core/
├── shared/
├── features/

---

# app

应用级配置。

包含：

- router
- theme
- app provider
- app entry

结构：

app/
├── router/
├── theme/
├── providers/
└── app.dart

---

# core

全局核心工具层。

禁止依赖 feature。

结构：

core/
├── constants/
├── errors/
├── services/
├── utils/
├── extensions/
└── storage/

---

# shared

多个 feature 共用内容。

结构：

shared/
├── widgets/
├── models/
└── providers/

---

# features

功能模块。

每个 feature 必须独立。

禁止 feature 互相直接引用。

结构：

features/
└── task/
    ├── data/
    ├── domain/
    └── presentation/

---

# Feature Layer Rules

每个 feature 必须包含：

data/
├── datasource/
├── models/
└── repository_impl/

domain/
├── entities/
├── repository/
└── usecases/

presentation/
├── pages/
├── widgets/
└── providers/

---

# Dependency Rules

允许：

presentation → domain
data → domain

禁止：

presentation → data
feature → feature

---

# Naming Rules

Provider:
xxxProvider

Repository:
XxxRepository

UseCase:
XxxUseCase

Page:
XxxPage

Widget:
XxxCard / XxxTile

---

# State Management

使用 Riverpod 2.x

禁止：
- 全局 mutable state
- 页面直接操作 repository
- 页面直接请求 Firebase
