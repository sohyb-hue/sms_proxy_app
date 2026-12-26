import 'package:dio/dio.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/network/api_service.dart';
import 'category_local_source.dart';
import 'category_model.dart';

class SyncResult {
  final int pushedCount;
  final bool syncedWithServer;

  const SyncResult({
    required this.pushedCount,
    required this.syncedWithServer,
  });
}

class CategoryRepository {
  final ApiService _api;
  final CategoryLocalSource _local;

  CategoryRepository(this._api, this._local);

  String get localEngineName => _local.engineName;

  // 1) Read local categories (excludes pendingDelete)
  Future<List<CategoryModel>> getLocalAll() => _local.getVisible();

  Future<int> getPendingCount() async {
    final pending = await _local.getPending();
    return pending.length;
  }

  // 2) Create locally first, then try pushing to server
  Future<bool> create(String name) async {
    final trimmed = name.trim();
    final now = DateTime.now().toUtc();
    final localId = await _local.insertPendingCreate(trimmed, now);

    final payload = CategoryModel(id: 0, name: trimmed, createAt: now);

    try {
      final created = await _api.post<CategoryModel>(
        ApiConstants.categories,
        data: payload.toJson(),
        parser: (data) => data is Map<String, dynamic>
            ? CategoryModel.fromJson(data)
            : payload,
      );

      await _local.updateLocal(
        localId,
        serverId: created.id,
        createAt: created.createAt,
        syncStatus: SyncStatus.synced,
      );
      return true;
    } catch (e) {
      if (_isOfflineError(e)) return false;
      await _local.deleteLocal(localId);
      rethrow;
    }
  }

  // 3) Update locally first, then try pushing to server
  Future<bool> update(CategoryModel category) async {
    final localId = category.localId;
    if (localId == null) return false;

    final trimmed = category.name.trim();

    if (category.id == 0) {
      await _local.updateLocal(
        localId,
        name: trimmed,
        syncStatus: SyncStatus.pendingCreate,
      );
      final result = await sync();
      return result.syncedWithServer;
    }

    await _local.updateLocal(
      localId,
      name: trimmed,
      syncStatus: SyncStatus.pendingUpdate,
    );

    try {
      await _api.put<void>(
        '${ApiConstants.categories}/${category.id}',
        data: category.toJson(),
        parser: (_) {},
      );
      await _local.updateLocal(localId, syncStatus: SyncStatus.synced);
      return true;
    } catch (e) {
      if (_isOfflineError(e)) return false;
      rethrow;
    }
  }

  // 4a) Remove from phone only - next server fetch will retrieve it again
  Future<void> deleteLocalOnly(CategoryModel category) async {
    final localId = category.localId;
    if (localId == null) return;
    await _local.deleteLocal(localId);
  }

  // 4b) Delete locally first, then try deleting on server
  Future<bool> delete(CategoryModel category) async {
    final localId = category.localId;
    if (localId == null) return false;

    if (category.id == 0) {
      await _local.deleteLocal(localId);
      return true;
    }

    await _local.updateLocal(localId, syncStatus: SyncStatus.pendingDelete);

    try {
      await _api.delete<void>(
        '${ApiConstants.categories}/${category.id}',
        parser: (_) {},
      );
      await _local.deleteLocal(localId);
      return true;
    } catch (e) {
      if (_isOfflineError(e)) return false;
      rethrow;
    }
  }

  // 5) Push all pending local changes, then pull latest from server
  Future<SyncResult> sync({CancelToken? cancelToken}) async {
    int pushed = 0;

    try {
      final pending = await _local.getPending();
      for (final item in pending) {
        final localId = item.localId;
        if (localId == null) continue;

        if (item.syncStatus == SyncStatus.pendingCreate) {
          final payload = CategoryModel(
            id: 0,
            name: item.name,
            createAt: item.createAt,
          );
          final created = await _api.post<CategoryModel>(
            ApiConstants.categories,
            data: payload.toJson(),
            cancelToken: cancelToken,
            parser: (data) => data is Map<String, dynamic>
                ? CategoryModel.fromJson(data)
                : payload,
          );
          await _local.updateLocal(
            localId,
            serverId: created.id,
            createAt: created.createAt,
            syncStatus: SyncStatus.synced,
          );
          pushed++;
        } else if (item.syncStatus == SyncStatus.pendingUpdate) {
          if (item.id != 0) {
            await _api.put<void>(
              '${ApiConstants.categories}/${item.id}',
              data: item.toJson(),
              cancelToken: cancelToken,
              parser: (_) {},
            );
          }
          await _local.updateLocal(localId, syncStatus: SyncStatus.synced);
          pushed++;
        } else if (item.syncStatus == SyncStatus.pendingDelete) {
          if (item.id != 0) {
            await _api.delete<void>(
              '${ApiConstants.categories}/${item.id}',
              cancelToken: cancelToken,
              parser: (_) {},
            );
          }
          await _local.deleteLocal(localId);
          pushed++;
        }
      }

      final remoteList = await _api.getList<CategoryModel>(
        ApiConstants.categories,
        fromJson: CategoryModel.fromJson,
        cancelToken: cancelToken,
      );

      await _local.mergeServerCategories(remoteList);

      return SyncResult(pushedCount: pushed, syncedWithServer: true);
    } catch (e) {
      if (e is DioException && e.type == DioExceptionType.cancel) rethrow;
      if (_isOfflineError(e)) {
        return SyncResult(pushedCount: pushed, syncedWithServer: false);
      }
      rethrow;
    }
  }

  Future<void> clearLocal() => _local.clearAll();

  bool _isOfflineError(Object e) {
    if (e is ApiException) {
      return e.statusCode == null || e.statusCode! >= 500;
    }
    if (e is DioException) {
      return e.response == null || (e.response?.statusCode ?? 0) >= 500;
    }
    return false;
  }
}
