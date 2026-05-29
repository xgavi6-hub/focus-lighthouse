import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/stats_entity.dart';

class FocusTrendChart extends StatefulWidget {
  final StatsEntity stats;
  final AppLocalizations loc;

  const FocusTrendChart({super.key, required this.stats, required this.loc});

  @override
  State<FocusTrendChart> createState() => _FocusTrendChartState();
}

class _FocusTrendChartState extends State<FocusTrendChart> {
  bool _showTotal = true;
  bool _showFocus = true;
  bool _showSimple = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dailyFocus = widget.stats.dailyFocus;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.loc.focusTrend,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _LegendToggle(
                  showTotal: _showTotal,
                  showFocus: _showFocus,
                  showSimple: _showSimple,
                  onToggleTotal: () => setState(() => _showTotal = !_showTotal),
                  onToggleFocus: () => setState(() => _showFocus = !_showFocus),
                  onToggleSimple: () =>
                      setState(() => _showSimple = !_showSimple),
                  loc: widget.loc,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: dailyFocus.isEmpty
                  ? Center(
                      child: Text(
                        widget.loc.noDataYet,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color:
                              theme.colorScheme.onSurface.withValues(alpha: 0.4),
                        ),
                      ),
                    )
                  : LineChart(_buildChartData(theme)),
            ),
          ],
        ),
      ),
    );
  }

  LineChartData _buildChartData(ThemeData theme) {
    final dailyFocus = widget.stats.dailyFocus;
    final focusDaily = widget.stats.focusDaily;
    final simpleDaily = widget.stats.simpleDaily;

    final totalSpots = <FlSpot>[];
    final focusSpots = <FlSpot>[];
    final simpleSpots = <FlSpot>[];
    for (int i = 0; i < dailyFocus.length; i++) {
      totalSpots.add(FlSpot(
        i.toDouble(),
        dailyFocus[i].totalSeconds / 60.0,
      ));
      focusSpots.add(FlSpot(
        i.toDouble(),
        focusDaily[i].totalSeconds / 60.0,
      ));
      simpleSpots.add(FlSpot(
        i.toDouble(),
        simpleDaily[i].totalSeconds / 60.0,
      ));
    }

    final allY = [
      ...totalSpots.map((s) => s.y),
      ...focusSpots.map((s) => s.y),
      ...simpleSpots.map((s) => s.y),
    ];
    final maxY = allY.isEmpty
        ? 60.0
        : allY.reduce((a, b) => a > b ? a : b).clamp(30.0, double.infinity);

    return LineChartData(
      minY: 0,
      maxY: (maxY * 1.2).ceilToDouble(),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: maxY > 0 ? (maxY * 1.2).ceilToDouble() / 4 : 15,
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
            interval: 1,
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index < 0 || index >= dailyFocus.length) {
                return const SizedBox.shrink();
              }
              final date = dailyFocus[index].date;
              final labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
              final weekday = date.weekday - 1;
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  labels[weekday],
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    fontSize: 11,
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
      lineBarsData: [
        if (_showTotal)
          LineChartBarData(
            spots: totalSpots,
            isCurved: true,
            curveSmoothness: 0.3,
            color: Colors.red,
            barWidth: 3,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, bar, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: Colors.red,
                  strokeWidth: 2,
                  strokeColor: theme.colorScheme.surface,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: Colors.red.withValues(alpha: 0.1),
            ),
          ),
        if (_showFocus)
          LineChartBarData(
            spots: focusSpots,
            isCurved: true,
            curveSmoothness: 0.3,
            color: Colors.blue,
            barWidth: 3,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, bar, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: Colors.blue,
                  strokeWidth: 2,
                  strokeColor: theme.colorScheme.surface,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: Colors.blue.withValues(alpha: 0.1),
            ),
          ),
        if (_showSimple)
          LineChartBarData(
            spots: simpleSpots,
            isCurved: true,
            curveSmoothness: 0.3,
            color: Colors.green,
            barWidth: 3,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, bar, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: Colors.green,
                  strokeWidth: 2,
                  strokeColor: theme.colorScheme.surface,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: Colors.green.withValues(alpha: 0.1),
            ),
          ),
      ],
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipItems: (touchedSpots) {
            return touchedSpots.map((spot) {
              final minutes = spot.y.toInt();
              return LineTooltipItem(
                '${minutes}m',
                TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              );
            }).toList();
          },
        ),
      ),
    );
  }
}

class _LegendToggle extends StatelessWidget {
  final bool showTotal;
  final bool showFocus;
  final bool showSimple;
  final VoidCallback onToggleTotal;
  final VoidCallback onToggleFocus;
  final VoidCallback onToggleSimple;
  final AppLocalizations loc;

  const _LegendToggle({
    required this.showTotal,
    required this.showFocus,
    required this.showSimple,
    required this.onToggleTotal,
    required this.onToggleFocus,
    required this.onToggleSimple,
    required this.loc,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LegendItem(
          label: loc.total,
          color: Colors.red,
          isVisible: showTotal,
          onTap: onToggleTotal,
        ),
        const SizedBox(width: 8),
        _LegendItem(
          label: loc.focus,
          color: Colors.blue,
          isVisible: showFocus,
          onTap: onToggleFocus,
        ),
        const SizedBox(width: 8),
        _LegendItem(
          label: loc.simple,
          color: Colors.green,
          isVisible: showSimple,
          onTap: onToggleSimple,
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;
  final bool isVisible;
  final VoidCallback onTap;

  const _LegendItem({
    required this.label,
    required this.color,
    required this.isVisible,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isVisible ? Icons.square : Icons.square_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              decoration: isVisible ? null : TextDecoration.lineThrough,
            ),
          ),
        ],
      ),
    );
  }
}
