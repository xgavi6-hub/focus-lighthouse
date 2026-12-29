import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/pages/ai_settings_page.dart';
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

    final config = ref.watch(aiProviderConfigProvider);
    final current = config.asData?.value;
    if (current == null) {
      return AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(loc.lighthouseAi), centerTitle: true),
          body: Center(
            child: config.isLoading
                ? const CircularProgressIndicator()
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 48,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          config.hasError ? loc.aiStoreError : loc.aiSetupHint,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: config.hasError
                              ? () => ref.invalidate(aiProviderConfigProvider)
                              : () => AiSettingsPage.open(context),
                          child: Text(
                            config.hasError ? loc.retry : loc.aiSetup,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      );
    }
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Column(
            children: [
              Text(loc.lighthouseAi),
              Text(
                '${current.providerName} · ${current.model}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: loc.aiSettings,
              icon: const Icon(Icons.tune),
              onPressed: () => AiSettingsPage.open(context),
            ),
          ],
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
                Tab(
                  icon: const Icon(Icons.auto_awesome, size: 20),
                  text: loc.planTab,
                ),
                Tab(
                  icon: const Icon(Icons.analytics, size: 20),
                  text: loc.analyzeTab,
                ),
                Tab(
                  icon: const Icon(Icons.psychology, size: 20),
                  text: loc.insightsTab,
                ),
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
