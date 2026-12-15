import 'dart:io';

import 'package:english_learner/favorite_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late String dbPath;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('xiaohan_favorites_');
    dbPath = p.join(tempDir.path, 'user.db');
    final old = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE fav(item TEXT, kind TEXT, created INTEGER, '
            'PRIMARY KEY(item, kind))',
          );
        },
      ),
    );
    await old.insert('fav', {
      'item': 'legacy',
      'kind': 'word',
      'created': 1,
    });
    await old.insert('fav', {
      'item': 'Good morning',
      'kind': 'phrase',
      'created': 2,
    });
    await old.close();
  });

  tearDown(() async {
    await databaseFactoryFfi.deleteDatabase(dbPath);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<Database> openV3() => databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 3,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 3) await FavoriteStore.upgradeV2ToV3(db);
          },
        ),
      );

  test('v2 老收藏迁移到 v3 后完整保留在根目录', () async {
    final db = await openV3();
    final store = FavoriteStore(db);
    final root = await store.favoritesIn(null);
    expect(root.map((record) => record.item),
        containsAll(['legacy', 'Good morning']));
    expect(root.every((record) => record.folderId == null), isTrue);
    final columns = await db.rawQuery('PRAGMA table_info(fav)');
    expect(columns.any((column) => column['name'] == 'folder_id'), isTrue);
    await db.close();
  });

  test('任意层级目录支持新建、重命名、移动和移出', () async {
    final db = await openV3();
    final store = FavoriteStore(db);
    final rootId = await store.createFolder('考试');
    final childId = await store.createFolder('中考', parentId: rootId);
    final grandId = await store.createFolder('易错词', parentId: childId);
    final leafId = await store.createFolder('动词', parentId: grandId);
    expect((await store.folders()), hasLength(4));

    await store.renameFolder(childId, '中考高频');
    await store.moveFavorite('legacy', 'word', leafId);
    expect((await store.favoritesIn(leafId)).single.item, 'legacy');
    expect(await store.favoritesIn(null), hasLength(1));

    await store.moveFavorite('legacy', 'word', null);
    expect(
        (await store.favoritesIn(null)).map((e) => e.item), contains('legacy'));
    expect(await store.favoritesIn(leafId), isEmpty);
    await db.close();
  });

  test('删除目录及后代时收藏移到上一级，不丢收藏', () async {
    final db = await openV3();
    final store = FavoriteStore(db);
    final parentId = await store.createFolder('高考');
    final targetId = await store.createFolder('阅读', parentId: parentId);
    final childId = await store.createFolder('细节题', parentId: targetId);
    final grandId = await store.createFolder('同义替换', parentId: childId);
    final siblingId = await store.createFolder('写作', parentId: parentId);
    await store.moveFavorite('legacy', 'word', targetId);
    await store.moveFavorite('Good morning', 'phrase', grandId);

    final moved = await store.deleteFolderSafely(targetId);
    expect(moved, 2);
    expect((await store.folders()).map((folder) => folder.id),
        unorderedEquals([parentId, siblingId]));
    final kept = await store.favoritesIn(parentId);
    expect(kept.map((record) => record.item),
        containsAll(['legacy', 'Good morning']));
    await db.close();
  });

  test('同级重名被拒绝，面包屑和完整路径不受层数限制', () async {
    final db = await openV3();
    final store = FavoriteStore(db);
    final a = await store.createFolder('A');
    final b = await store.createFolder('B', parentId: a);
    final c = await store.createFolder('C', parentId: b);
    await expectLater(
      store.createFolder(' c ', parentId: b),
      throwsA(isA<StateError>()),
    );
    final folders = await store.folders();
    expect(
      favoriteFolderChain(folders, c).map((folder) => folder.name),
      ['A', 'B', 'C'],
    );
    final flat = flattenFavoriteFolders(folders);
    final deepest = flat.singleWhere((node) => node.folder.id == c);
    expect(deepest.path, 'A / B / C');
    expect(deepest.depth, 2);
    await db.close();
  });

  test('删除根目录下的文件夹会把收藏安全移回未分类', () async {
    final db = await openV3();
    final store = FavoriteStore(db);
    final rootId = await store.createFolder('临时');
    final childId = await store.createFolder('子目录', parentId: rootId);
    await store.moveFavorite('legacy', 'word', childId);
    expect(await store.deleteFolderSafely(rootId), 1);
    expect(await store.folders(), isEmpty);
    expect((await store.favoritesIn(null)).map((item) => item.item),
        contains('legacy'));
    await db.close();
  });
}
