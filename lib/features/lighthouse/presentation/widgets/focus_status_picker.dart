import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/focus_status.dart';

/// Shows a bottom sheet with horizontally scrollable status options.
Future<FocusStatus?> showFocusStatusPicker(
  BuildContext context, {
  required FocusStatus current,
  required AppLocalizations loc,
}) {
  return showModalBottomSheet<FocusStatus>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _FocusStatusPickerContent(
      current: current,
      loc: loc,
    ),
  );
}

class _FocusStatusPickerContent extends StatefulWidget {
  final FocusStatus current;
  final AppLocalizations loc;

  const _FocusStatusPickerContent({
    required this.current,
    required this.loc,
  });

  @override
  State<_FocusStatusPickerContent> createState() =>
      _FocusStatusPickerContentState();
}

class _FocusStatusPickerContentState extends State<_FocusStatusPickerContent>
    with TickerProviderStateMixin {
  late final ScrollController _scrollController;
  late final List<AnimationController> _animators;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _animators = FocusStatus.all.map((_) {
      return AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 200),
      );
    }).toList();
    // Animate in the current selection
    final idx = FocusStatus.all.indexOf(widget.current);
    if (idx >= 0) _animators[idx].value = 1.0;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final a in _animators) {
      a.dispose();
    }
    super.dispose();
  }

  void _select(FocusStatus status) {
    final oldIdx = FocusStatus.all.indexOf(widget.current);
    if (oldIdx >= 0) _animators[oldIdx].reverse();
    final newIdx = FocusStatus.all.indexOf(status);
    if (newIdx >= 0) _animators[newIdx].forward();
    Navigator.of(context).pop(status);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.85),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
      ),
      padding: EdgeInsets.only(
        top: 20,
        bottom: 20 + bottomPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          // Title
          Text(
            widget.loc.language.name == 'chinese' ? '选择状态' : 'Select Status',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          // Horizontal scrollable status list
          SizedBox(
            height: 100,
            child: ListView.separated(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: FocusStatus.all.length,
              separatorBuilder: (_, __) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                final status = FocusStatus.all[index];
                final isSelected = status.id == widget.current.id;
                final label = status.label(widget.loc);
                return _StatusPill(
                  status: status,
                  label: label,
                  isSelected: isSelected,
                  animation: _animators[index],
                  onTap: () => _select(status),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final FocusStatus status;
  final String label;
  final bool isSelected;
  final Animation<double> animation;
  final VoidCallback onTap;

  const _StatusPill({
    required this.status,
    required this.label,
    required this.isSelected,
    required this.animation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final t = animation.value;
          final glow = 0.0 + 0.15 * t;
          final bg = 0.0 + 0.2 * t;

          return Container(
            width: 80,
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.white.withValues(alpha: bg)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.15 + 0.15 * t)
                    : Colors.white.withValues(alpha: 0.06),
                width: 1,
              ),
              boxShadow: [
                if (glow > 0)
                  BoxShadow(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: glow),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  status.emoji,
                  style: TextStyle(fontSize: 32),
                ),
                const SizedBox(height: 6),
                Opacity(
                  opacity: 0.5 + 0.5 * t,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected ? Colors.white : null,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
