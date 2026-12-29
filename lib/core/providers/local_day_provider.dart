import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/focus_calendar.dart';
import '../services/services_provider.dart';

/// Rebuild daily summaries at local midnight, or on return from sleep when
/// timers were suspended or the device changed time zones.
final localDayProvider = Provider<DateTime>((ref) {
  final now = clock.now();
  final today = localDay(now);
  final timer = Timer(localDay(now, 1).difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  ref.listen(appLifecycleStateProvider, (_, next) {
    if (next.valueOrNull == AppLifecycleState.resumed &&
        (localDay(clock.now()) != today ||
            clock.now().timeZoneOffset != now.timeZoneOffset)) {
      ref.invalidateSelf();
    }
  });
  return today;
});
