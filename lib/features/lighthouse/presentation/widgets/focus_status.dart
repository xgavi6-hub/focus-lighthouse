import 'dart:ui';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';

/// A focus mood / status that the user can select.
class FocusStatus {
  final String id;
  final String emoji;
  final String Function(AppLocalizations loc) label;
  final Color color;
  final Color glowColor;

  const FocusStatus({
    required this.id,
    required this.emoji,
    required this.label,
    required this.color,
    required this.glowColor,
  });

  /// All available statuses.
  static const List<FocusStatus> all = [
    FocusStatus(
      id: 'focused',
      emoji: '🎯',
      label: _cnFocusing,
      color: Color(0xFF4DA3FF),
      glowColor: Color(0x664DA3FF), // rgba(77,163,255,0.4)
    ),
    FocusStatus(
      id: 'sprinting',
      emoji: '🔥',
      label: _cnSprinting,
      color: Color(0xFFFF7849),
      glowColor: Color(0x73FF7849), // rgba(255,120,73,0.45)
    ),
    FocusStatus(
      id: 'thinking',
      emoji: '🧠',
      label: _cnThinking,
      color: Color(0xFF9B7BFF),
      glowColor: Color(0x669B7BFF), // rgba(155,123,255,0.4)
    ),
    FocusStatus(
      id: 'resting',
      emoji: '☕',
      label: _cnResting,
      color: Color(0xFFFFC58A),
      glowColor: Color(0x59FFC58A), // rgba(255,197,138,0.35)
    ),
    FocusStatus(
      id: 'night',
      emoji: '🌙',
      label: _cnNight,
      color: Color(0xFF5B6CFF),
      glowColor: Color(0x4D5B6CFF), // rgba(91,108,255,0.3)
    ),
    FocusStatus(
      id: 'flow',
      emoji: '🚀',
      label: _cnFlow,
      color: Color(0xFF00E6A8),
      glowColor: Color(0x7300E6A8), // rgba(0,230,168,0.45)
    ),
    FocusStatus(
      id: 'timing',
      emoji: '⏱️',
      label: _cnTiming,
      color: Color(0xFF00C2FF),
      glowColor: Color(0x7300C2FF), // rgba(0,194,255,0.45)
    ),
    FocusStatus(
      id: 'studying',
      emoji: '📚',
      label: _cnStudying,
      color: Color(0xFF3ED6C6),
      glowColor: Color(0x663ED6C6), // rgba(62,214,198,0.4)
    ),
    FocusStatus(
      id: 'walking',
      emoji: '🚶',
      label: _cnWalking,
      color: Color(0xFF4DA3FF),
      glowColor: Color(0x664DA3FF), // same as focus, soft blue
    ),
  ];

  static String _cnFocusing(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '专注中' : 'Focused';
  static String _cnSprinting(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '冲刺中' : 'Sprinting';
  static String _cnThinking(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '思考中' : 'Thinking';
  static String _cnResting(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '休息中' : 'Resting';
  static String _cnNight(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '夜间模式' : 'Night Mode';
  static String _cnFlow(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '高效中' : 'In Flow';
  static String _cnTiming(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '计时中' : 'Timing';
  static String _cnStudying(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '学习中' : 'Studying';
  static String _cnWalking(AppLocalizations loc) =>
      loc.language.name == 'chinese' ? '走动一下' : 'Walking';
}
