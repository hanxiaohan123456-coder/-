import 'package:sqflite/sqflite.dart';

class FavoriteFolder {
  final int id;
  final String name;
  final int? parentId;
  final int created;

  const FavoriteFolder({
    required this.id,
    required this.name,
    required this.parentId,
    required this.created,
  });

  factory FavoriteFolder.fromMap(Map<String, Object?> row) => FavoriteFolder(
        id: row['id'] as int,
        name: row['name'] as String,
        parentId: row['parent_id'] as int?,
        created: (row['created'] as int?) ?? 0,
      );
}

class FavoriteRecord {
  final String item;
  final String kind;
  final int created;
  final int? folderId;

  const FavoriteRecord({
    required this.item,
    required this.kind,
    required this.created,
    required this.folderId,
  });

  factory FavoriteRecord.fromMap(Map<String, Object?> row) => FavoriteRecord(
        item: row['item'] as String,
        kind: row['kind'] as String,
        created: (row['created'] as int?) ?? 0,
        folderId: row['folder_id'] as int?,
      );
}

class FavoriteFolderNode {
  final FavoriteFolder folder;
  final int depth;
  final String path;

  const FavoriteFolderNode(this.folder, this.depth, this.path);
}

/// 把目录表展平为移动到文件夹对话框中的选项。递归带访问集合，坏数据也不会死循环。
List<FavoriteFolderNode> flattenFavoriteFolders(
  List<FavoriteFolder> folders, {
  int? parentId,
  String parentPath = '',
  int depth = 0,
  Set<int>? ancestors,
}) {
  final result = <FavoriteFolderNode>[];
  final seen = ancestors ?? <int>{};
  final children =
      folders.where((folder) => folder.parentId == parentId).toList()
        ..sort((a, b) {
          final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          return byName != 0 ? byName : a.id.compareTo(b.id);
        });
  for (final folder in children) {
    if (!seen.add(folder.id)) continue;
    final path =
        parentPath.isEmpty ? folder.name : '$parentPath / ${folder.name}';
    result.add(FavoriteFolderNode(folder, depth, path));
    result.addAll(flattenFavoriteFolders(
      folders,
      parentId: folder.id,
      parentPath: path,
      depth: depth + 1,
      ancestors: {...seen},
    ));
  }
  return result;
}

/// 返回从根目录到指定目录的导航链。
List<FavoriteFolder> favoriteFolderChain(
  List<FavoriteFolder> folders,
  int? folderId,
) {
  if (folderId == null) return [];
  final byId = {for (final folder in folders) folder.id: folder};
  final chain = <FavoriteFolder>[];
  final seen = <int>{};
  int? current = folderId;
  while (current != null && seen.add(current)) {
    final folder = byId[current];
    if (folder == null) break;
    chain.add(folder);
    current = folder.parentId;
  }
  return chain.reversed.toList();
}

class FavoriteStore {
  final Database db;
  const FavoriteStore(this.db);

  static Future<void> createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS fav_folders(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        parent_id INTEGER,
        created INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_fav_folders_parent ON fav_folders(parent_id)');
    await db
        .execute('CREATE INDEX IF NOT EXISTS idx_fav_folder ON fav(folder_id)');
  }

  /// v2 -> v3：只加列和目录表，原 fav 行保持原样，folder_id 为 NULL 即根目录。
  static Future<void> upgradeV2ToV3(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(fav)');
    if (!columns.any((column) => column['name'] == 'folder_id')) {
      await db.execute('ALTER TABLE fav ADD COLUMN folder_id INTEGER');
    }
    await createTables(db);
  }

  Future<List<FavoriteFolder>> folders() async {
    final rows = await db.query(
      'fav_folders',
      orderBy: 'name COLLATE NOCASE, id',
    );
    return rows.map(FavoriteFolder.fromMap).toList();
  }

  Future<List<FavoriteRecord>> favoritesIn(int? folderId) async {
    final rows = await db.query(
      'fav',
      where: folderId == null ? 'folder_id IS NULL' : 'folder_id = ?',
      whereArgs: folderId == null ? null : [folderId],
      orderBy: 'created DESC',
    );
    return rows.map(FavoriteRecord.fromMap).toList();
  }

  Future<List<FavoriteRecord>> allFavorites() async {
    final rows = await db.query('fav', orderBy: 'created DESC');
    return rows.map(FavoriteRecord.fromMap).toList();
  }

  Future<FavoriteFolder?> folderById(int id) async {
    final rows =
        await db.query('fav_folders', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : FavoriteFolder.fromMap(rows.first);
  }

  Future<int> createFolder(String name, {int? parentId}) async {
    final clean = normalizeFavoriteFolderName(name);
    await _validateParent(parentId);
    await _ensureUniqueName(clean, parentId);
    return db.insert('fav_folders', {
      'name': clean,
      'parent_id': parentId,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> renameFolder(int id, String name) async {
    final clean = normalizeFavoriteFolderName(name);
    final rows =
        await db.query('fav_folders', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) throw StateError('文件夹不存在');
    final folder = FavoriteFolder.fromMap(rows.first);
    await _ensureUniqueName(clean, folder.parentId, exceptId: id);
    await db.update(
      'fav_folders',
      {'name': clean},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> moveFavorite(
    String item,
    String kind,
    int? folderId,
  ) async {
    await _validateParent(folderId);
    await db.update(
      'fav',
      {'folder_id': folderId},
      where: 'item = ? AND kind = ?',
      whereArgs: [item, kind],
    );
  }

  Future<void> removeFavorite(String item, String kind) async {
    await db.delete(
      'fav',
      where: 'item = ? AND kind = ?',
      whereArgs: [item, kind],
    );
  }

  /// 删除目录及其所有后代目录，但所有收藏都移到被删目录的上一级，不丢数据。
  Future<int> deleteFolderSafely(int id) async {
    return db.transaction((txn) async {
      final rows = await txn.query('fav_folders');
      final folders = rows.map(FavoriteFolder.fromMap).toList();
      final target = folders.where((folder) => folder.id == id).firstOrNull;
      if (target == null) return 0;
      final ids = <int>{};
      var changed = true;
      ids.add(id);
      while (changed) {
        changed = false;
        for (final folder in folders) {
          if (folder.parentId != null &&
              ids.contains(folder.parentId) &&
              ids.add(folder.id)) {
            changed = true;
          }
        }
      }
      final marks = List.filled(ids.length, '?').join(',');
      final args = ids.toList();
      final count = Sqflite.firstIntValue(await txn.rawQuery(
            'SELECT COUNT(*) FROM fav WHERE folder_id IN ($marks)',
            args,
          )) ??
          0;
      await txn.rawUpdate(
        'UPDATE fav SET folder_id = ? WHERE folder_id IN ($marks)',
        [target.parentId, ...args],
      );
      await txn.delete(
        'fav_folders',
        where: 'id IN ($marks)',
        whereArgs: args,
      );
      return count;
    });
  }

  Future<void> _validateParent(int? parentId) async {
    if (parentId == null) return;
    final exists = await folderById(parentId);
    if (exists == null) throw StateError('目标文件夹不存在');
  }

  Future<void> _ensureUniqueName(
    String name,
    int? parentId, {
    int? exceptId,
  }) async {
    final parentClause =
        parentId == null ? 'parent_id IS NULL' : 'parent_id = ?';
    final rows = await db.query(
      'fav_folders',
      where: 'lower(name) = lower(?) AND $parentClause'
          '${exceptId == null ? '' : ' AND id != ?'}',
      whereArgs: [
        name,
        if (parentId != null) parentId,
        if (exceptId != null) exceptId,
      ],
    );
    if (rows.isNotEmpty) throw StateError('同一层级已有同名文件夹');
  }
}

String normalizeFavoriteFolderName(String raw) {
  final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (name.isEmpty) throw ArgumentError('文件夹名称不能为空');
  if (name.length > 60) throw ArgumentError('文件夹名称不能超过 60 个字符');
  return name;
}
