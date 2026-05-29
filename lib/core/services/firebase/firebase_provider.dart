import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service.dart';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service_impl.dart';

/// Provider that holds the initialized Supabase client.
/// The client is initialized in main.dart via Supabase.initialize().
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final fortressSyncServiceProvider = Provider<FortressSyncService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final service = FortressSyncServiceImpl(client: client);
  service.initialize();
  ref.onDispose(() => service.dispose());
  return service;
});
