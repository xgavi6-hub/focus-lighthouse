# State Management Rules

## Allowed Providers

简单 UI 状态：
StateProvider

业务状态：
NotifierProvider

异步状态：
AsyncNotifierProvider

只读数据：
Provider

---

# Data Flow

必须：

UI
↓
Provider
↓
UseCase
↓
Repository
↓
Datasource

禁止跳层。

---

# Provider Rules

1. 页面不能直接访问 Repository
2. Repository 只能在 Provider 内调用
3. Async 状态必须使用 AsyncValue
4. 禁止在 build 中执行异步请求
5. 禁止多个 Provider 相互循环 watch

---

# Lifecycle Rules

页面级：
autoDispose

全局状态：
keepAlive

---

# Error Handling

统一使用：

AsyncValue.error()

禁止：
try catch 后 print()

---

# Loading Rules

所有异步页面必须处理：

- loading
- error
- data

三种状态