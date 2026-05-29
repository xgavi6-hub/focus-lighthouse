import 'package:focus_lighthouse/core/domain/entities/ai_planning_output.dart';

/// UI-level state for the planning tab in the AI page.
enum AiPlanStatus { idle, loading, loaded, error }

class AiPlanState {
  final AiPlanStatus status;
  final AiPlanningOutput? currentPlan;
  final String? errorMessage;

  const AiPlanState({
    this.status = AiPlanStatus.idle,
    this.currentPlan,
    this.errorMessage,
  });

  AiPlanState copyWith({
    AiPlanStatus? status,
    AiPlanningOutput? currentPlan,
    String? errorMessage,
    bool clearError = false,
    bool clearPlan = false,
  }) {
    return AiPlanState(
      status: status ?? this.status,
      currentPlan: clearPlan ? null : (currentPlan ?? this.currentPlan),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  factory AiPlanState.initial() => const AiPlanState();
}
