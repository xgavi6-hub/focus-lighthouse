import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:focus_lighthouse/core/storage/ai_cache_collection.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/lighthouse_collection.dart';

class IsarService {
  Isar? _isar;

  Isar get isar {
    final instance = _isar;
    if (instance == null) {
      throw StateError('Isar not initialized. Call initialize() first.');
    }
    return instance;
  }

  bool get isInitialized => _isar != null;

  Future<void> initialize() async {
    if (_isar != null) return;

    final dir = await getApplicationDocumentsDirectory();
    final dbDir = Directory('${dir.path}/focus_lighthouse_db');

    // Ensure the database directory exists before Isar tries to open it.
    if (!await dbDir.exists()) {
      await dbDir.create(recursive: true);
    }

    _isar = await Isar.open(
      [
        TaskCollectionSchema,
        FocusSessionCollectionSchema,
        LighthouseCollectionSchema,
        AiCacheCollectionSchema,
      ],
      directory: dbDir.path,
      maxSizeMiB: 256,
    );
  }

  /// Schema migration entry point.
  ///
  /// Isar auto-migrates collection schemas when opening.
  /// For custom migrations (e.g., data transformations between versions),
  /// call this after [initialize]:
  ///
  /// ```dart
  /// await isarService.initialize();
  /// await isarService.runMigrations(from: 1, to: 2);
  /// ```
  ///
  /// The version is tracked manually in a metadata collection or
  /// shared preferences. Add a `MetadataCollection` to the schemas list
  /// if you need persistent version tracking.
  Future<void> runMigrations({required int from, required int to}) async {
    for (int version = from; version < to; version++) {
      await _migrate(isar, version, version + 1);
    }
  }

  Future<void> _migrate(Isar isar, int oldVersion, int newVersion) async {
    switch (newVersion) {
      case 2:
        // Example: V1 → V2 migration
        // await isar.writeTxn(() async {
        //   final tasks = await isar.taskCollections.where().findAll();
        //   for (final task in tasks) {
        //     // Transform data
        //   }
        // });
        break;
    }
  }

  Future<void> clearAll() async {
    await isar.writeTxn(() async {
      await isar.taskCollections.clear();
      await isar.focusSessionCollections.clear();
      await isar.lighthouseCollections.clear();
    });
  }

  Future<void> close() async {
    await _isar?.close();
    _isar = null;
  }
}
