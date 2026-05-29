import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/ai/presentation/providers/ai_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_analysis_view.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_insights_view.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_planning_form.dart';
import 'package:focus_lighthouse/shared/widgets/app_background.dart';

/// Main page for Lighthouse AI — the AI-powered productivity hub.
///
/// Three tabs with enhanced streaming UX:
/// - Plan: Real-time streaming AI task planning with typewriter effect
/// - Analyze: Productized focus analysis with burnout detection
/// - Insights: Behavioral insights and personalized suggestions
///
/// The streaming flow for the Plan tab goes:
/// idle → thinking → streaming → completed, with error recovery.
class AiPage extends ConsumerStatefulWidget {
  const AiPage({super.key});

  @override
  ConsumerState<AiPage> createState() => _AiPageState();
}

class _AiPageState extends ConsumerState<AiPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      // Cancel any in-progress streaming when switching away from Plan tab
      if (_tabController.index != 0) {
        ref.read(aiPlanStreamProvider.notifier).cancel();
      }
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(loc.lighthouseAi),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: TabBar(
            controller: _tabController,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            tabs: [
              Tab(icon: const Icon(Icons.auto_awesome, size: 20), text: loc.planTab),
              Tab(icon: const Icon(Icons.analytics, size: 20), text: loc.analyzeTab),
              Tab(icon: const Icon(Icons.psychology, size: 20), text: loc.insightsTab),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          AiPlanningForm(),
          AiAnalysisView(),
          AiInsightsView(),
        ],
      ),
      ),
    );
  }
}
