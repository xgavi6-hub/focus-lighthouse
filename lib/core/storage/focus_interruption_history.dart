import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// Local-only, per-account and opt-in. It contains no task names or free text.
/// Keep the newest 500 records rather than accumulating unlimited private data.
class FocusInterruptionHistory {
  const FocusInterruptionHistory({
    this.enabled = false,
    this.shareTotalsWithAi = false,
    this.records = const [],
  });

  final bool enabled;
  final bool shareTotalsWithAi;
  final List<FocusInterruption> records;
  static const maxRecords = 500;
  static const storageKey = 'focus_interruption_history_v1';

  static FocusInterruptionHistory decode(String? json) {
    if (json == null) return const FocusInterruptionHistory();
    try {
      final map = jsonDecode(json);
      if (map is! Map) return const FocusInterruptionHistory();
      final rows = map['records'];
      final byId = <String, FocusInterruption>{};
      if (rows is List) {
        for (final row in rows) {
          final record = FocusInterruption.tryFromJson(row);
          if (record != null) byId.putIfAbsent(record.sessionId, () => record);
        }
      }
      final sorted = byId.values.toList()
        ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
      return FocusInterruptionHistory(
        enabled: map['enabled'] == true,
        shareTotalsWithAi: map['shareTotalsWithAi'] == true,
        records: List.unmodifiable(sorted.take(maxRecords)),
      );
    } catch (_) {
      return const FocusInterruptionHistory();
    }
  }

  String encode() => jsonEncode({
    'enabled': enabled,
    'shareTotalsWithAi': shareTotalsWithAi,
    'records': records.map((r) => r.toJson()).toList(),
  });

  /// Null means no sharing consent or no recorded evidence in this interval.
  /// A missing historical record must not be represented as "0 interruptions".
  FocusInterruptionSummary? aiSummary({
    required DateTime from,
    required DateTime until,
  }) {
    if (!shareTotalsWithAi || !enabled) return null;
    final rows = records
        .where((r) => !r.endedAt.isBefore(from) && r.endedAt.isBefore(until))
        .toList();
    if (rows.isEmpty) return null;
    return FocusInterruptionSummary(
      recordedCount: rows.length,
      activeSeconds: rows.fold(0, (sum, r) => sum + r.activeSeconds),
    );
  }
}

/// Serialize writes per account even across A → sign out → A. An already
/// captured record is kept with its original owner; the next sign-in reads
/// the newest in-process snapshot instead of racing a pending platform write.
class _InterruptionPersistence {
  _InterruptionPersistence(this.prefs)
    : latest = FocusInterruptionHistory.decode(
        prefs.read(FocusInterruptionHistory.storageKey),
      );

  final AccountPreferences prefs;
  FocusInterruptionHistory latest;
  Future<void> _pending = Future.value();

  int _consentVersion = 0;
  void Function(FocusInterruptionHistory)? onConsent;

  // Grant only after durable confirmation. Revocation invalidates even a
  // grant already waiting on a platform write, including across re-login.
  Future<bool> grant() {
    final version = ++_consentVersion;
    final result = _pending.then((_) async {
      if (version != _consentVersion || !latest.enabled) return false;
      final proposed = FocusInterruptionHistory(
        enabled: true,
        shareTotalsWithAi: true,
        records: latest.records,
      );
      final saved = await _write(proposed);
      if (!saved || version != _consentVersion) return false;
      latest = FocusInterruptionHistory(
        enabled: true,
        shareTotalsWithAi: true,
        records: latest.records,
      );
      onConsent?.call(latest);
      return true;
    });
    _pending = result.then((_) {});
    return result;
  }

  Future<bool> save(FocusInterruptionHistory next, {bool revoke = false}) {
    if (revoke) _consentVersion++;
    latest = next;
    final result = _pending.then(
      (_) => _write(
        FocusInterruptionHistory(
          enabled: next.enabled,
          shareTotalsWithAi: next.enabled && latest.shareTotalsWithAi,
          records: next.records,
        ),
      ),
    );
    _pending = result.then((_) {});
    return result;
  }

  Future<bool> _write(FocusInterruptionHistory next) async {
    try {
      final saved = await prefs.writeChecked(
        FocusInterruptionHistory.storageKey,
        next.encode(),
      );
      if (!saved) {
        reportFailure(
          'Save focus interruption history',
          StateError('write failed'),
        );
      }
      return saved;
    } catch (e) {
      reportFailure('Save focus interruption history', e);
      return false;
    }
  }
}

class FocusInterruptionNotifier
    extends StateNotifier<FocusInterruptionHistory> {
  FocusInterruptionNotifier(AccountPreferences prefs, AccountSession account)
    : this._(_InterruptionPersistence(prefs), account);

  FocusInterruptionNotifier._(this._persistence, this._account)
    : super(_persistence.latest) {
    _persistence.onConsent = _publishConsent;
  }

  void _publishConsent(FocusInterruptionHistory confirmed) {
    if (_canWrite) state = confirmed;
  }

  @override
  void dispose() {
    if (_persistence.onConsent == _publishConsent) {
      _persistence.onConsent = null;
    }
    super.dispose();
  }

  final _InterruptionPersistence _persistence;
  final AccountSession _account;
  bool get _canWrite => mounted && _account.active;

  Future<bool> _save(FocusInterruptionHistory next, {bool revoke = false}) {
    if (!_canWrite) return Future.value(false);
    final result = _persistence.save(next, revoke: revoke);
    state = next;
    return result;
  }

  Future<bool> setEnabled(bool value) {
    if (!_canWrite) return Future.value(false);
    return _save(
      FocusInterruptionHistory(
        enabled: value,
        shareTotalsWithAi: value && state.shareTotalsWithAi,
        records: state.records,
      ),
      revoke: !value,
    );
  }

  Future<bool> setShareTotalsWithAi(bool value) {
    if (!_canWrite || !state.enabled) return Future.value(false);
    if (value) return _persistence.grant();
    return _save(
      FocusInterruptionHistory(enabled: true, records: state.records),
      revoke: true,
    );
  }

  Future<bool> record(FocusInterruption entry) {
    if (!_canWrite ||
        !state.enabled ||
        !entry.isValid ||
        state.records.any((r) => r.sessionId == entry.sessionId)) {
      return Future.value(false);
    }
    final sorted = [entry, ...state.records]
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    return _save(
      FocusInterruptionHistory(
        enabled: state.enabled,
        shareTotalsWithAi: state.shareTotalsWithAi,
        records: List.unmodifiable(
          sorted.take(FocusInterruptionHistory.maxRecords),
        ),
      ),
    );
  }

  Future<bool> setReason(String id, FocusInterruptionReason reason) {
    if (!_canWrite || !state.records.any((r) => r.sessionId == id)) {
      return Future.value(false);
    }
    return _save(
      FocusInterruptionHistory(
        enabled: state.enabled,
        shareTotalsWithAi: state.shareTotalsWithAi,
        records: List.unmodifiable(
          state.records.map(
            (r) => r.sessionId == id ? r.withReason(reason) : r,
          ),
        ),
      ),
    );
  }

  Future<bool> delete(String id) {
    if (!_canWrite) return Future.value(false);
    return _save(
      FocusInterruptionHistory(
        enabled: state.enabled,
        shareTotalsWithAi: state.shareTotalsWithAi,
        records: List.unmodifiable(
          state.records.where((r) => r.sessionId != id),
        ),
      ),
    );
  }

  Future<bool> clear() {
    if (!_canWrite) return Future.value(false);
    return _save(
      FocusInterruptionHistory(
        enabled: state.enabled,
        shareTotalsWithAi: state.shareTotalsWithAi,
      ),
    );
  }
}

final _interruptionPersistenceProvider =
    Provider.family<_InterruptionPersistence, String>((ref, userId) {
      return _InterruptionPersistence(
        AccountPreferences(ref.watch(sharedPreferencesProvider), userId),
      );
    });

final focusInterruptionHistoryProvider =
    StateNotifierProvider<FocusInterruptionNotifier, FocusInterruptionHistory>((
      ref,
    ) {
      final account = ref.watch(accountSessionProvider);
      final persistence = ref.watch(
        _interruptionPersistenceProvider(account.userId),
      );
      return FocusInterruptionNotifier._(persistence, account);
    });
