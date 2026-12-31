import 'dart:convert';

import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';

/// The same plan contract is used by the provider, preview, and refinements.
/// Only focus blocks become tasks; rest belongs to the preceding block.
class AiPlanCodec {
  static const maxFocusMinutes = 180;
  static const maxBreakMinutes = 60;
  static const maxPlanMinutes = 24 * 60;
  static const _types = {'core', 'support', 'closing'};

  /// A deterministic budget is used only when the request gives a single
  /// duration (or an explicitly marked total). Multiple task durations,
  /// per-block lengths and rest adjustments are left for the planner.
  static int? parseTargetMinutes(
    String input, {
    bool explicitTotalOnly = false,
  }) {
    final total = RegExp(
      r'(?:总(?:共|计|时长|时间)|总(?=\s*[:：]?\s*[\d零〇一二两三四五六七八九十百半])|一共|合计|整体用时|全部用时|\b(?:total(?: focus)?(?: time)?|overall|available)\b)\s*[:：]?\s*',
      caseSensitive: false,
    ).firstMatch(input);
    if (explicitTotalOnly && total == null) return null;
    final source = total == null ? input : input.substring(total.end);
    const n = r'(?:\d+(?:\.\d+)?|[零〇一二两三四五六七八九十百]+)';
    const hours = r'(?:小时|hours?|hrs?|h(?![a-z]))';
    // A bare 分 can be a score (e.g. 目标90分); it is unambiguous after
    // hours, but is not in itself evidence of a time budget inside prose.
    const mins = r'(?:分钟|mins?(?![a-z])|minutes?(?![a-z]))';
    const compoundMins = '(?:$mins|分)';
    final matches = RegExp(
      '(?<h>$n)\\s*(?:个)?\\s*(?<prehalf>半)?\\s*$hours'
      '(?:\\s*(?<posthalf>半)|\\s*(?<m>$n)\\s*$compoundMins)?'
      '|(?<half>半)\\s*(?:个)?\\s*$hours'
      '|(?<onlym>$n)\\s*$mins',
      caseSensitive: false,
    ).allMatches(source).toList();
    if (matches.isEmpty || total == null && matches.length != 1) return null;
    final match = matches.first;
    // A total marker can describe a count ("总共3轮"), not a duration.
    // Once an explicit duration is given, later per-round details are fine.
    final context = total == null ? source : source.substring(0, match.start);
    if (RegExp(
          r'休息|每[轮次组个段节天日周]|break|per (?:block|round|session)|\beach\b'
          r'|[\d零〇一二两三四五六七八九十百]\s*(?:轮|组|段|次|rounds?\b|blocks?\b|sessions?\b)'
          r'|\d\s*[×x*]\s*(?:\d|$)',
          caseSensitive: false,
        ).hasMatch(context) ||
        RegExp(
          r'^\s*[×x*]\s*\d',
          caseSensitive: false,
        ).hasMatch(source.substring(match.end))) {
      return null;
    }
    final h = _number(match.namedGroup('h'));
    final m = _number(match.namedGroup('m') ?? match.namedGroup('onlym'));
    final half =
        match.namedGroup('prehalf') != null ||
        match.namedGroup('posthalf') != null ||
        match.namedGroup('half') != null;
    if (!h.isFinite || !m.isFinite) return null;
    final minutes = (h * 60 + m + (half ? 30 : 0)).round();
    return minutes >= 1 && minutes <= maxPlanMinutes ? minutes : null;
  }

  static double _number(String? value) {
    if (value == null) return 0;
    final decimal = double.tryParse(value);
    if (decimal != null &&
        decimal.isFinite &&
        decimal >= 0 &&
        decimal <= maxPlanMinutes) {
      return decimal;
    }
    if (decimal != null) return double.nan;
    const digits = {
      '零': 0,
      '〇': 0,
      '一': 1,
      '二': 2,
      '两': 2,
      '三': 3,
      '四': 4,
      '五': 5,
      '六': 6,
      '七': 7,
      '八': 8,
      '九': 9,
    };
    var total = 0;
    var digit = 0;
    for (final c in value.split('')) {
      if (c == '百') {
        total += (digit == 0 ? 1 : digit) * 100;
        digit = 0;
      } else if (c == '十') {
        total += (digit == 0 ? 1 : digit) * 10;
        digit = 0;
      } else {
        digit = digits[c] ?? 0;
      }
    }
    return (total + digit).toDouble();
  }

  static dynamic decodeJson(String raw) {
    final text = raw.trim();
    final fenced = RegExp(
      r'^\x60{3}(?:json)?\s*([\s\S]*?)\s*\x60{3}$',
      caseSensitive: false,
    ).firstMatch(text);
    try {
      return jsonDecode(fenced?.group(1) ?? text);
    } on FormatException {
      // FormatException from jsonDecode includes the raw response. Never
      // expose potential task content or credentials to diagnostics.
      throw const FormatException('Invalid AI JSON.');
    }
  }

  static AiPlanningOutput parse(String raw, {int? targetMinutes}) {
    final decoded = decodeJson(raw);
    if (decoded is! Map<String, dynamic> || decoded['schedule'] is! List) {
      throw const FormatException('Expected a focus schedule.');
    }

    final blocks = <PlannedBlock>[];
    for (final item in decoded['schedule'] as List) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid focus block.');
      }
      final type = item['type'] as String? ?? 'core';
      if (type == 'break') {
        // Older responses represented breaks as independent rows. Keep their
        // timing, but never turn them into a task in the preview/import plan.
        if (blocks.isEmpty) {
          throw const FormatException('A break must follow a focus block.');
        }
        final duration = _integer(item['duration'] ?? item['break_minutes']);
        _checkRange(duration, 1, maxBreakMinutes);
        blocks[blocks.length - 1] = _copy(blocks.last, rest: duration);
        continue;
      }
      final goal = (item['goal'] ?? item['label']) as String?;
      final duration = _integer(item['focus_minutes'] ?? item['duration']);
      final rest = _integer(item['break_minutes'] ?? item['break'] ?? 5);
      if (goal == null || goal.trim().isEmpty || !_types.contains(type)) {
        throw const FormatException('Invalid focus block.');
      }
      _checkRange(duration, 1, maxFocusMinutes);
      _checkRange(rest, 0, maxBreakMinutes);
      blocks.add(
        PlannedBlock(
          label: goal.trim(),
          durationMinutes: duration,
          breakMinutes: rest,
          type: type,
          taskId: item['task_id'] as String?,
          rationale: (item['reason'] ?? item['rationale'] ?? '') as String,
        ),
      );
    }
    if (blocks.isEmpty) return AiPlanningOutput.empty();
    if (blocks.length > maxPlanMinutes ||
        _total(blocks) > maxPlanMinutes && targetMinutes == null) {
      throw const FormatException('Focus plan is too long.');
    }

    final calibrated = targetMinutes == null
        ? blocks
        : _rebalance(blocks, targetMinutes);
    return AiPlanningOutput(
      blocks: calibrated,
      totalMinutes: _total(calibrated),
      taskSummary: decoded['task_summary'] as String? ?? '',
      taskType: decoded['task_type'] as String? ?? 'mixed',
      complexity: decoded['complexity'] as String? ?? 'medium',
      strategy: _strings(decoded['strategy']),
      risks: _strings(decoded['risks']),
      confidence:
          (decoded['confidence'] as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.8,
    );
  }

  /// Serializes the plan that was actually accepted (not the original model
  /// output), so the next refinement never references a stale schedule.
  static String encode(AiPlanningOutput plan) => jsonEncode({
    'type': 'plan',
    'task_summary': plan.taskSummary,
    'task_type': plan.taskType,
    'complexity': plan.complexity,
    'schedule': [
      for (final block in plan.blocks)
        {
          'type': block.type,
          'goal': block.label,
          'focus_minutes': block.durationMinutes,
          'break_minutes': block.breakMinutes,
          'reason': block.rationale,
          if (block.taskId != null) 'task_id': block.taskId,
        },
    ],
    'total_time': _total(plan.blocks),
    'strategy': plan.strategy,
    'risks': plan.risks,
    'confidence': plan.confidence,
  });

  static AiPlanningOutput refine(
    AiPlanningOutput previous,
    String raw, {
    int? targetMinutes,
  }) {
    final decoded = decodeJson(raw);
    if (decoded is! List || decoded.isEmpty || previous.blocks.isEmpty) {
      throw const FormatException('Expected plan refinement actions.');
    }
    final target = targetMinutes ?? previous.totalMinutes;
    _checkRange(target, 1, maxPlanMinutes);
    var blocks = List<PlannedBlock>.from(previous.blocks);
    var weighting = 'preserve';
    var changedCount = false;
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid refinement action.');
      }
      switch (item['action']) {
        case 'reduce_blocks':
          final count = _integer(item['target_count']);
          _checkRange(count, 1, blocks.length);
          while (blocks.length > count) {
            // Merge the smallest adjacent pair, retaining both task labels.
            // A merged block can only keep an ID if both refer to that task.
            var index = 0;
            for (var i = 1; i < blocks.length - 1; i++) {
              if (blocks[i].durationMinutes + blocks[i + 1].durationMinutes <
                  blocks[index].durationMinutes +
                      blocks[index + 1].durationMinutes) {
                index = i;
              }
            }
            final a = blocks[index];
            final b = blocks[index + 1];
            blocks.replaceRange(index, index + 2, [
              PlannedBlock(
                label: a.label == b.label ? a.label : '${a.label} + ${b.label}',
                durationMinutes: a.durationMinutes + b.durationMinutes,
                breakMinutes: b.breakMinutes,
                type: a.type == b.type ? a.type : 'core',
                taskId: a.taskId == b.taskId ? a.taskId : null,
                rationale: [
                  a.rationale,
                  b.rationale,
                ].where((s) => s.isNotEmpty).toSet().join(' / '),
              ),
            ]);
          }
          changedCount = true;
        case 'increase_blocks':
          final count = _integer(item['target_count']);
          _checkRange(count, blocks.length, target);
          // Repeatedly split the longest block, preserving order and IDs.
          if (_total(blocks) < count) blocks = _rebalance(blocks, target);
          while (blocks.length < count) {
            var index = 0;
            for (var i = 1; i < blocks.length; i++) {
              if (blocks[i].durationMinutes > blocks[index].durationMinutes) {
                index = i;
              }
            }
            final original = blocks[index];
            if (original.durationMinutes < 2) {
              throw const FormatException('Not enough focus minutes to split.');
            }
            final half = original.durationMinutes ~/ 2;
            blocks.replaceRange(index, index + 1, [
              _copy(
                original,
                label: '${original.label} (1)',
                focus: half,
                rest: 5,
              ),
              _copy(
                original,
                label: '${original.label} (2)',
                focus: original.durationMinutes - half,
              ),
            ]);
          }
          changedCount = true;
        case 'set_break':
          final index = _integer(item['index']);
          final minutes = _integer(item['break_minutes']);
          _checkRange(index, 0, blocks.length - 1);
          _checkRange(minutes, 0, maxBreakMinutes);
          blocks[index] = _copy(blocks[index], rest: minutes);
        case 'redistribute':
          final strategy = item['strategy'];
          if (!['even', 'stagger', 'front_load'].contains(strategy)) {
            throw const FormatException('Invalid redistribution strategy.');
          }
          weighting = strategy as String;
        case 'adjust_block':
          final index = _integer(item['index']);
          final goal = item['goal'];
          _checkRange(index, 0, blocks.length - 1);
          if (goal is! String || goal.trim().isEmpty) {
            throw const FormatException('Invalid focus goal.');
          }
          blocks[index] = _copy(blocks[index], label: goal.trim());
        default:
          throw const FormatException('Unknown refinement action.');
      }
    }
    if (changedCount || target != _total(blocks) || weighting != 'preserve') {
      blocks = _rebalance(blocks, target, weighting: weighting);
    }
    return AiPlanningOutput(
      blocks: blocks,
      totalMinutes: _total(blocks),
      taskSummary: previous.taskSummary,
      taskType: previous.taskType,
      complexity: previous.complexity,
      strategy: previous.strategy,
      risks: previous.risks,
      confidence: previous.confidence,
    );
  }

  /// Allocate positive integer minutes exactly, maintaining block order and
  /// relative model intent wherever possible. Reject impossible constraints
  /// rather than quietly creating synthetic tasks or truncating user tasks.
  static List<PlannedBlock> _rebalance(
    List<PlannedBlock> blocks,
    int target, {
    String weighting = 'preserve',
  }) {
    _checkRange(target, 1, maxPlanMinutes);
    if (target < blocks.length || target > blocks.length * maxFocusMinutes) {
      throw const FormatException('Focus budget does not fit the schedule.');
    }
    if (weighting == 'preserve' &&
        _total(blocks) == target &&
        blocks.every((b) => b.durationMinutes <= maxFocusMinutes)) {
      return blocks;
    }

    final weights = [
      for (var i = 0; i < blocks.length; i++)
        switch (weighting) {
          'even' => 1,
          'stagger' => i.isEven ? 3 : 2,
          'front_load' => blocks.length - i,
          _ => blocks[i].durationMinutes,
        },
    ];
    final weightTotal = weights.fold<int>(0, (sum, weight) => sum + weight);
    final ideal = weights.map((w) => w * target / weightTotal).toList();
    final minutes = ideal
        .map((m) => m.floor().clamp(1, maxFocusMinutes))
        .toList();
    var diff = target - minutes.fold<int>(0, (sum, value) => sum + value);
    // Largest-remainder allocation, also handling lower/upper clamped blocks.
    while (diff != 0) {
      var best = -1;
      var bestScore = -double.infinity;
      for (var i = 0; i < minutes.length; i++) {
        if (diff > 0 && minutes[i] == maxFocusMinutes ||
            diff < 0 && minutes[i] == 1) {
          continue;
        }
        final score = diff > 0 ? ideal[i] - minutes[i] : minutes[i] - ideal[i];
        if (score > bestScore) {
          best = i;
          bestScore = score;
        }
      }
      if (best < 0) throw const FormatException('Invalid focus budget.');
      minutes[best] += diff.sign;
      diff -= diff.sign;
    }
    return [
      for (var i = 0; i < blocks.length; i++)
        _copy(blocks[i], focus: minutes[i]),
    ];
  }

  static int _integer(dynamic value) {
    if (value is! num || !value.isFinite || value != value.roundToDouble()) {
      throw const FormatException('Expected integer minutes or index.');
    }
    return value.toInt();
  }

  static void _checkRange(int value, int min, int max) {
    if (value < min || value > max) {
      throw const FormatException('Refinement value is out of range.');
    }
  }

  static int _total(List<PlannedBlock> blocks) =>
      blocks.fold(0, (sum, b) => sum + b.durationMinutes);

  static List<String> _strings(dynamic value) =>
      value is List ? value.whereType<String>().toList() : [];

  static PlannedBlock _copy(
    PlannedBlock block, {
    String? label,
    int? focus,
    int? rest,
  }) => PlannedBlock(
    label: label ?? block.label,
    durationMinutes: focus ?? block.durationMinutes,
    breakMinutes: rest ?? block.breakMinutes,
    type: block.type,
    taskId: block.taskId,
    rationale: block.rationale,
  );
}
