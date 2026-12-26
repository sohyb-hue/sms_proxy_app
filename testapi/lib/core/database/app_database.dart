import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

class SyncStatus {
  static const String synced = 'synced';
  static const String pendingCreate = 'pendingCreate';
  static const String pendingUpdate = 'pendingUpdate';
  static const String pendingDelete = 'pendingDelete';
}

class Categories extends Table {
  IntColumn get localId => integer().autoIncrement()();
  IntColumn get serverId => integer().nullable()();
  TextColumn get name => text()();
  DateTimeColumn get createAt => dateTime()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant(SyncStatus.synced))();
}

@DriftDatabase(tables: [Categories])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'ums_categories_db');
  }

  /// All categories visible in UI (excludes items waiting to be deleted).
  Future<List<Category>> getVisibleCategories() {
    return (select(categories)
          ..where((t) => t.syncStatus.isNotValue(SyncStatus.pendingDelete))
          ..orderBy([(t) => OrderingTerm.desc(t.localId)]))
        .get();
  }

  /// All categories that have local changes not yet pushed to the server.
  Future<List<Category>> getPendingCategories() {
    return (select(categories)
          ..where((t) => t.syncStatus.isNotValue(SyncStatus.synced))
          ..orderBy([(t) => OrderingTerm.asc(t.localId)]))
        .get();
  }

  Future<int> insertCategory(CategoriesCompanion entry) {
    return into(categories).insert(entry);
  }

  Future<int> updateCategoryByLocalId(int localId, CategoriesCompanion entry) {
    return (update(categories)..where((t) => t.localId.equals(localId)))
        .write(entry);
  }

  Future<int> deleteByLocalId(int localId) {
    return (delete(categories)..where((t) => t.localId.equals(localId))).go();
  }

  /// Merges fresh server categories into SQLite while preserving pending local edits.
  Future<void> mergeServerCategories(List<CategoriesCompanion> serverItems) {
    return transaction(() async {
      final existingRows = await select(categories).get();
      final byServerId = <int, Category>{
        for (final row in existingRows)
          if (row.serverId != null) row.serverId!: row,
      };

      final serverIds = <int>{};

      for (final item in serverItems) {
        final sid = item.serverId.value;
        if (sid == null) continue;
        serverIds.add(sid);

        final existing = byServerId[sid];
        if (existing == null) {
          await into(categories).insert(item);
        } else if (existing.syncStatus == SyncStatus.synced) {
          await (update(categories)
                ..where((t) => t.localId.equals(existing.localId)))
              .write(item);
        }
        // If existing has pendingUpdate/pendingDelete, keep local version until pushed.
      }

      // Remove locally synced rows that were deleted on the server.
      for (final row in existingRows) {
        if (row.syncStatus == SyncStatus.synced &&
            row.serverId != null &&
            !serverIds.contains(row.serverId)) {
          await (delete(categories)
                ..where((t) => t.localId.equals(row.localId)))
              .go();
        }
      }
    });
  }

  Future<void> clearAllCategories() => delete(categories).go();
}
