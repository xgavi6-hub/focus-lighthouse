import 'dart:async';

import 'package:flutter/foundation.dart';

/// Use a fixed operation name. Never include exception text, payloads, keys,
/// account IDs or stack traces in diagnostics.
void reportFailure(String operation, Object error) {
  if (kDebugMode) {
    debugPrint('[Focus Lighthouse] $operation (${error.runtimeType})');
  }
}

/// Only for nonessential work such as notifications and best-effort cleanup.
/// Keep authentication, persistent writes and PIN decisions on their error paths.
Future<void> bestEffort(
  String operation,
  FutureOr<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    reportFailure(operation, error);
  }
}
