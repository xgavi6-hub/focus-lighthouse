# 任务计划日与重复任务

在新建或编辑任务时，可选一个截止日期。未完成且超过该日期的任务显示「已逾期」，不会重新排序用户拖拽过的列表。

**重复规则**：每天 / 每周。完成本次任务以后，到下一次计划日期时（打开应用、页面刷新或日期变化）生成新的独立任务，保留历史完成任务，不会立即开始计时。仍未完成的任务保持逾期，不会每天另生成待办；完成后按原计划日和完成当日算出下一个计划日期（每天或每周），跳过已错过的周期。完成日期与截止日期同样按本地日历保存，跨设备不会漂移。要结束重复，编辑当前待办的重复设置为「不重复」或删除当前任务。已同步或手动修改过的下一期保留独立记录。取消、改期或删除前一期时，尚未同步且未经编辑的下一期如果不再符合计划，将从本机移除。新实例沿用标题、描述、时长和优先级，本机生成时继承上一次任务的现有分组；跨设备使用原分组同步机制，受分组快照冲突规则约束。组流开始时不会重新执行已经完成的重复任务历史，普通任务的组流行为不变。

截止日期是 `YYYY-MM-DD` 日历日期，不是 UTC 时间戳，采用设备当前本地日期判断是否到期；跨 DST 不累积小时偏差。两台设备可依据不同本地日期生成时间不同，但继任任务使用账号及前一期任务 ID 的确定性 UUID，因此不会重复生成同一期。每个继任任务保留当前期的独立任务 ID 和历史；删除记录防止另一台旧设备重新生成。自动生成的下一期通过 create_task_successor 在事务中锁定前一期并核对日期。已有记录优先，包含删除标记。新记录从服务器上的前一期复制任务内容，客户端只传账号、任务 ID 和计划日。远程冲突仍按原离线同步版本规则处理。

## 升级说明

1. 备份后在可丢弃测试库执行 [migration_offline_sync.sql](migration_offline_sync.sql)，再运行 [migration_task_schedule.sql](migration_task_schedule.sql)。此脚本增加 `due_date`（date）、`repeat_interval_days`（0/1/7）、`recurrence_parent_id`（text）和 `completed_on`（date）。旧任务默认为无截止日、不重复；不改变任何 RLS。
2. 接着运行 [migration_recurring_guard.sql](migration_recurring_guard.sql)。即使计划字段已上线，也要确认旧版防覆盖触发器已启用。新函数使用调用者权限，要求 tasks 启用按账号隔离的 RLS，且已登录用户有权读写自己的任务。缺少函数时，自动生成的下一期留在本机待重试。
3. 升级同账号所有客户端。新版在旧迁移未部署时保留含计划数据的任务为本地待上传，不会丢失字段；普通任务可退回旧字段同步。请先完成迁移，不能把尚未迁移的云端用于跨设备截止日期功能。
4. 实机检查两个设备在离线时完成同一期重复任务，到了下一期再各自打开应用，联网同步后应只有一条对应的新任务。修改、完成或删除该任务后再用另一台旧离线设备联网，原记录不应被重建。
5. AI 待办上下文包含明确的截止日期，不改变导入工作流。

## 自动化验证（独立测试库）

```sh
psql "$TEST_DATABASE_URL" -v ON_ERROR_STOP=1 \
  -f test/sql/fixture.sql \
  -f docs/migration_offline_sync.sql \
  -f docs/migration_task_schedule.sql \
  -f docs/migration_task_schedule.sql \
  -f test/sql/task_schedule.sql \
  -f docs/migration_recurring_guard.sql \
  -f docs/migration_recurring_guard.sql \
  -f test/sql/recurring_guard.sql
```

请勿在业务库执行 fixture 或测试脚本。
