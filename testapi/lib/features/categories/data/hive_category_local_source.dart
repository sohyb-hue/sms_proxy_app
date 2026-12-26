import 'package:hive_flutter/hive_flutter.dart';
import '../../../core/database/app_database.dart';
import 'category_local_source.dart';
import 'category_model.dart';

/// Option 2: NoSQL Key-Value storage using Hive.
/// Stores each category as a simple Map with Hive's auto-increment int keys.
class HiveCategoryLocalSource implements CategoryLocalSource {
  final Box<dynamic> _box;

  HiveCategoryLocalSource(this._box);

  @override
  String get engineName => 'Hive (NoSQL)';

  CategoryModel _fromEntry(int key, Map<dynamic, dynamic> raw) {
    return CategoryModel(
      localId: key,
      id: (raw['serverId'] as num?)?.toInt() ?? 0,
      name: raw['name']?.toString() ?? '',
      createAt:
          DateTime.tryParse(raw['createAt']?.toString() ?? '') ??
          DateTime.now(),
      syncStatus: raw['syncStatus']?.toString() ?? SyncStatus.synced,
    );
  }

  Map<String, dynamic> _toMap({
    int? serverId,
    required String name,
    required DateTime createAt,
    required String syncStatus,
  }) => {
    'serverId': serverId,
    'name': name,
    'createAt': createAt.toUtc().toIso8601String(),
    'syncStatus': syncStatus,
  };

  @override
  Future<List<CategoryModel>> getVisible() async {
    final items = _box
        .toMap()
        .entries
        .map((e) => _fromEntry(e.key as int, e.value as Map))
        .where((c) => c.syncStatus != SyncStatus.pendingDelete)
        .toList();
    items.sort((a, b) => (b.localId ?? 0).compareTo(a.localId ?? 0));
    return items;
  }

  @override
  Future<List<CategoryModel>> getPending() async {
    final items = _box
        .toMap()
        .entries
        .map((e) => _fromEntry(e.key as int, e.value as Map))
        .where((c) => c.syncStatus != SyncStatus.synced)
        .toList();
    items.sort((a, b) => (a.localId ?? 0).compareTo(b.localId ?? 0));
    return items;
  }

  @override
  Future<int> insertPendingCreate(String name, DateTime createAt) {
    return _box.add(
      _toMap(
        serverId: null,
        name: name,
        createAt: createAt,
        syncStatus: SyncStatus.pendingCreate,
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
  }) async {
    final existing = _box.get(localId) as Map?;
    if (existing == null) return;

    await _box.put(localId, {
      'serverId': serverId ?? existing['serverId'],
      'name': name ?? existing['name'],
      'createAt':
          createAt != null
              ? createAt.toUtc().toIso8601String()
              : existing['createAt'],
      'syncStatus': syncStatus ?? existing['syncStatus'],
    });
  }

  @override
  Future<void> deleteLocal(int localId) => _box.delete(localId);

  @override
  Future<void> mergeServerCategories(List<CategoryModel> serverItems) async {
    final existingMap = _box.toMap();
    final byServerId = <int, MapEntry<int, Map>>{};

    for (final entry in existingMap.entries) {
      final raw = entry.value as Map;
      final sid = (raw['serverId'] as num?)?.toInt();
      if (sid != null) {
        byServerId[sid] = MapEntry(entry.key as int, raw);
      }
    }

    final serverIds = <int>{};
    for (final item in serverItems) {
      serverIds.add(item.id);
      final existing = byServerId[item.id];
      final map = _toMap(
        serverId: item.id,
        name: item.name,
        createAt: item.createAt,
        syncStatus: SyncStatus.synced,
      );

      if (existing == null) {
        await _box.add(map);
      } else if (existing.value['syncStatus'] == SyncStatus.synced) {
        await _box.put(existing.key, map);
      }
    }

    for (final entry in existingMap.entries) {
      final raw = entry.value as Map;
      final sid = (raw['serverId'] as num?)?.toInt();
      if (raw['syncStatus'] == SyncStatus.synced &&
          sid != null &&
          !serverIds.contains(sid)) {
        await _box.delete(entry.key);
      }
    }
  }

  @override
  Future<void> clearAll() => _box.clear();
}
