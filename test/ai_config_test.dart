import 'package:focus_lighthouse/core/services/ai/mock_ai_service.dart';
import 'package:focus_lighthouse/features/ai/presentation/providers/ai_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/widgets/ai_analysis_view.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/ai/ai_config_store.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service_provider.dart';
import 'package:focus_lighthouse/core/services/ai/prompt_builder.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/services/ai/providers/openai_compatible_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/pages/ai_page.dart';
import 'package:focus_lighthouse/features/ai/presentation/pages/ai_settings_page.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

const config = AiProviderConfig(
  providerName: '我的服务',
  baseUrl: 'https://ai.example.org/team/v2/',
  model: 'studio/custom-model:42',
  apiKey: 'test-only-credential',
);

const planning = AiPlanningInput(
  pendingTasks: [],
  recentSessions: [],
  currentHour: 10,
  preferredDurationMinutes: 25,
  userInput: 'private task',
);

http.Response reply(String content) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'choices': [
        {
          'message': {'content': content},
        },
      ],
    }),
  ),
  200,
);

OpenAiCompatibleProvider service(MockClientHandler handler) =>
    OpenAiCompatibleProvider(
      config: config,
      promptBuilder: PromptBuilder(),
      httpClient: MockClient(handler),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  const store = AiConfigStore(FlutterSecureStorage());

  test(
    'accepts root, versioned prefix, and full endpoint without duplication',
    () {
      for (final url in [
        'https://test.example',
        'https://test.example/v1/',
        'https://test.example/v1/chat/completions/',
      ]) {
        expect(
          AiProviderConfig.endpointFor(url).toString(),
          'https://test.example/v1/chat/completions',
        );
      }
      for (final url in [
        'http://test.example',
        'https://me@test.example/v1',
        'https://test.example?token=a',
        'https://test.example/#f',
        'https://',
        'abc',
      ]) {
        expect(AiProviderConfig.endpointFor(url), isNull);
      }
    },
  );

  test(
    'completed sessions do not imply a perfect completion rate or model-provided totals',
    () async {
      final end = DateTime.utc(2026, 12, 27);
      final input = AiAnalysisInput(
        recentSessions: [
          for (final minutes in [15, 25])
            FocusSessionSummary(
              durationMinutes: minutes,
              completed: true,
              startedAt: end.subtract(Duration(minutes: minutes + 1)),
            ),
        ],
        rangeStart: end.subtract(const Duration(days: 1)),
        rangeEnd: end,
      );
      final requests = <http.Request>[];
      final client = service((request) async {
        requests.add(request);
        return reply(
          '{"summary":"ok","completion_rate":1,"total_focus_minutes":999,"average_session_minutes":123}',
        );
      });
      addTearDown(client.close);
      final analysis = await client.analyzeFocus(input);
      expect(analysis.completedCount, 2);
      expect(analysis.totalFocusMinutes, 40);
      expect(analysis.averageSessionMinutes, 20);
      expect(analysis.completionRate, isNull);
      expect(requests.single.body, isNot(contains('100%')));
      expect(requests.single.body, isNot(contains('completion_rate')));
    },
  );

  test(
    'invalid model output and offline analysis preserve the actual session count',
    () async {
      final end = DateTime.utc(2026, 12, 27);
      final input = AiAnalysisInput(
        recentSessions: [
          FocusSessionSummary(
            durationMinutes: 15,
            completed: true,
            startedAt: end.subtract(const Duration(minutes: 20)),
          ),
        ],
        rangeStart: end.subtract(const Duration(days: 1)),
        rangeEnd: end,
      );
      final client = service((_) async => reply('unparseable'));
      addTearDown(client.close);
      for (final result in [
        await client.analyzeFocus(input),
        await MockAiService().analyzeFocus(input),
      ]) {
        expect(result.totalFocusMinutes, 15);
        expect(result.averageSessionMinutes, 15);
        expect(result.completedCount, 1);
        expect(result.completionRate, isNull);
        expect(result.productivityScore, isNull);
        expect(result.summary, isNot(contains('100%')));
      }
    },
  );

  testWidgets(
    'analysis displays completed count without an unsupported percentage',
    (tester) async {
      const loc = AppLocalizations(AppLanguage.chinese);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLocalizationsProvider.overrideWithValue(loc),
            aiAnalysisProvider.overrideWith(
              (ref) async => const AiAnalysisResult(
                productivityScore: null,
                peakHours: [],
                completedCount: 2,
                totalFocusMinutes: 40,
                averageSessionMinutes: 20,
                summary: '已完成两次专注。',
                recommendedDurationMinutes: 25,
                trendDirection: 'stable',
              ),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: AiAnalysisView())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(loc.completedLabel), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('40m'), findsOneWidget);
      expect(find.text('20m'), findsOneWidget);
      expect(find.textContaining('100%'), findsNothing);
    },
  );

  test('secure settings are isolated by account and can be cleared', () async {
    expect(await store.read('one'), isNull);
    await store.save('one', config);
    final uid = StateProvider((ref) => 'one');
    final container = ProviderContainer(
      overrides: [currentUserIdProvider.overrideWith((ref) => ref.watch(uid))],
    );
    addTearDown(container.dispose);
    expect(
      (await container.read(aiProviderConfigProvider.future))?.model,
      config.model,
    );
    container.read(uid.notifier).state = 'two';
    expect(await container.read(aiProviderConfigProvider.future), isNull);
    expect((await store.read('one'))?.apiKey, config.apiKey);
    await store.clear('one');
    expect(await store.read('one'), isNull);
  });

  test(
    'probe, planning, analysis, and insights use the exact model and endpoint',
    () async {
      final requests = <http.Request>[];
      final client = service((request) async {
        requests.add(request);
        final content = [
          'OK',
          '{"schedule":[{"goal":"写作","focus_minutes":25}]}',
          '{"summary":"分析"}',
          '[{"headline":"洞察"}]',
        ][requests.length - 1];
        return reply(content);
      });
      addTearDown(client.close);
      await client.testConnection();
      expect(requests.single.body, isNot(contains('private task')));
      expect(
        (await client.planTasks(planning)).single.blocks.single.label,
        '写作',
      );
      final now = DateTime.now();
      final analysis = await client.analyzeFocus(
        AiAnalysisInput(recentSessions: [], rangeStart: now, rangeEnd: now),
      );
      expect(analysis.summary, '分析');
      final insights = await client.generateInsights(
        AiInsightsInput(
          recentSessions: [],
          totalCompletedSessions: 0,
          currentStreak: 0,
          bestStreak: 0,
          rangeStart: now,
          rangeEnd: now,
        ),
      );
      expect(insights.single.headline, '洞察');
      expect(requests, hasLength(4));
      for (final req in requests) {
        expect(
          req.url.toString(),
          'https://ai.example.org/team/v2/chat/completions',
        );
        expect(req.headers['Authorization'], 'Bearer ${config.apiKey}');
        expect(req.followRedirects, isFalse);
        expect(jsonDecode(req.body)['model'], config.model);
        expect(req.body, isNot(contains(config.apiKey)));
      }
    },
  );

  test('planning stream reports the chosen label and content', () async {
    final client = service((_) async => reply('{"schedule":[]}'));
    addTearDown(client.close);
    final response = client.planTasksStream(planning);
    expect(response.provider, config.providerName);
    final chunks = await response.chunks.toList();
    await response.done;
    expect(chunks.first.text, '{"schedule":[]}');
    expect(chunks.last.isFinal, isTrue);
  });

  test(
    'failed or malformed responses never expose the response body',
    () async {
      for (final status in [401, 403, 429, 500, 200]) {
        final client = service(
          (_) async => http.Response(config.apiKey, status),
        );
        addTearDown(client.close);
        await expectLater(
          client.testConnection(),
          throwsA(
            predicate<Object>((e) => !e.toString().contains(config.apiKey)),
          ),
        );
      }
    },
  );

  final probes = <http.Request>[];
  Future<void> openApp(WidgetTester tester) async {
    probes.clear();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiClientFactoryProvider.overrideWithValue(
            () => MockClient((request) async {
              probes.add(request);
              return reply('{"schedule":[{"goal":"test","focus_minutes":5}]}');
            }),
          ),
          currentUserIdProvider.overrideWithValue('one'),
          appLocalizationsProvider.overrideWithValue(
            const AppLocalizations(AppLanguage.chinese),
          ),
        ],
        child: const MaterialApp(home: AiPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
  }

  testWidgets(
    'unconfigured AI opens a blank manual form and saves all four fields',
    (tester) async {
      await openApp(tester);
      await tester.tap(find.text('配置 AI 服务'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(4));
      for (final field in tester.widgetList<TextFormField>(fields)) {
        expect(field.controller!.text, isEmpty);
      }
      final values = [
        config.providerName,
        config.baseUrl,
        config.model,
        config.apiKey,
      ];
      for (var i = 0; i < 4; i++) {
        await tester.enterText(fields.at(i), values[i]);
      }
      await tester.tap(find.text('保存'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect((await store.read('one'))?.toStorage(), config.toStorage());
      expect(find.byType(AiSettingsPage), findsNothing);
      expect(
        find.text('${config.providerName} · ${config.model}'),
        findsOneWidget,
      );
    },
  );

  testWidgets('model change takes effect without re-entering the key', (
    tester,
  ) async {
    await store.save('one', config);
    await openApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AiPage)),
      listen: false,
    );
    await container.read(aiServiceProvider).planTasks(planning);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).at(2), 'own-model-2');
    await tester.tap(find.text('测试连接'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('连接成功，模型已响应'), findsOneWidget);
    expect((await store.read('one'))!.model, config.model);
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await container.read(aiServiceProvider).planTasks(planning);
    expect(probes.map((r) => jsonDecode(r.body)['model']), [
      config.model,
      'own-model-2',
      'own-model-2',
    ]);
    expect(probes.last.headers['Authorization'], 'Bearer ${config.apiKey}');
  });

  testWidgets(
    'changing endpoint requires a new key and clear returns to setup',
    (tester) async {
      await store.save('one', config);
      await openApp(tester);
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      final fields = find.byType(TextFormField);
      expect(
        tester.widget<TextFormField>(fields.last).controller!.text,
        isEmpty,
      );
      await tester.enterText(fields.at(1), 'https://other.example/v1');
      await tester.tap(find.text('保存'));
      await tester.pump();
      expect(find.text('请为此地址填写有效的 API Key'), findsOneWidget);
      expect((await store.read('one'))?.baseUrl, config.baseUrl);
      await tester.tap(find.text('清除本机配置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(await store.read('one'), isNull);
      expect(find.text('配置 AI 服务'), findsOneWidget);
    },
  );
}
