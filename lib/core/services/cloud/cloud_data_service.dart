import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin wrapper around Supabase for CRUD operations on user data.
/// Callers should handle errors at the call site (silent fail — cloud sync
/// is best-effort, local data is always authoritative).
class CloudDataService {
  final SupabaseClient _client;

  CloudDataService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  // ══════════════════════════════════════════════
  // Tasks
  // ══════════════════════════════════════════════

  Future<void> upsertTask(Map<String, dynamic> task) async {
    await _client.from('tasks').upsert(task);
  }

  Future<void> deleteTask(String id) async {
    await _client.from('tasks').delete().eq('id', id);
  }

  /// Lightweight: only update is_completed for a task.
  Future<void> toggleTaskComplete(String id, bool completed) async {
    await _client.from('tasks').update({
      'is_completed': completed,
    }).eq('id', id);
  }

  /// Lightweight: only update a single task field.
  Future<void> updateTaskField(String id, String field, dynamic value) async {
    await _client.from('tasks').update({field: value}).eq('id', id);
  }

  Future<List<Map<String, dynamic>>> fetchTasks() async {
    final data = await _client.from('tasks').select();
    return List<Map<String, dynamic>>.from(data);
  }

  // ══════════════════════════════════════════════
  // Focus sessions
  // ══════════════════════════════════════════════

  Future<void> upsertSession(Map<String, dynamic> session) async {
    await _client.from('focus_sessions').upsert(session);
  }

  Future<List<Map<String, dynamic>>> fetchSessions() async {
    final data = await _client.from('focus_sessions').select();
    return List<Map<String, dynamic>>.from(data);
  }

  // ══════════════════════════════════════════════
  // Task group state (full JSON blob per user)
  // ══════════════════════════════════════════════

  Future<void> upsertGroupState({
    required String userId,
    required Map<String, dynamic> data,
  }) async {
    await _client.from('task_group_state').upsert({
      'user_id': userId,
      'data': data,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>?> fetchGroupState(String userId) async {
    final row = await _client
        .from('task_group_state')
        .select('data')
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return Map<String, dynamic>.from(row['data'] as Map);
  }

  // ══════════════════════════════════════════════
  // Lighthouse progress
  // ══════════════════════════════════════════════

  Future<void> upsertProgress(Map<String, dynamic> progress) async {
    await _client.from('lighthouse_progress').upsert(progress);
  }

  Future<Map<String, dynamic>?> fetchProgress() async {
    final data = await _client
        .from('lighthouse_progress')
        .select()
        .maybeSingle();
    if (data == null) return null;
    return Map<String, dynamic>.from(data);
  }
}
