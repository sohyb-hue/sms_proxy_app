import 'category_model.dart';

/// Shared contract for local offline storage.
/// Swap between [DriftCategoryLocalSource] (SQLite) and
/// [HiveCategoryLocalSource] (Hive NoSQL) without changing Repository or UI.
abstract class CategoryLocalSource {
  String get engineName;

  Future<List<CategoryModel>> getVisible();
  Future<List<CategoryModel>> getPending();
  Future<int> insertPendingCreate(String name, DateTime createAt);
  Future<void> updateLocal(
    int localId, {
    int? serverId,
    String? name,
    DateTime? createAt,
    String? syncStatus,
  });
  Future<void> deleteLocal(int localId);
  Future<void> mergeServerCategories(List<CategoryModel> serverItems);
  Future<void> clearAll();
}
