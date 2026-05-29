# AI Coding Rules

请严格遵循以下规则：

1. 必须遵循 architecture.md
2. 必须遵循 state_management.md
3. 不允许随意新增目录结构
4. 不允许跨 feature 直接引用
5. 所有代码必须可运行
6. 不允许省略 import
7. 不允许伪代码
8. 不允许 TODO 占位
9. 必须使用 Riverpod 2.x
10. 所有异步逻辑必须处理 loading/error
11. 页面禁止直接访问 Firebase
12. 所有 model 使用 freezed/json_serializable
13. 必须使用 Dart null safety
14. UI 风格遵循 Material 3

生成代码时：
- 给出完整文件路径
- 给出完整文件代码
- 不省略内容