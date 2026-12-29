# Daily focus goal and weekly review / 每日专注目标与周报

Open **Statistics (统计)**. The Daily focus goal card lets you set, edit or turn off a target in minutes. A completed focus timer contributes its credited minutes to today's goal; ordinary timers, unfinished/paused sessions and interrupted sessions do not. Completing a session after midnight credits its local completion day, consistently with existing statistics.

Goals are optional, device-local and scoped to the signed-in account. A target change applies to today's progress and future days; it does not imply that historical targets were the same.

The Weekly focus review compares the current calendar week (Monday through the snapshot time) with the same local weekdays and clock time of the previous week, including across time changes. It lists recorded genuine focus minutes, completed sessions and active days, and gives local next-week suggestions even without AI. It uses the existing completed-session definition and the same stored records as statistics; legacy sessions whose type was inferred by the existing compatibility rules retain that behavior.

The AI suggestions button appears when this account has a valid OpenAI-compatible service configuration and at least one completed focus session this week. Only an explicit tap requests AI. The aggregate totals, comparison ranges and the current target (if set) are shared with the configured provider; no task titles, raw session histories, account IDs or interruption reasons are needed. The request may incur charges. Local statistics remain available if AI is unavailable. Generated suggestions are advisory and are tied to the current report snapshot/configuration; they are not a separate history stored on the server.

No cloud schema changes, new production tables, automatic AI calls or task-import changes are required.
