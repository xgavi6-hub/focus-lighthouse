import 'dart:io' show Platform;
import 'dart:ui';
import 'package:flutter/material.dart';

/// A single destination in the glass nav bar.
class GlassNavDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const GlassNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

/// A custom bottom navigation bar with glassmorphic pill-shaped buttons,
/// blur background, glow on selection, and smooth scale/opacity animations.
class GlassNavBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<GlassNavDestination> destinations;

  const GlassNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar>
    with TickerProviderStateMixin {
  late final List<AnimationController> _animators;

  @override
  void initState() {
    super.initState();
    _animators = List.generate(
      widget.destinations.length,
      (_) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 250),
      ),
    );
    // Start selected pill at full animation
    _animators[widget.selectedIndex].value = 1.0;
  }

  @override
  void didUpdateWidget(covariant GlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _animators[oldWidget.selectedIndex].reverse();
      _animators[widget.selectedIndex].forward();
    }
  }

  @override
  void dispose() {
    for (final a in _animators) {
      a.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .surface
                .withValues(alpha: 0.7),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
          ),
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 10,
            bottom: 10 + bottomPadding,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(widget.destinations.length, (i) {
              final dest = widget.destinations[i];
              final isSelected = widget.selectedIndex == i;
              return _GlassPill(
                icon: dest.icon,
                selectedIcon: dest.selectedIcon,
                label: dest.label,
                isSelected: isSelected,
                animation: _animators[i],
                onTap: () => widget.onDestinationSelected(i),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool isSelected;
  final Animation<double> animation;
  final VoidCallback onTap;

  const _GlassPill({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.isSelected,
    required this.animation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final t = animation.value;
          final glowOpacity = t;
          final bgOpacity = 0.06 + 0.14 * t;
          final iconOpacity = 0.45 + 0.55 * t;

          return Container(
            padding: EdgeInsets.symmetric(horizontal: Platform.isWindows ? 32.0 : 16.0, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.white.withValues(alpha: bgOpacity)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.15 + 0.1 * glowOpacity)
                    : Colors.white.withValues(alpha: 0.06),
                width: 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.12 * glowOpacity),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ]
                  : [],
            ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Opacity(
                      opacity: iconOpacity,
                      child: FittedBox(
                        fit: BoxFit.fill,
                        child: Icon(
                          isSelected ? selectedIcon : icon,
                          size: 28,
                          color: isSelected ? Colors.white : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Opacity(
                    opacity: iconOpacity,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 10,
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
