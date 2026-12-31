import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/storage/focus_interruption_history.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// Local reflection controls live in Stats, not the locked focus screen.
/// Users can leave every reason blank, and change or delete one later.
class FocusInterruptionCard extends ConsumerWidget {
  const FocusInterruptionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(accountSessionProvider).active) {
      return const SizedBox.shrink();
    }
    final zh =
        ref.watch(appLocalizationsProvider).language == AppLanguage.chinese;
    String tr(String cn, String en) => zh ? cn : en;
    final history = ref.watch(focusInterruptionHistoryProvider);
    final notifier = ref.read(focusInterruptionHistoryProvider.notifier);
    String reasonLabel(FocusInterruptionReason reason) => switch (reason) {
      FocusInterruptionReason.unspecified => tr('未选择原因', 'No reason selected'),
      FocusInterruptionReason.distraction => tr('分心', 'Distraction'),
      FocusInterruptionReason.urgentTask => tr('临时事务', 'Unexpected task'),
      FocusInterruptionReason.fatigue => tr('疲劳', 'Fatigue'),
      FocusInterruptionReason.planChanged => tr('计划改变', 'Plan changed'),
      FocusInterruptionReason.other => tr('其他', 'Other'),
    };
    String elapsed(int seconds) => tr(
      '${seconds ~/ 60} 分 ${seconds % 60} 秒',
      '${seconds ~/ 60}m ${seconds % 60}s',
    );
    String date(DateTime d) {
      final l = MaterialLocalizations.of(context);
      return '${l.formatShortDate(d.toLocal())} ${l.formatTimeOfDay(TimeOfDay.fromDateTime(d.toLocal()))}';
    }

    Future<void> save(Future<bool> operation) async {
      if (!await operation && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('保存失败，重启后可能恢复原设置，请重试。', 'Save failed. Previous settings may return after restart. Please retry.')),
          ),
        );
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('专注中断记录', 'Focus interruptions'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              tr(
                '可选、本机记录，不计入完成时长、成就或 XP。历史未记录的数据未知。',
                'Optional local history. Never counts toward completed focus, achievements or XP. Unrecorded history is unknown.',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('记录提前结束的专注', 'Record early focus stops')),
              value: history.enabled,
              onChanged: (value) => save(notifier.setEnabled(value)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                tr('AI 分析使用中断汇总', 'Use interruption totals in AI analysis'),
              ),
              subtitle: Text(
                tr(
                  '仅将此设备的记录次数及已专注总秒数发送给已配置的 AI 服务，不发送原因。',
                  'Share only recorded counts and active seconds from this device with your configured AI service, never reasons.',
                ),
              ),
              value: history.shareTotalsWithAi && history.enabled,
              onChanged: history.enabled
                  ? (value) => save(notifier.setShareTotalsWithAi(value))
                  : null,
            ),
            if (history.records.isEmpty)
              Text(tr('暂无本机中断记录。', 'No recorded interruptions on this device.'))
            else ...[
              Text(
                tr(
                  '最近记录：${history.records.length} 次',
                  'Recorded attempts: ${history.records.length}',
                ),
              ),
              const SizedBox(height: 8),
              ...history.records
                  .take(10)
                  .map(
                    (entry) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${elapsed(entry.activeSeconds)} / ${elapsed(entry.plannedSeconds)}',
                      ),
                      subtitle: Text(
                        '${date(entry.endedAt)} · ${reasonLabel(entry.reason)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PopupMenuButton<FocusInterruptionReason>(
                            tooltip: tr(
                              '选择原因（可选）',
                              'Choose a reason (optional)',
                            ),
                            onSelected: (reason) => save(
                              notifier.setReason(entry.sessionId, reason),
                            ),
                            itemBuilder: (_) => FocusInterruptionReason.values
                                .map(
                                  (reason) => PopupMenuItem(
                                    value: reason,
                                    child: Text(reasonLabel(reason)),
                                  ),
                                )
                                .toList(),
                          ),
                          IconButton(
                            tooltip: tr('删除这条记录', 'Delete this record'),
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                save(notifier.delete(entry.sessionId)),
                          ),
                        ],
                      ),
                    ),
                  ),
              if (history.records.length > 10)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(tr('查看更多记录', 'More history')),
                  children: history.records
                      .skip(10)
                      .map(
                        (entry) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${elapsed(entry.activeSeconds)} / ${elapsed(entry.plannedSeconds)}',
                          ),
                          subtitle: Text(
                            '${date(entry.endedAt)} · ${reasonLabel(entry.reason)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PopupMenuButton<FocusInterruptionReason>(
                                tooltip: tr(
                                  '选择原因（可选）',
                                  'Choose a reason (optional)',
                                ),
                                onSelected: (reason) => save(
                                  notifier.setReason(entry.sessionId, reason),
                                ),
                                itemBuilder: (_) => FocusInterruptionReason
                                    .values
                                    .map(
                                      (reason) => PopupMenuItem(
                                        value: reason,
                                        child: Text(reasonLabel(reason)),
                                      ),
                                    )
                                    .toList(),
                              ),
                              IconButton(
                                tooltip: tr('删除这条记录', 'Delete this record'),
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () =>
                                    save(notifier.delete(entry.sessionId)),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(
                          tr('清空本机中断记录？', 'Clear local interruption history?'),
                        ),
                        content: Text(
                          tr(
                            '不会删除已完成专注或任务。',
                            'Completed focus sessions and tasks are unaffected.',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: Text(tr('取消', 'Cancel')),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: Text(tr('清空', 'Clear')),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true && context.mounted) {
                      await save(notifier.clear());
                    }
                  },
                  child: Text(tr('清空本机记录', 'Clear local history')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
