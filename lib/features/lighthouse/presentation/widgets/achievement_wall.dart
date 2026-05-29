import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/lighthouse/domain/entities/achievement_entity.dart';

class AchievementWall extends StatelessWidget {
  final List<AchievementEntity> achievements;
  final AppLocalizations loc;

  const AchievementWall({super.key, required this.achievements, required this.loc});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc.achievementsTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.85,
              ),
              itemCount: achievements.length,
              itemBuilder: (context, index) {
                return _AchievementBadge(
                  achievement: achievements[index],
                  loc: loc,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AchievementBadge extends StatelessWidget {
  final AchievementEntity achievement;
  final AppLocalizations loc;

  const _AchievementBadge({required this.achievement, required this.loc});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUnlocked = achievement.isUnlocked;
    final name = loc.achievementName(achievement.id);
    final desc = loc.achievementDesc(achievement.id);

    return Tooltip(
      message: isUnlocked
          ? '$name: $desc'
          : '${loc.lockedHint} — $desc',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isUnlocked
                  ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
                  : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
              border: Border.all(
                color: isUnlocked
                    ? theme.colorScheme.primary.withValues(alpha: 0.5)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              isUnlocked ? achievement.iconEmoji : '🔒',
              style: TextStyle(
                fontSize: 18,
                color: isUnlocked ? null : theme.colorScheme.onSurface.withValues(alpha: 0.3),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isUnlocked ? name : loc.lockedHint,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: isUnlocked ? FontWeight.w500 : FontWeight.normal,
              color: isUnlocked
                  ? theme.colorScheme.onSurface.withValues(alpha: 0.7)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.3),
              fontSize: 10,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
