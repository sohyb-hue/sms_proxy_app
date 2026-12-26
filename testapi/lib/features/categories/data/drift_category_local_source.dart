import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';
import 'category_local_source.dart';
import 'category_model.dart';

/// Option 1: Relational SQLite storage using Drift.
class DriftCategoryLocalSource implements CategoryLocalSource {
  final AppDatabase _db;

  DriftCategoryLocalSource(this._db);

  @override
  String get engineName => 'SQLite (Drift)';

  @override
  Future<List<CategoryModel>> getVisible() async {
    final rows = await _db.getVisibleCategories();
    return rows.map(CategoryModel.fromDb).toList();
  }

  @override
  Future<List<CategoryModel>> getPending() async {
    final rows = await _db.getPendingCategories();
    return rows.map(CategoryModel.fromDb).toList();
  }

  @override
  Future<int> insertPendingCreate(String name, DateTime createAt) {
    return _db.insertCategory(
      CategoriesCompanion.insert(
        name: name,
        createAt: createAt,
        syncStatus: const Value(SyncStatus.pendingCreate),
      ),
    );
  }

  @override
  Future<void> updateLocal(
    int localId, {
    int? serverId,
    String? name,
    DateTime? createAt,
    String? syncStatus,
  }) {
    return _db.updateCategoryByLocalId(
      localId,
      CategoriesCompanion(
        serverId: serverId != null ? Value(serverId) : const Value.absent(),
        name: name != null ? Value(name) : const Value.absent(),
        createAt: createAt != null ? Value(createAt) : const Value.absent(),
        syncStatus:
            syncStatus != null ? Value(syncStatus) : const Value.absent(),
      ),
    );
  }

  @override
  Future<void> deleteLocal(int localId) {
    return _db.deleteByLocalId(localId);
  }

  @override
  Future<void> mergeServerCategories(List<CategoryModel> serverItems) {
    return _db.mergeServerCategories(
      serverItems
          .map(
            (c) => CategoriesCompanion.insert(
              serverId: Value(c.id),
              name: c.name,
              createAt: c.createAt,
              syncStatus: const Value(SyncStatus.synced),
            ),
          )
          .toList(),
    );
  }

  @override
  Future<void> clearAll() => _db.clearAllCategories();
}
