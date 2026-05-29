/// A single suggested time block within an AI-generated plan.
class PlannedBlock {
  /// Display name for this block (e.g., "Write introduction", "Debug auth flow").
  final String label;

  /// Focus duration in minutes.
  final int durationMinutes;

  /// Break duration in minutes after this block.
  final int breakMinutes;

  /// Task type: core, support, closing, break.
  final String type;

  /// Task ID if this block maps to an existing task, null for breaks/generic.
  final String? taskId;

  /// Strategic reason for this block's placement and duration.
  final String rationale;

  const PlannedBlock({
    required this.label,
    required this.durationMinutes,
    this.breakMinutes = 5,
    this.type = 'core',
    this.taskId,
    required this.rationale,
  });
}

/// Output from the AI task planning pipeline.
class AiPlanningOutput {
  /// Ordered list of planned time blocks.
  final List<PlannedBlock> blocks;

  /// Total focus minutes covered by the plan (excludes breaks).
  final int totalMinutes;

  /// Brief summary of what this plan covers.
  final String taskSummary;

  /// Task type classification.
  final String taskType;

  /// Complexity level.
  final String complexity;

  /// Strategic execution hints.
  final List<String> strategy;

  /// Identified risks.
  final List<String> risks;

  /// Confidence score (0.0–1.0).
  final double confidence;

  const AiPlanningOutput({
    required this.blocks,
    required this.totalMinutes,
    this.taskSummary = '',
    this.taskType = 'mixed',
    this.complexity = 'medium',
    this.strategy = const [],
    this.risks = const [],
    this.confidence = 0.8,
  });

  factory AiPlanningOutput.empty() {
    return const AiPlanningOutput(
      blocks: [],
      totalMinutes: 0,
      strategy: [],
      risks: [],
      confidence: 1.0,
    );
  }
}
