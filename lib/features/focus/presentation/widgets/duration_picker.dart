import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

/// A compact duration picker shown before starting a focus session.
/// Displays quick preset buttons plus a custom minute input.
class DurationPicker extends StatefulWidget {
  final int? initialMinutes;
  final List<int> presets;
  final ValueChanged<int?> onChanged;
  final AppLocalizations loc;
  final VoidCallback? onSubmitted;

  const DurationPicker({
    super.key,
    required this.initialMinutes,
    this.presets = const [15, 25, 45, 60],
    required this.onChanged,
    required this.loc,
    this.onSubmitted,
  });

  @override
  State<DurationPicker> createState() => _DurationPickerState();
}

class _DurationPickerState extends State<DurationPicker> {
  final _customController = TextEditingController();
  bool _isCustom = false;

  @override
  void initState() {
    super.initState();
    if (!widget.presets.contains(widget.initialMinutes)) {
      _isCustom = true;
      _customController.text = widget.initialMinutes?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _selectPreset(int minutes) {
    setState(() {
      _isCustom = false;
      _customController.clear();
    });
    widget.onChanged(minutes);
  }

  void _selectCustom() {
    if (_isCustom) return;
    setState(() => _isCustom = true);
    _applyCustom(_customController.text);
  }

  void _applyCustom(String value) {
    final parsed = int.tryParse(value);
    widget.onChanged(
      parsed != null && parsed > 0 && parsed <= 180 ? parsed : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.loc.focusDuration,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),

        // Preset buttons
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            ...widget.presets.map((m) {
              final isSelected = !_isCustom && widget.initialMinutes == m;
              return _PresetChip(
                label: '$m ${widget.loc.minAbbr}',
                isSelected: isSelected,
                onTap: () => _selectPreset(m),
              );
            }),
            _PresetChip(
              label: widget.loc.custom,
              isSelected: _isCustom,
              onTap: _selectCustom,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Custom input
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _isCustom
              ? Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 80,
                        child: TextField(
                          controller: _customController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            hintText: widget.loc.minAbbr,
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            isDense: true,
                          ),
                          onChanged: _applyCustom,
                          onSubmitted: (_) => widget.onSubmitted?.call(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          widget.loc.minutesRangeHint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        const SizedBox(height: 12),
        Text(
          widget.initialMinutes == null
              ? '—'
              : '${widget.initialMinutes} ${widget.loc.minAbbr}',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: theme.colorScheme.primaryContainer,
      labelStyle: TextStyle(
        color: isSelected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }
}
