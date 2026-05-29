import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

class DailyFocusHeatmap extends StatelessWidget {
  final Map<int, int> hourlyDistribution;
  final AppLocalizations loc;

  const DailyFocusHeatmap({super.key, required this.hourlyDistribution, required this.loc});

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
              loc.focusByHour,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: hourlyDistribution.isEmpty
                  ? Center(
                      child: Text(
                        loc.noDataYet,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.4),
                        ),
                      ),
                    )
                  : BarChart(_buildChartData(theme)),
            ),
          ],
        ),
      ),
    );
  }

  BarChartData _buildChartData(ThemeData theme) {
    final barGroups = <BarChartGroupData>[];
    double maxMinutes = 0;

    for (int hour = 0; hour < 24; hour++) {
      final seconds = hourlyDistribution[hour] ?? 0;
      final minutes = seconds / 60.0;
      if (minutes > maxMinutes) {
        maxMinutes = minutes;
      }
      barGroups.add(BarChartGroupData(
        x: hour,
        barRods: [
          BarChartRodData(
            toY: minutes,
            color: _colorForHour(hour, theme),
            width: 8,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(4),
            ),
          ),
        ],
      ));
    }

    final maxY = maxMinutes > 0 ? (maxMinutes * 1.3).ceilToDouble() : 60.0;

    return BarChartData(
      maxY: maxY,
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: maxY > 0 ? maxY / 4 : 15,
        getDrawingHorizontalLine: (value) {
          return FlLine(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
          );
        },
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: 3,
            reservedSize: 22,
            getTitlesWidget: (value, meta) {
              final hour = value.toInt();
              if (hour % 3 != 0) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${hour}h',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    fontSize: 10,
                  ),
                ),
              );
            },
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 36,
            getTitlesWidget: (value, meta) {
              return Text(
                '${value.toInt()}m',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  fontSize: 10,
                ),
              );
            },
          ),
        ),
      ),
      borderData: FlBorderData(show: false),
      barGroups: barGroups,
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            final minutes = rod.toY.toInt();
            return BarTooltipItem(
              '${group.x}:00 - ${minutes}m',
              TextStyle(
                color: theme.colorScheme.onPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            );
          },
        ),
      ),
    );
  }

  Color _colorForHour(int hour, ThemeData theme) {
    final t = hour / 23.0;
    return Color.lerp(Colors.blue, Colors.orange, t)!;
  }
}
