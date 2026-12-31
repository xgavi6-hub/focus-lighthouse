import 'dart:async';
import 'dart:convert';

import 'package:focus_lighthouse/core/domain/entities/ai_planning_input.dart';
import 'package:focus_lighthouse/core/services/ai/ai_plan_codec.dart';
import 'package:focus_lighthouse/core/services/ai/ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/mock_ai_service.dart';
import 'package:focus_lighthouse/core/services/ai/prompt_builder.dart';
import 'package:focus_lighthouse/core/services/ai/providers/ai_provider_config.dart';
import 'package:focus_lighthouse/core/services/ai/providers/openai_compatible_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const config = AiProviderConfig(
  providerName: 'test',
  baseUrl: 'https://provider.example/v1',
  model: 'fake-model',
  apiKey: 'test-secret',
);
const generated = '''
{"schedule":[
  {"type":"core","goal":"信息论","focus_minutes":30,"break_minutes":10,"task_id":"one","reason":"priority"},
  {"type":"support","goal":"阅读","focus_minutes":20,"break_minutes":0,"task_id":"two"}
],"total_time":500}
''';

AiPlanningInput input({
  int? target,
  PlanMode mode = PlanMode.generate,
  String? currentPlan,
}) => AiPlanningInput(
  pendingTasks: [
    PlanningTask(
      id: 'one',
      title: '信息论',
      priority: 2,
      createdAt: DateTime(2026, 12, 20),
    ),
  ],
  recentSessions: const [],
  currentHour: 10,
  preferredDurationMinutes: 25,
  targetMinutes: target,
  userInput: mode == PlanMode.refine ? '休息十分钟' : null,
  mode: mode,
  currentPlan: currentPlan,
  language: 'zh',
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

OpenAiCompatibleProvider service(http.Client client, {Duration? idle}) =>
    OpenAiCompatibleProvider(
      config: config,
      promptBuilder: PromptBuilder(),
      httpClient: client,
      streamIdleTimeout: idle ?? const Duration(seconds: 90),
    );

String event(Map<String, dynamic> body) => 'data: ${jsonEncode(body)}\n\n';
String delta(String text) => event({
  'choices': [
    {
      'delta': {'content': text},
    },
  ],
});

void main() {
  test('round counts and multiplication do not shrink total focus time', () {
    for (final text in [
      '专注 3 × 25 分钟',
      '总共3轮25分钟',
      '总共3 × 25分钟',
      '总共25分钟 × 3',
      '每段25分钟，安排四段',
      '共4轮25分钟的专注',
      '25 min x 3',
      '3 rounds of 25 minutes',
      '每天30分钟，分三天完成',
    ]) {
      expect(AiPlanCodec.parseTargetMinutes(text), isNull, reason: text);
    }
    expect(AiPlanCodec.parseTargetMinutes('总共75分钟，3轮每轮25分钟'), 75);
  });
  test(
    'no forced default and same output contract in user and system prompts',
    () async {
      final prompt = PromptBuilder().buildPlanningPrompt(input());
      expect(prompt, contains('No fixed total focus budget'));
      expect(prompt, isNot(contains('total_time = 180')));
      expect(prompt, contains('"focus_minutes":25'));
      expect(prompt, contains('"break_minutes":5'));
      expect(prompt, contains('id: one'));
      expect(
        PromptBuilder().buildPlanningPrompt(input(target: 73)),
        contains('total_time = 73'),
      );
      final requests = <Map>[];
      final client = service(
        MockClient((request) async {
          requests.add(jsonDecode(request.body) as Map);
          return reply(
            requests.length == 1
                ? generated
                : '[{"action":"set_break","index":0,"break_minutes":12}]',
          );
        }),
      );
      addTearDown(client.close);
      final first = (await client.planTasks(input(target: 73))).single;
      expect(first.totalMinutes, 73);
      final refined = (await client.planTasks(
        input(mode: PlanMode.refine, currentPlan: AiPlanCodec.encode(first)),
      )).single;
      expect(refined.totalMinutes, 73);
      expect(refined.blocks.first.breakMinutes, 12);
      expect(
        (requests.last['messages'] as List).first['content'],
        contains('JSON array'),
      );
      expect(
        (requests.first['messages'] as List).first['content'],
        contains('focus_minutes'),
      );
    },
  );

  test(
    'unambiguous duration parsing does not confuse rest and per-block time with the total',
    () {
      for (final example in {
        '复习2.5h并整理错题': 150,
        '复习2小时30分钟': 150,
        '六个半小时': 390,
        '半小时': 30,
        '两小时半': 150,
        '2h 30min': 150,
        '2h 30mins': 150,
        '两小时三十分': 150,
        '二十三分钟': 23,
        '总共90分钟，休息10分钟': 90,
      }.entries) {
        expect(
          AiPlanCodec.parseTargetMinutes(example.key),
          example.value,
          reason: example.key,
        );
      }
      expect(AiPlanCodec.parseTargetMinutes('休息10分钟'), isNull);
      expect(AiPlanCodec.parseTargetMinutes('每轮40分钟'), isNull);
      expect(AiPlanCodec.parseTargetMinutes('数学40分钟，英语20分钟'), isNull);
      expect(AiPlanCodec.parseTargetMinutes('总结数学40分钟，英语20分钟'), isNull);
      expect(AiPlanCodec.parseTargetMinutes('这门课目标90分'), isNull);
      expect(
        AiPlanCodec.parseTargetMinutes('缩短到30分钟', explicitTotalOnly: true),
        isNull,
      );
      expect(
        AiPlanCodec.parseTargetMinutes('总时长改为77分钟', explicitTotalOnly: true),
        77,
      );
    },
  );

  test(
    'canonical schedule recalculates totals, preserves order and does not include rests',
    () {
      final result = AiPlanCodec.parse(generated);
      expect(result.totalMinutes, 50);
      expect(result.blocks.map((b) => b.taskId), ['one', 'two']);
      expect(result.blocks.map((b) => b.type), ['core', 'support']);
      expect(result.blocks.map((b) => b.breakMinutes), [10, 0]);
      final result73 = AiPlanCodec.parse(generated, targetMinutes: 73);
      expect(result73.totalMinutes, 73);
      expect(
        result73.blocks.fold<int>(0, (sum, b) => sum + b.durationMinutes),
        73,
      );
      expect(result73.blocks.map((b) => b.type), ['core', 'support']);
      expect(result73.blocks.map((b) => b.taskId), ['one', 'two']);
      final short = AiPlanCodec.parse(generated, targetMinutes: 2);
      expect(short.blocks.map((b) => b.durationMinutes), [1, 1]);
      expect(
        () => AiPlanCodec.parse(generated, targetMinutes: 1),
        throwsFormatException,
      );
      final legacy = AiPlanCodec.parse(
        '{"schedule":[{"goal":"A","duration":21,"break":5},{"type":"break","duration":7},{"goal":"B","duration":9}]}',
      );
      expect(legacy.totalMinutes, 30);
      expect(legacy.blocks.map((b) => b.label), ['A', 'B']);
      expect(legacy.blocks.first.breakMinutes, 7);
      expect(
        () => AiPlanCodec.parse(
          '{"schedule":[{"goal":"invalid","focus_minutes":0}]}',
        ),
        throwsFormatException,
      );
      expect(
        () => AiPlanCodec.parse('{"schedule":[{"goal":"invalid"}]}'),
        throwsFormatException,
      );
      expect(
        () => AiPlanCodec.parse(
          '{"schedule":[{"goal":"invalid","focus_minutes":1.5}]}',
        ),
        throwsFormatException,
      );
    },
  );

  test('refinements preserve earlier modifications, task IDs, and exact total', () {
    final first = AiPlanCodec.parse(generated, targetMinutes: 73);
    final renamed = AiPlanCodec.refine(
      first,
      '[{"action":"adjust_block","index":0,"goal":"已修改"},{"action":"set_break","index":1,"break_minutes":8}]',
    );
    final next = AiPlanCodec.refine(
      AiPlanCodec.parse(AiPlanCodec.encode(renamed)),
      '[{"action":"increase_blocks","target_count":5},{"action":"redistribute","strategy":"even"}]',
    );
    expect(next.totalMinutes, 73);
    expect(next.blocks, hasLength(5));
    expect(next.blocks.first.label, startsWith('已修改'));
    expect(next.blocks.last.breakMinutes, 8);
    expect(next.blocks.map((b) => b.taskId).toSet(), {'one', 'two'});
    expect(next.blocks.every((b) => b.durationMinutes > 0), isTrue);
    final merged = AiPlanCodec.refine(
      next,
      '[{"action":"reduce_blocks","target_count":2}]',
    );
    expect(merged.blocks, hasLength(2));
    expect(merged.totalMinutes, 73);
    expect(
      () => AiPlanCodec.refine(
        first,
        '[{"action":"set_break","index":0,"break_minutes":-1}]',
      ),
      throwsFormatException,
    );
    expect(
      () => AiPlanCodec.refine(
        first,
        '[{"action":"increase_blocks","target_count":99999}]',
      ),
      throwsFormatException,
    );
  });

  test('mock planning uses canonical schema and focus-only budget', () async {
    final mock = MockAiService();
    final result = (await mock.planTasks(input(target: 73))).single;
    expect(result.totalMinutes, 73);
    expect(result.blocks.every((b) => b.type != 'break'), isTrue);
    final stream = mock.planTasksStream(input(target: 7));
    final chunks = await stream.chunks.toList();
    await stream.done;
    expect(AiPlanCodec.parse(chunks.last.accumulatedText).totalMinutes, 7);
  });

  test(
    'SSE emits actual deltas, handles split UTF-8, and emits one final chunk',
    () async {
      final body = utf8.encode(
        ': keep-alive\r\n\r\n'
        '${event({
          'choices': [
            {
              'delta': {'role': 'assistant'},
            },
          ],
        })}'
        '${delta('{"schedule":[{"goal":"信息论",')}${delta('"focus_minutes":7}]}')}'
        '${event({
          'choices': [
            {'delta': {}, 'finish_reason': 'stop'},
          ],
        })}'
        'data: [DONE]\n\n',
      );
      final client = service(
        MockClient.streaming((request, requestBody) async {
          expect(
            jsonDecode(utf8.decode(await requestBody.toBytes()))['stream'],
            isTrue,
          );
          return http.StreamedResponse(
            Stream.fromIterable(body.map((b) => [b])),
            200,
            headers: {'content-type': 'text/event-stream; charset=utf-8'},
          );
        }),
      );
      addTearDown(client.close);
      final response = client.planTasksStream(input());
      final chunks = await response.chunks.toList();
      await response.done;
      expect(chunks.where((c) => !c.isFinal), hasLength(2));
      expect(chunks.where((c) => c.isFinal), hasLength(1));
      expect(chunks.last.accumulatedText, contains('信息论'));
      expect(AiPlanCodec.parse(chunks.last.accumulatedText).totalMinutes, 7);
    },
  );

  test('SSE rejects truncated streams, hides provider error details', () async {
    final client = service(
      MockClient.streaming((request, body) async {
        return http.StreamedResponse(
          Stream.value(utf8.encode(delta('{"schedule":['))),
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      }),
    );
    addTearDown(client.close);
    final result = client.planTasksStream(input());
    final done = expectLater(result.done, throwsFormatException);
    await expectLater(
      result.chunks,
      emitsInOrder([
        isA<Object>(),
        emitsError(isA<FormatException>()),
        emitsDone,
      ]),
    );
    await done;
  });

  test(
    'cancel aborts the underlying request and emits no later chunks',
    () async {
      final body = StreamController<List<int>>();
      final serverStarted = Completer<void>();
      final aborted = Completer<void>();
      final client = service(
        MockClient.streaming((request, _) async {
          final abortable = request as http.AbortableRequest;
          unawaited(
            abortable.abortTrigger!.then((_) {
              aborted.complete();
              unawaited(body.close());
            }),
          );
          serverStarted.complete();
          return http.StreamedResponse(
            body.stream,
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        }),
      );
      addTearDown(client.close);
      final response = client.planTasksStream(input());
      final chunks = <String>[];
      final first = Completer<void>();
      final subscription = response.chunks.listen((chunk) {
        chunks.add(chunk.text);
        if (!first.isCompleted) first.complete();
      });
      addTearDown(subscription.cancel);
      await serverStarted.future;
      body.add(utf8.encode(delta('start')));
      await first.future;
      response.cancel();
      await aborted.future;
      await response.done;
      expect(chunks, ['start']);
      expect(response.isCancelled, isTrue);
    },
  );

  test(
    'an idle SSE connection times out without a duplicate HTTP call',
    () async {
      var requests = 0;
      final body = StreamController<List<int>>();
      final client = service(
        MockClient.streaming((request, _) async {
          requests++;
          final abortable = request as http.AbortableRequest;
          unawaited(abortable.abortTrigger!.then((_) => body.close()));
          return http.StreamedResponse(
            body.stream,
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        }),
        idle: const Duration(milliseconds: 15),
      );
      addTearDown(client.close);
      final response = client.planTasksStream(input());
      final done = expectLater(response.done, throwsA(isA<TimeoutException>()));
      await expectLater(
        response.chunks,
        emitsInOrder([emitsError(isA<TimeoutException>()), emitsDone]),
      );
      await done;
      expect(requests, 1);
    },
  );

  test(
    'JSON responses flagged as truncated are not accepted as completed plans',
    () async {
      final client = service(
        MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': generated},
                    'finish_reason': 'length',
                  },
                ],
              }),
            ),
            200,
          ),
        ),
      );
      addTearDown(client.close);
      await expectLater(client.planTasks(input()), throwsFormatException);
      final result = client.planTasksStream(input());
      final done = expectLater(result.done, throwsFormatException);
      await expectLater(
        result.chunks,
        emitsInOrder([emitsError(isA<FormatException>()), emitsDone]),
      );
      await done;
    },
  );

  testWidgets('heartbeats cannot keep an empty request alive indefinitely', (
    tester,
  ) async {
    final body = StreamController<List<int>>();
    var aborted = false;
    final client = OpenAiCompatibleProvider(
      config: config,
      promptBuilder: PromptBuilder(),
      requestTimeout: const Duration(seconds: 3),
      streamIdleTimeout: const Duration(seconds: 2),
      httpClient: MockClient.streaming((request, _) async {
        final abortable = request as http.AbortableRequest;
        unawaited(
          abortable.abortTrigger!.then((_) {
            aborted = true;
            return body.close();
          }),
        );
        return http.StreamedResponse(
          body.stream,
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      }),
    );
    addTearDown(client.close);
    final result = client.planTasksStream(input());
    // Attach both subscribers before pumping virtual time.
    final done = expectLater(result.done, throwsA(isA<TimeoutException>()));
    final stream = expectLater(
      result.chunks,
      emitsInOrder([emitsError(isA<TimeoutException>()), emitsDone]),
    );
    await tester.pump();
    for (int i = 0; i < 3; i++) {
      body.add(utf8.encode(': keep-alive\n\n'));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(aborted, isTrue);
    await done;
    await stream;
  });

  test('malformed inner JSON error omits raw request secrets', () async {
    final client = service(MockClient((_) async => reply(config.apiKey)));
    addTearDown(client.close);
    await expectLater(
      client.planTasks(input()),
      throwsA(
        predicate<Object>(
          (e) => e is FormatException && !e.toString().contains(config.apiKey),
        ),
      ),
    );
  });

  test(
    'analyzing completed history does not fabricate interruption or productivity values',
    () async {
      final end = DateTime(2026, 12, 29, 12);
      final history = AiAnalysisInput(
        recentSessions: [
          FocusSessionSummary(
            durationMinutes: 25,
            completed: true,
            startedAt: end,
          ),
        ],
        rangeStart: end.subtract(const Duration(days: 1)),
        rangeEnd: end,
      );
      final client = service(
        MockClient(
          (_) async => reply(
            '{"summary":"ok","productivity_score":99,"peak_hours":[17],"behavior_signals":{"interruption_count":42,"burnout_risk":0.9,"procrastination_score":0.7,"task_overload_severity":"high","focus_endurance_minutes":999}}',
          ),
        ),
      );
      addTearDown(client.close);
      final result = await client.analyzeFocus(history);
      expect(result.productivityScore, isNull);
      expect(result.peakHours, [12]);
      expect(result.completionRate, isNull);
      expect(result.behaviorSignals!.interruptionCount, isNull);
      expect(result.behaviorSignals!.burnoutRisk, isNull);
      expect(result.behaviorSignals!.procrastinationScore, isNull);
      expect(result.behaviorSignals!.taskOverloadSeverity, isNull);
      expect(result.behaviorSignals!.focusEnduranceMinutes, 25);
    },
  );
}
