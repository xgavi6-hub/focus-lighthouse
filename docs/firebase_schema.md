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
data | jsonb — { "taskToGroup": { taskId: groupName }, "groupOrder": [groupName, ...] }
updated_at | timestamptz

---

# Sync Rules

Supabase Realtime (WebSocket) 实时同步：
- Task — 增删改查
- FocusSession — 完成时写入
- Lighthouse Progress — 云端总时长
- Task Group State — 分组元数据

启动时全量拉取（CloudSyncService.pullAll）：
- Tasks / FocusSessions / Lighthouse Progress（从 Supabase 拉取本地缺失的行）

本地持久化：
- Isar — Tasks, FocusSessions, LighthouseProgress, AI cache
- SharedPreferences — TaskGroupState, settings, onboarding flag
- 临时内存 — Timer state, 白噪音状态

---

# Security Rules (RLS)

用户只能访问自己的数据。所有表启用 RLS，按 auth.uid() = user_id 过滤。
Supabase Realtime 同样受 RLS 约束。
