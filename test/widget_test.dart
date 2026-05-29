import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focus_lighthouse/app/app.dart';

void main() {
  testWidgets('App renders task page', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusLighthouseApp(),
      ),
    );

    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('No tasks yet'), findsOneWidget);
  });
}
