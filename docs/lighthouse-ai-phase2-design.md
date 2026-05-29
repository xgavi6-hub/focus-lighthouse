# Lighthouse AI — Phase 2: Productization Design

## 1. Architecture Overview (Phase 2)

```
┌─────────────────────────────────────────────────────────────────┐
│                     PRESENTATION LAYER                          │
│                                                                 │
│  AiHubPage (redesigned)                                        │
│  ├── AiDailyBriefingView    ← morning summary                  │
│  ├── AiPlanningTab          ← upgraded planning               │
│  ├── AiAnalysisTab          ← advanced rhythm analysis        │
│  ├── AiInsightFeedTab       ← accumulating insight stream     │
│  └── AiMemoryDebugView      ← (dev only) memory inspector     │
│                                                                 │
│  Providers (minimal rebuild):                                   │
│  ├── aiHubProvider          ← aggregates briefing + insights   │
│  ├── aiPlanProvider         ← upgraded planning (keeps existing)│
│  ├── aiAnalysisProvider     ← enhanced (keeps existing)       │
│  ├── aiInsightFeedProvider  ← new: accumulating feed          │
│  ├── aiStreamingProvider    ← new: stream chunk state         │
│  └── aiMemoryProvider       ← new: memory summary             │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│                       DOMAIN LAYER                              │
│                                                                 │
│  Use Cases (new/enhanced):                                      │
│  ├── PlanTasksUseCase           ← existing, enhanced           │
│  ├── AnalyzeFocusUseCase        ← existing, enhanced           │
│  ├── GenerateInsightsUseCase    ← renamed: insight feed       │
│  ├── GenerateDailyBriefingUseCase  ← new                      │
│  ├── SummarizeMemoryUseCase        ← new                      │
│  └── RetrieveRelevantMemoryUseCase ← new                      │
│                                                                 │
│  Repository (extended):                                         │
│  └── AiRepository               ← add: memory, briefing       │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│                       DATA LAYER                                │
│                                                                 │
│  AiDataAccess                  ← existing, extended            │
│  AiMemoryDatasource            ← new: Isar memory collection  │
│  AiRepositoryImpl              ← existing, extended            │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│                       CORE LAYER                                │
│                                                                 │
│  core/services/ai/                                              │
│  ├── ai_service.dart           ← existing interface, extended │
│  ├── providers/                                               │
│  │   ├── ai_provider_config.dart    ← provider enum + config  │
│  │   ├── deepseek_provider.dart     ← DeepSeek API            │
│  │   ├── gemini_provider.dart       ← Gemini API              │
│  │   ├── claude_provider.dart       ← Claude API              │
│  │   └── ai_provider_factory.dart   ← factory + switch        │
│  ├── ai_streaming_response.dart     ← streaming wrapper       │
│  ├── ai_token_tracker.dart          ← usage tracking          │
│  ├── ai_retry_handler.dart          ← retry + timeout         │
│  ├── mock_ai_service.dart           ← existing, enhanced      │
│  └── prompt_builder.dart            ← existing, extended      │
│                                                                 │
│  core/domain/entities/                                          │
│  ├── ai_memory_entry.dart           ← memory entity            │
│  ├── ai_daily_briefing.dart         ← briefing entity          │
│  ├── ai_insight_feed_entry.dart     ← feed entry entity        │
│  └── (existing entities extended)                              │
│                                                                 │
│  core/storage/                                                  │
│  └── ai_memory_collection.dart      ← Isar collection schema   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## 2. AI Pipeline (End-to-End Flow)

```
┌──────────┐    ┌──────────────┐    ┌─────────────┐    ┌──────────┐
│  Trigger │───▶│ Data Gather  │───▶│ Prompt Build │───▶│ LLM Call │
└──────────┘    └──────────────┘    └─────────────┘    └──────────┘
     │               │                     │                 │
  - app launch    AiDataAccess         PromptBuilder      AiProvider
  - user tap      AiMemoryDS          + MemoryContext     (streaming)
  - schedule                                               │
     │                                          ┌──────────┘
     │                                          ▼
     │                                    ┌──────────┐
     │                                    │  Parse    │
     │                                    │ Response  │
     │                                    └──────────┘
     │                                          │
     │                              ┌───────────┼───────────┐
     │                              ▼           ▼           ▼
     │                         Structured   Insight      Memory
     │                         Output       Feed Entry   Update
     │                              │           │           │
     │                              ▼           ▼           ▼
     │                         AiPlanState  AiFeedState  AiMemory
     │                         (Riverpod)   (Riverpod)   (Isar)
     │
     ▼
  ┌────────────────────────────────────────────────────┐
  │                 OFFLINE FALLBACK                   │
  │  if (no API key || network error || rate limit)    │
  │  → MockAiService (rule-based, instant)            │
  │  → cached last result (if fresh < 24h)            │
  └────────────────────────────────────────────────────┘
```

### Pipeline Stages Detail

**Stage 1 — Trigger:**
- App launch → Daily Briefing auto-trigger
- User taps "Generate Plan" → Planning pipeline
- Pull-to-refresh on Insights tab → Insight generation
- Background cron (future) → Periodic analysis

**Stage 2 — Data Gather:**
- `AiDataAccess` fetches: pending tasks, recent sessions, streak data
- `AiMemoryDatasource` fetches: relevant memory entries (last 14 days, high importance)
- Memory context injected into prompt as system message

**Stage 3 — Prompt Build:**
- `PromptBuilder` constructs provider-agnostic prompt
- Injects: task list, session history, memory context, user preferences
- Each provider has a thin adapter that maps to its native format

**Stage 4 — LLM Call:**
- `AiProviderFactory` selects provider based on config
- Call goes through `AiRetryHandler` (3 retries, exponential backoff)
- `AiTokenTracker` records tokens used (cost tracking)
- `AiStreamingResponse` emits chunks through a Riverpod `StreamProvider`

**Stage 5 — Parse Response:**
- Provider adapter parses raw response into `AiPlanningOutput`, `AiAnalysisResult`, etc.
- Structured output validated against entity schemas
- Failed parse → retry once, then fall back to MockAiService

**Stage 6 — Persist & Update State:**
- Insight → appended to `ai_insight_feed` collection (Isar)
- Memory delta → merged into `ai_memory` collection (Isar)
- Plan/Analysis → emitted to Riverpod state (transient, not persisted)

## 3. Memory System

### 3.1 Data Model

```dart
// core/domain/entities/ai_memory_entry.dart

@collection  // Isar
class AiMemoryCollection {
  Id id = Isar.autoIncrement;
  
  @Index(unique: true)
  late String memoryId;        // UUID
  
  @Index()
  late String userId;
  
  late String category;        // focus_time | peak_hours | procrastination |
                                // task_type | interruption | sleep_trend |
                                // energy_pattern | general
  
  late String summary;         // Compressed factual statement
                               // e.g. "User consistently completes 25min
                               //        sessions at 90% rate in mornings"
  
  late double importanceScore; // 0.0 – 1.0, computed by algorithm
                               // decays over time unless reinforced
  
  late int reinforcementCount; // How many times this pattern was observed
  
  late DateTime createdAt;
  late DateTime lastReinforcedAt;
  
  @enumerated
  late MemoryDecayState decayState; // fresh | fading | archived
  
  // Raw data backing this memory (for summarization)
  late String evidenceJson;    // JSON: list of session IDs / dates
}

enum MemoryDecayState { fresh, fading, archived }
```

### 3.2 Memory Lifecycle

```
OBSERVE ──▶ EXTRACT ──▶ MERGE ──▶ REINFORCE ──▶ DECAY ──▶ ARCHIVE

OBSERVE:   After each completed session or analysis run,
           extractPatterns() runs over recent sessions.

EXTRACT:   Rule-based detectors identify patterns:
           - peakHourDetector:   finds most productive 2-hour windows
           - durationPreference:  finds most common completed session length
           - procrastinationDetector: finds tasks repeatedly rescheduled
           - interruptionPattern: finds sessions abandoned at specific times
           - energyCurveDetector:  finds declining completion rates over day

MERGE:     New pattern compared against existing memories.
           If similar (cosine similarity on category + evidence):
             → reinforce: importanceScore += 0.05, reinforcementCount++
           If new:
             → create: importanceScore = 0.3 (baseline)

REINFORCE: Each time the same pattern is observed:
           importanceScore = min(1.0, importanceScore + 0.05 * reinforcementCount)
           lastReinforcedAt = now

DECAY:     Daily background task:
           for each memory where decayState == fresh:
             daysSinceReinforcement = now - lastReinforcedAt
             if (daysSinceReinforcement > 7):
               importanceScore *= 0.9  // 10% decay per week
               if (importanceScore < 0.2):
                 decayState = fading
             if (daysSinceReinforcement > 30 && importanceScore < 0.1):
               decayState = archived
```

### 3.3 Memory Retrieval

```dart
/// Returns top-N most relevant memories for prompt injection.
/// Relevance = importanceScore * recencyBoost * categoryMatch
Future<List<AiMemoryEntry>> retrieveRelevantMemory({
  required String userId,
  required List<String> categories,  // which categories to pull
  int limit = 10,
}) async {
  final all = await memoryCollection
      .filter()
      .userIdEqualTo(userId)
      .and()
      .decayStateNotEqualTo(MemoryDecayState.archived)
      .findAll();
  
  // Score and sort
  final scored = all.map((m) {
    final daysAgo = DateTime.now().difference(m.lastReinforcedAt).inDays;
    final recencyBoost = 1.0 / (1.0 + daysAgo * 0.1);
    final categoryMatch = categories.contains(m.category) ? 1.5 : 0.5;
    final score = m.importanceScore * recencyBoost * categoryMatch;
    return (memory: m, score: score);
  }).toList();
  
  scored.sort((a, b) => b.score.compareTo(a.score));
  return scored.take(limit).map((s) => s.memory).toList();
}
```

### 3.4 Summarize Memory (for prompt context)

```dart
Future<String> summarizeMemory({
  required String userId,
}) async {
  final memories = await retrieveRelevantMemory(
    userId: userId,
    categories: ['focus_time', 'peak_hours', 'energy_pattern', 'procrastination'],
    limit: 8,
  );
  
  if (memories.isEmpty) return 'No long-term behavior data yet.';
  
  final buffer = StringBuffer('LONG-TERM BEHAVIOR PATTERNS:\n');
  for (final m in memories) {
    buffer.writeln('- [${m.category}] ${m.summary} '
        '(confidence: ${m.importanceScore.toStringAsFixed(0)}%, '
        'observed ${m.reinforcementCount}x)');
  }
  return buffer.toString();
}
```

## 4. Streaming Flow

### 4.1 Streaming Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                     AiStreamingResponse<T>                    │
│                                                              │
│  Stream<T> stream;        // typed chunks from LLM           │
│  String rawBuffer = '';   // accumulated raw text            │
│  T? parsedResult;         // final parsed struct             │
│  bool isComplete = false;                                     │
│  DateTime startedAt;                                         │
│  int tokensUsed = 0;                                         │
│                                                              │
│  factory AiStreamingResponse.fromProvider({                   │
│    required AiProviderType provider,                          │
│    required String prompt,                                    │
│    required T Function(String raw) parser,                    │
│  })                                                          │
│                                                              │
│  // Internal:                                               │
│  Stream<String> _rawStream;   // SSE from HTTP client        │
│  Timer? _timeoutTimer;                                       │
│  bool _cancelled = false;                                    │
│                                                              │
│  void cancel();             // cancels HTTP request           │
│                                                              │
└──────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌──────────────────────────────────────────────────────────────┐
│              aiStreamingProvider (Riverpod)                    │
│                                                              │
│  // Per-request streaming state                              │
│  class AiStreamingState {                                    │
│    final AiStreamStatus status;   // idle|connecting|        │
│                                   // streaming|done|error    │
│    final String accumulatedText;  // current raw text       │
│    final List<String> chunks;     // all received chunks    │
│    final int tokensSoFar;                                    │
│    final Object? error;                                      │
│  }                                                           │
│                                                              │
│  // The provider is a Family provider keyed by request ID    │
│  // Each UI widget watches its own request ID                │
│  final aiStreamingProvider =                                  │
│      StreamProvider.family<AiStreamingState, String>(        │
│    (ref, requestId) { ... }                                  │
│  );                                                          │
└──────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌──────────────────────────────────────────────────────────────┐
│                      UI Layer                                 │
│                                                              │
│  // Widget watches streaming state                           │
│  final streaming = ref.watch(                                │
│      aiStreamingProvider(currentRequestId));                 │
│                                                              │
│  streaming.when(                                             │
│    data: (state) {                                           │
│      switch (state.status) {                                 │
│        case streaming:                                       │
│          return TypewriterText(state.accumulatedText);       │
│        case done:                                            │
│          return ParsedResultView(state.parsedResult);        │
│      }                                                       │
│    },                                                        │
│  );                                                          │
└──────────────────────────────────────────────────────────────┘
```

### 4.2 Streaming Sequence (Planning Example)

```
User taps "Generate Plan"
  │
  ▼
AiPlanNotifier.generatePlan()
  │
  ├── state = AiPlanState(status: connecting)
  │
  ├── AiDataAccess.getPendingTasks()
  ├── AiDataAccess.getSessionSummaries()
  ├── AiMemoryDatasource.retrieveRelevantMemory()
  │
  ├── PromptBuilder.buildPlanningPrompt(input, memoryContext)
  │
  ├── AiStreamingResponse<AiPlanningOutput>.fromProvider(
  │     provider: currentProvider,
  │     prompt: fullPrompt,
  │     parser: PlanOutputParser.parse,
  │   )
  │
  ├── stream.listen(
  │     onData: (chunk) {
  │       // Update streaming state → UI shows typewriter text
  │       ref.read(aiStreamingProvider(requestId).notifier)
  │          .addChunk(chunk);
  │     },
  │     onDone: () {
  │       // Parse complete response
  │       final plan = PlanOutputParser.parse(accumulated);
  │       ref.read(aiPlanStateProvider.notifier)
  │          .setPlan(plan);
  │       // Record token usage
  │       ref.read(aiTokenTrackerProvider.notifier)
  │          .record(provider, tokensUsed);
  │       // Update memory
  │       ref.read(aiMemoryProvider.notifier)
  │          .extractAndMerge(sessions);
  │     },
  │     onError: (e) {
  │       // Fall back to mock
  │       final plan = await mockService.planTasks(input);
  │       ref.read(aiPlanStateProvider.notifier).setPlan(plan);
  │     },
  │     cancelOnError: false,
  │   );
  │
  └── return requestId; // UI can cancel with this ID
```

## 5. Provider Graph

```
                     ┌──────────────────┐
                     │  aiProviderConfig │  (SharedPreferences)
                     │  Provider         │
                     └────────┬─────────┘
                              │ watch
         ┌────────────────────┼────────────────────┐
         ▼                    ▼                    ▼
┌─────────────────┐  ┌───────────────┐  ┌──────────────────┐
│ deepseekProvider│  │ geminiProvider│  │  claudeProvider  │
│ Provider        │  │ Provider      │  │  Provider        │
└────────┬────────┘  └───────┬───────┘  └────────┬─────────┘
         │                   │                    │
         └───────────────────┼────────────────────┘
                             │ factory selects
                             ▼
                    ┌─────────────────┐
                    │  aiService       │  ← existing interface
                    │  Provider        │
                    └────────┬────────┘
                             │
              ┌──────────────┼──────────────┐
              ▼              ▼              ▼
     ┌────────────┐  ┌────────────┐  ┌────────────┐
     │ aiDataAccess│  │aiMemoryData│  │ promptBuild│
     │ Provider    │  │source Prov │  │er Provider │
     └──────┬─────┘  └─────┬──────┘  └──────┬─────┘
            │              │                │
            ▼              ▼                │
     ┌────────────┐  ┌────────────┐         │
     │ isarService │  │aiMemoryColl│         │
     │ Provider    │  │ection (Isar│         │
     └────────────┘  └────────────┘         │
                                            │
     ┌──────────────────────────────────────┘
     │
     ▼
┌──────────────────────────────────────────────────────────┐
│                    USE CASE PROVIDERS                     │
│                                                          │
│  planTasksUC      ← Provider (depends: aiRepo, memory)   │
│  analyzeFocusUC   ← Provider (depends: aiRepo, memory)   │
│  generateInsights ← Provider (depends: aiRepo, memory)   │
│  dailyBriefingUC  ← Provider (depends: aiRepo, memory)   │
│  summarizeMemory  ← Provider (depends: aiMemoryDS)       │
│                                                          │
├──────────────────────────────────────────────────────────┤
│                    STATE PROVIDERS                        │
│                                                          │
│  aiHubState       ← StateNotifier (briefing + aggregate) │
│  aiPlanState      ← StateNotifier (existing, enhanced)   │
│  aiAnalysisResult ← FutureProvider (existing, enhanced)  │
│  aiInsightFeed    ← StateNotifier (accumulating feed)    │
│  aiStreamingState ← StreamProvider.family (per-request)  │
│  aiMemoryState    ← FutureProvider (summary view)        │
│  aiTokenUsage     ← StateNotifier (cumulative usage)     │
│                                                          │
│  NOTE: All state providers use `select` for fine-grained │
│        rebuilds. No provider watches another provider's  │
│        entire state — only specific fields.              │
└──────────────────────────────────────────────────────────┘
```

### Minimal Rebuild Pattern

```dart
// BAD: entire state rebuild
final planState = ref.watch(aiPlanStateProvider);

// GOOD: select specific field
final planStatus = ref.watch(
  aiPlanStateProvider.select((s) => s.status),
);

// Only rebuilds when status changes, not when plan blocks update
```

## 6. Token Cost Control

### 6.1 AiTokenTracker

```dart
// core/services/ai/ai_token_tracker.dart

class AiTokenTracker {
  // In-memory counter (reset on app restart)
  int _sessionTokens = 0;
  
  // Persisted counters (SharedPreferences)
  int _dailyTokens = 0;
  int _monthlyTokens = 0;
  DateTime _dailyResetDate = DateTime.now();
  
  // Cost per 1K tokens (USD)
  static const Map<AiProviderType, double> _costPer1KInput = {
    AiProviderType.deepseek: 0.00014,   // $0.14/M input
    AiProviderType.gemini:    0.000075,  // $0.075/M input (Gemini Flash)
    AiProviderType.claude:    0.003,     // $3/M input (Haiku)
  };
  
  static const Map<AiProviderType, double> _costPer1KOutput = {
    AiProviderType.deepseek: 0.00028,
    AiProviderType.gemini:    0.00030,
    AiProviderType.claude:    0.015,
  };
  
  /// Check if request is within budget
  bool canMakeRequest({
    required int estimatedInputTokens,
    required int estimatedOutputTokens,
  }) {
    final estimatedCost = _estimateCost(estimatedInputTokens, estimatedOutputTokens);
    return estimatedCost <= _remainingDailyBudget();
  }
  
  /// Record token usage after a completed request
  void record({
    required AiProviderType provider,
    required int inputTokens,
    required int outputTokens,
  }) {
    _sessionTokens += inputTokens + outputTokens;
    _dailyTokens += inputTokens + outputTokens;
    _monthlyTokens += inputTokens + outputTokens;
    _persist();
  }
  
  /// Estimate tokens for a prompt (rough: 1 token ≈ 4 chars)
  int estimateTokens(String text) => (text.length / 4).ceil();
  
  double _estimateCost(int input, int output) {
    final provider = _currentProvider;
    final inputCost = (input / 1000) * (_costPer1KInput[provider] ?? 0);
    final outputCost = (output / 1000) * (_costPer1KOutput[provider] ?? 0);
    return inputCost + outputCost;
  }
  
  // Budget: $0.50/day (configurable)
  static const double dailyBudget = 0.50;
  static const double monthlyBudget = 5.00;
}
```

### 6.2 Cost-Saving Strategies

1. **Prompt Compression:** Memory context limited to 500 chars; task list truncated to 10 items
2. **Response Caching:** Identical prompts within 1 hour return cached result
3. **Lazy LLM Calls:** Analysis only runs when user views the tab (not on app launch)
4. **Mock Fallback:** If daily budget exceeded, fall back to MockAiService with a subtle indicator
5. **Tiered Quality:** 
   - "Quick" mode: smaller prompt, smaller model → cheaper
   - "Deep" mode: full prompt, best model → more expensive
6. **Batch Processing:** Combine multiple insight generations into one API call

## 7. Local Caching Strategy

### 7.1 Cache Layers

```
Layer 1: In-Memory (Riverpod State)
  - Current plan, analysis, insights
  - Lifetime: until provider is disposed (tab switch)
  - Invalidated on: manual refresh, new data

Layer 2: Isar Cache (ai_cache collection)
  - Last N analysis results, briefing
  - Lifetime: 24 hours or until invalidated
  - Invalidated on: new session completed, date change

Layer 3: SharedPreferences (config only)
  - Provider selection, API key (hashed), budget settings
  - Lifetime: until user changes
```

### 7.2 Cache Collection Schema

```dart
@collection
class AiCacheCollection {
  Id id = Isar.autoIncrement;
  
  @Index(unique: true)
  late String cacheKey;          // e.g. "briefing_2026-05-02_userId"
  
  late String responseJson;      // serialized AI output
  late int tokensUsed;
  late String providerUsed;      // "mock" | "deepseek" | "gemini" | "claude"
  
  late DateTime createdAt;
  late DateTime expiresAt;       // createdAt + 24h
  
  @Index()
  late String userId;
}
```

### 7.3 Cache Flow

```
Request → check Isar cache (same key, not expired)
  ├── HIT → return cached result (skip LLM call)
  └── MISS → call LLM → store in cache → return result
```

### 7.4 When to Bypass Cache

- User explicitly taps "Refresh" or "Regenerate"
- New focus session completed since cache was created
- More than 1 hour since cache creation (for analysis)
- Different provider selected (caches are provider-specific)

## 8. Offline Degradation Strategy

### 8.1 Degradation Levels

```
Level 0: Full Online
  - Real LLM API available
  - Streaming responses
  - Memory updates on every interaction
  - Full analysis depth

Level 1: API Degraded (network error, rate limit)
  - Fall back to MockAiService
  - No streaming (instant mock results)
  - Memory updates still work (rule-based extraction)
  - Cached last result shown if fresh
  - UI shows subtle "offline" indicator

Level 2: No Network
  - MockAiService for all AI features
  - Memory extraction works locally
  - Daily briefing uses rule-based template
  - Insights generated from local pattern detection
  - Plan uses priority + duration heuristics

Level 3: Database Error
  - In-memory only (no persistence)
  - MockAiService with empty context
  - "Database unavailable" banner
  - Basic functionality preserved
```

### 8.2 Degradation Detection

```dart
class AiServiceDegradationNotifier extends StateNotifier<AiDegradationLevel> {
  Future<AiDegradationLevel> checkStatus() async {
    // 1. Check network
    final hasNetwork = await connectivity.check();
    if (!hasNetwork) return AiDegradationLevel.noNetwork;
    
    // 2. Check API key
    final hasKey = ref.read(aiProviderConfigProvider).hasApiKey;
    if (!hasKey) return AiDegradationLevel.apiDegraded;
    
    // 3. Check budget
    final canAfford = ref.read(aiTokenTrackerProvider).canMakeRequest(...);
    if (!canAfford) return AiDegradationLevel.apiDegraded;
    
    return AiDegradationLevel.fullOnline;
  }
}
```

## 9. File Structure (Phase 2 Additions)

```
lib/
├── core/
│   ├── domain/entities/
│   │   ├── ai_memory_entry.dart          ← NEW
│   │   ├── ai_daily_briefing.dart        ← NEW
│   │   └── ai_insight_feed_entry.dart    ← NEW
│   │
│   ├── services/ai/
│   │   ├── ai_service.dart               ← EXTEND (add streaming, memory methods)
│   │   ├── ai_streaming_response.dart     ← NEW
│   │   ├── ai_token_tracker.dart          ← NEW
│   │   ├── ai_retry_handler.dart          ← NEW
│   │   ├── ai_cache_manager.dart          ← NEW
│   │   ├── ai_degradation_detector.dart   ← NEW
│   │   ├── mock_ai_service.dart           ← EXTEND
│   │   ├── prompt_builder.dart            ← EXTEND
│   │   ├── ai_service_provider.dart       ← EXTEND
│   │   └── providers/
│   │       ├── ai_provider_config.dart     ← NEW
│   │       ├── ai_provider_factory.dart    ← NEW
│   │       ├── deepseek_provider.dart      ← NEW
│   │       ├── gemini_provider.dart        ← NEW
│   │       └── claude_provider.dart        ← NEW
│   │
│   └── storage/
│       ├── ai_memory_collection.dart       ← NEW
│       └── ai_cache_collection.dart        ← NEW
│
├── features/ai/
│   ├── domain/
│   │   ├── entities/
│   │   │   ├── ai_plan_state.dart          ← EXISTING
│   │   │   ├── ai_hub_state.dart           ← NEW
│   │   │   └── ai_feed_state.dart          ← NEW
│   │   ├── repository/
│   │   │   └── ai_repository.dart          ← EXTEND
│   │   └── usecases/
│   │       ├── plan_tasks_usecase.dart      ← ENHANCE
│   │       ├── analyze_focus_usecase.dart   ← ENHANCE
│   │       ├── generate_insights_usecase.dart ← ENHANCE
│   │       ├── generate_daily_briefing.dart  ← NEW
│   │       ├── summarize_memory.dart        ← NEW
│   │       └── extract_memory_patterns.dart  ← NEW
│   │
│   ├── data/
│   │   ├── datasource/
│   │   │   ├── ai_data_access.dart          ← EXISTING, EXTEND
│   │   │   └── ai_memory_datasource.dart    ← NEW
│   │   └── repository_impl/
│   │       └── ai_repository_impl.dart      ← EXTEND
│   │
│   └── presentation/
│       ├── pages/
│       │   └── ai_page.dart                 ← ENHANCE (becomes AiHubPage)
│       ├── providers/
│       │   ├── ai_provider.dart             ← EXTEND
│       │   ├── ai_streaming_provider.dart   ← NEW
│       │   ├── ai_memory_provider.dart       ← NEW
│       │   ├── ai_token_provider.dart        ← NEW
│       │   └── ai_degradation_provider.dart  ← NEW
│       └── widgets/
│           ├── ai_planning_form.dart         ← ENHANCE
│           ├── ai_planning_result.dart       ← ENHANCE
│           ├── ai_analysis_view.dart         ← ENHANCE
│           ├── ai_insights_view.dart         ← ENHANCE
│           ├── ai_daily_briefing_view.dart   ← NEW
│           ├── ai_insight_feed_view.dart     ← NEW
│           ├── ai_thinking_indicator.dart    ← NEW
│           ├── ai_typewriter_text.dart       ← NEW
│           ├── ai_skeleton_loading.dart       ← NEW
│           └── ai_breathing_lighthouse.dart  ← NEW
```

## 10. Future RAG Expansion Plan

### 10.1 RAG Architecture (Phase 3+)

```
┌─────────────────────────────────────────────────────────────┐
│                     RAG System (Future)                      │
│                                                              │
│  Vector Store (local)          Knowledge Base               │
│  ├── session_embeddings        ├── Productivity tips        │
│  ├── task_embeddings           ├── Focus techniques         │
│  └── insight_embeddings        ├── User's own patterns     │
│       │                              │                      │
│       └──────────┬───────────────────┘                      │
│                  │                                          │
│                  ▼                                          │
│         ┌────────────────┐                                  │
│         │  Semantic Search │  "find similar patterns"      │
│         └────────┬───────┘                                  │
│                  │                                          │
│                  ▼                                          │
│         ┌────────────────┐                                  │
│         │  RAG Prompt     │  memory + relevant docs         │
│         │  Builder        │  + current context              │
│         └────────┬───────┘                                  │
│                  │                                          │
│                  ▼                                          │
│              LLM Call                                       │
│                                                              │
│  Embedding model: on-device (MediaPipe) or API (OpenAI)     │
│  Vector DB: local SQLite + sqlite-vec extension             │
└─────────────────────────────────────────────────────────────┘
```

### 10.2 RAG Milestones

- **Phase 3a:** Session embedding → similar pattern retrieval
- **Phase 3b:** Task embedding → task similarity suggestions
- **Phase 3c:** Insight embedding → long-term trend analysis
- **Phase 4:** External knowledge base → productivity science integration

## Summary of Phase 2 Deliverables

| # | Feature | Files | Complexity |
|---|---------|-------|------------|
| 1 | Multi-LLM Provider Layer | 6 new, 2 extended | High |
| 2 | AI Memory System | 3 new, 2 extended | Medium |
| 3 | Advanced Behavior Analysis | 3 enhanced | Medium |
| 4 | AI Hub UX Upgrade | 5 new, 4 enhanced | High |
| 5 | Upgraded Task Planning | 2 enhanced | Medium |
| 6 | Daily Briefing | 2 new | Medium |
| 7 | Insight Feed | 2 new | Low |
| 8 | Performance optimization | all providers | Ongoing |
| 9 | Architecture compliance | — | Constraint |

**Total new files: ~22**
**Total modified files: ~15**
