import 'package:supabase_flutter/supabase_flutter.dart';

/// An update lost the version check while it was in flight.
class CloudConflict implements Exception {
  final Map<String, dynamic> current;
  const CloudConflict(this.current);
}

class AccountChanged implements Exception {
  const AccountChanged();
}

/// Supabase access scoped to the account that initiated each request.
class CloudDataService {
  final SupabaseClient _client;

  CloudDataService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  void _requireOwner(Object? uid) {
    if (uid is! String || uid.isEmpty || _client.auth.currentUser?.id != uid) {
      throw const AccountChanged();
    }
  }

  // ══════════════════════════════════════════════
  // Tasks
  // ══════════════════════════════════════════════

  Future<void> _write(String table, Map<String, dynamic> row) async {
    _requireOwner(row['user_id']);
    final uid = row['user_id'] as String;
    final key = table == 'task_group_state' ? 'user_id' : 'id';
    final result = await _client.from(table).upsert(row).select(key);
    if (result.isNotEmpty) return;
    // A BEFORE UPDATE trigger can skip an outdated UPSERT without an HTTP
    // error. Re-read the winner instead of acknowledging a rejected write.
    _requireOwner(uid);
    var query = _client.from(table).select().eq('user_id', uid);
    if (key == 'id') query = query.eq('id', row['id'] as String);
    final current = await query.single();
    throw CloudConflict(current);
  }

  Future<void> upsertTask(Map<String, dynamic> task) => _write('tasks', task);

  // Never fall back to a normal upsert for automatic occurrences. A server
  // without the guard must leave them pending until migration.
  Future<Map<String, dynamic>> createTaskSuccessor(
    String uid,
    String parent,
    String id,
    String due,
  ) async {
    _requireOwner(uid);
    final result = await _client.rpc(
      'create_task_successor',
      params: {'p_owner': uid, 'p_parent': parent, 'p_id': id, 'p_due': due},
    );
    _requireOwner(uid);
    return result as Map<String, dynamic>;
  }

  /// Keyset pagination keeps later rows visible beyond the PostgREST row cap.
  Future<List<Map<String, dynamic>>> _rows(String table, String userId) async {
    const size = 500;
    final rows = <Map<String, dynamic>>[];
    String? cursor;
    while (true) {
      _requireOwner(userId);
      var query = _client.from(table).select().eq('user_id', userId);
      if (cursor != null) query = query.gt('id', cursor);
      final page = await query.order('id', ascending: true).limit(size);
      if (page.isEmpty) break;
      rows.addAll(page);
      cursor = page.last['id'] as String;
      if (page.length < size) break;
    }
    return rows;
  }

  Future<List<Map<String, dynamic>>> fetchTasks(String userId) =>
      _rows('tasks', userId);

  // ══════════════════════════════════════════════
  // Focus sessions
  // ══════════════════════════════════════════════

  Future<void> upsertSession(Map<String, dynamic> session) async {
    await _write('focus_sessions', session);
  }

  Future<List<Map<String, dynamic>>> fetchSessions(String userId) =>
      _rows('focus_sessions', userId);

  // ══════════════════════════════════════════════
  // Task group state (full JSON blob per user)
  // ══════════════════════════════════════════════

  Future<void> upsertGroupState({
    required String userId,
    required Map<String, dynamic> data,
    required DateTime updatedAt,
  }) async {
    await _write('task_group_state', {
      'user_id': userId,
      'data': data,
      'updated_at': updatedAt.toUtc().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>?> fetchGroupState(String userId) async {
    _requireOwner(userId);
    final row = await _client
        .from('task_group_state')
        .select('data,updated_at')
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return {
      ...Map<String, dynamic>.from(row['data'] as Map),
      '_updated_at': row['updated_at'],
    };
  }

  // ══════════════════════════════════════════════
  // Lighthouse progress
  // ══════════════════════════════════════════════

  Future<void> upsertProgress(Map<String, dynamic> progress) async {
    _requireOwner(progress['user_id']);
    await _client.from('lighthouse_progress').upsert(progress);
  }

  Future<Map<String, dynamic>?> fetchProgress(String userId) async {
    _requireOwner(userId);
    final data = await _client
        .from('lighthouse_progress')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (data == null) return null;
    return Map<String, dynamic>.from(data);
  }
}
