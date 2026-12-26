import '../../../core/database/app_database.dart';

class CategoryModel {
  final int? localId;
  final int id;
  final String name;
  final DateTime createAt;
  final String syncStatus;

  CategoryModel({
    this.localId,
    required this.id,
    required this.name,
    required this.createAt,
    this.syncStatus = SyncStatus.synced,
  });

  bool get isSynced => syncStatus == SyncStatus.synced;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      createAt:
          DateTime.tryParse(json['createAt']?.toString() ?? '') ??
          DateTime.now(),
      syncStatus: SyncStatus.synced,
    );
  }

  factory CategoryModel.fromDb(Category row) {
    return CategoryModel(
      localId: row.localId,
      id: row.serverId ?? 0,
      name: row.name,
      createAt: row.createAt,
      syncStatus: row.syncStatus,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name.trim(),
    'createAt': createAt.toUtc().toIso8601String(),
  };
}
