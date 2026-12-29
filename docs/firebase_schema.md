# Supabase Schema

## Tables (PostgreSQL via Supabase)

tasks/
focus_sessions/
lighthouse_progress/
task_group_state/

---

# tasks

Column | Type
---|---
id | text (PK)
user_id | text (FK → auth.users)
title | text
description | text
priority | int (0=low, 1=medium, 2=high)
estimated_duration_minutes | int?
is_completed | bool
group_name | text?
sort_order | int
created_at | timestamptz
updated_at | timestamptz
deleted_at | timestamptz?，非空表示已删除

---

# focus_sessions

Column | Type
---|---
id | text (PK)
user_id | text
task_id | text?
duration_minutes | int
is_focus_session | bool
start_time | timestamptz
end_time | timestamptz
completed_at | timestamptz?
created_at | timestamptz

---

# lighthouse_progress

Column | Type
---|---
user_id | text (PK)
total_focus_seconds | int
updated_at | timestamptz

---

# task_group_state

完整分组状态，每用户一行 JSONB。

Column | Type
---|---
user_id | text (PK)
data | jsonb — { "taskToGroup": { taskId: groupName }, "groupOrder": [groupName, ...], "taskOrder": [taskId, ...] }
updated_at | timestamptz

---

# 升级多设备同步

1. 备份项目。在测试库确认已有 `tasks`、`focus_sessions` 和 `task_group_state`，字段与上表一致。若缺少分组表，先执行 [migration_task_group_state.sql](migration_task_group_state.sql)。在真实项目中确认三张表都启用了 RLS，登录用户仅能读取、插入和更新自己的记录。同步脚本不修改现有权限。
2. 在 Supabase SQL Editor 执行 [migration_offline_sync.sql](migration_offline_sync.sql)。该脚本要求 PostgreSQL 14 或更高版本，在一个事务内增加任务删除标记、分页索引和版本检查触发器。若已有 `supabase_realtime` 发布，脚本会补全三张表的订阅。脚本可重复执行。
3. 确认三张表的变更均能通过 Realtime 送达。随后一起升级同一账号的 Android 和 Windows 客户端。旧版本无法识别删除标记，而且可能直接删除云端记录或写入缺少版本的更新。迁移不会猜测旧版离线期间发生过哪些删除。
4. 用两个测试设备登录同一账号，先在离线设备上打开任务。另一台设备修改标题并勾选完成，离线设备联网后刷新核对。再离线删除一条任务，重启后联网，检查两端任务列表和 AI 待办。最后暂停一次专注，确认完成数不变，继续到结束后只增加一次。

## 同步规则

- 登录、回到前台、实时连接恢复和任务页刷新时拉取数据。应用运行期间每 30 秒尝试补传，每 3 分钟补拉一次。系统暂停或关闭应用期间不会在后台持续执行。
- 每个账号的任务和已完成记录在 Isar 中保存待上传标记。任务使用 UTC 更新时间逐条比较，时间相同时以服务端为准。两台设备同时修改同一任务时保留较新的整条记录。设备时间偏差会影响结果。分组按账号保存整份带时间戳的 JSON，分组冲突也按整份比较。
- 删除任务时清空标题和描述，保留带 `deleted_at` 的记录，防止另一台设备的离线编辑恢复它。新任务使用新的 UUID。不要按固定期限直接清理删除记录，除非能保证所有设备已同步。
- 新版只向 `focus_sessions` 上传带完成时间的专注或普通计时记录。未结束的历史记录和任务组执行队列留在本机，活动锁屏使用下文的独立快照。旧版缺少 `completed_at` 的记录不计入统计。同一 ID 后续完成时更新原记录。灯塔仅统计专注模式。
- 旧版本没有待上传标记，升级保留本地历史，但无法可靠区分过去未上传的任务与其他设备已删除的任务。新版只自动补传升级后发生的修改。

拖动任务后，顺序保存在 `task_group_state.data.taskOrder`，使用原有分组同步和离线重试机制。没有排序信息的任务按创建日期排在后面。旧客户端写回整个分组时，可能丢失新增的排序字段。

## 跨设备锁屏计时

1. 先在测试环境核对已有的 `public.fortress_sessions` 表。每个 `user_id` 对应一行，客户端依赖 `is_active`、`started_by_device_id`、`started_at`、`duration_minutes` 和 `task_id`。开始时间应使用微秒精度的 `timestamptz`。检查 RLS 仅允许用户操作自己的行，并确认 Realtime 能送达该表的变更。
2. [migration_fortress_clock.sql](migration_fortress_clock.sql) 为已有表增加可空的 `heartbeat_at` 和 `timer_state`，可以重复运行。脚本不创建基础表，也不修改 RLS。旧表只有心跳字段时，更新计时状态遇到缺列错误会退回到基础心跳。迁移后请重启两端客户端。
3. 计时状态中的 `lock_id` 由发起设备 ID 和开始时间组成。接收端仅接受对应本轮计时的 `sampled_at`、`remaining_seconds` 和 `paused`。发起设备每 15 秒刷新心跳，接收端超过 30 秒没有有效心跳会关闭暂停的远端锁屏。两端时钟偏差会影响剩余时间。
4. 在两台测试设备上登录同一测试账号。发起 2 分钟专注，剩 30 秒时暂停 1 分钟，确认接收端仍显示暂停。继续 7 秒后应显示约 23 秒。再次暂停并断开网络，确认接收端能在心跳超时后退出，本机计时不受影响。
5. 再开始一次 2 分钟专注。发起端运行 5 秒后关闭应用，2 秒后重开。到第 10 秒暂停，两端应该都剩约 110 秒。继续后提前结束，确认另一端也退出。重复一次，在发起端关闭期间由另一台设备开始新专注，确认旧设备重开和结束本机计时都不会改动新记录。

重开时，本机先恢复自己的计时。只有账号、安装标识、开始时间、任务和时长全部匹配，且远端记录仍有效、上次心跳距今不足 30 秒时，才会继续同步原来这一轮。旧版本可能分别生成本地和云端开始时间，导致两者相差几微秒。此时本机继续计时，避免覆盖其他设备的记录。升级后新开始的专注共用同一个开始时间。

## 在独立的空测试库验证迁移

以下命令仅用于可丢弃的 PostgreSQL 测试库。`fixture.sql` 创建测试表，不能在业务库中执行。

```sh
psql "$TEST_DATABASE_URL" -v ON_ERROR_STOP=1 \
  -f test/sql/fixture.sql \
  -f docs/migration_offline_sync.sql \
  -f docs/migration_offline_sync.sql \
  -f test/sql/offline_sync.sql \
  -f docs/migration_fortress_clock.sql \
  -f docs/migration_fortress_clock.sql \
  -f test/sql/fortress_clock.sql
```

# Security Rules (RLS)

用户只能访问自己的数据。所有表启用 RLS，按 auth.uid() = user_id 过滤。
Supabase Realtime 同样受 RLS 约束。
