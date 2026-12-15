import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'favorite_store.dart';
import 'models.dart';

class AppDb {
  static late Database _dict; // 词典库（只读，随 App 发布）
  static late Database _user; // 用户库（收藏、标注，词典更新不会丢）
  static const _dictVersion = 3; // 替换 assets/words.db 后把它 +1
  static final favVersion = ValueNotifier<int>(0);

  static Future<void> init() async {
    final dir = await getDatabasesPath();
    await Directory(dir).create(recursive: true);
    final dictPath = join(dir, 'words.db');
    final verFile = File(join(dir, 'words.ver'));
    final cur = await verFile.exists()
        ? int.tryParse(await verFile.readAsString())
        : null;
    if (!await File(dictPath).exists() || cur != _dictVersion) {
      final data = await rootBundle.load('assets/words.db');
      await File(dictPath).writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true);
      await verFile.writeAsString('$_dictVersion');
    }
    _dict = await openDatabase(dictPath, readOnly: true);
    _user = await openDatabase(join(dir, 'user.db'), version: 3,
        onCreate: (db, v) async {
      await _createUserTables(db);
    }, onUpgrade: (db, old, v) async {
      // v1 只有 fav/note，升级时只补新表，不碰用户的收藏与标注
      if (old < 2) {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS user_words(
            word TEXT PRIMARY KEY COLLATE NOCASE, phonetic TEXT, translation TEXT,
            definition TEXT, source TEXT, need_translate INTEGER DEFAULT 0, created INTEGER)
        ''');
      }
      if (old < 3) {
        await FavoriteStore.upgradeV2ToV3(db);
      }
    });
  }

  static Future<void> _createUserTables(Database db) async {
    await db.execute('''
      CREATE TABLE fav(
        item TEXT, kind TEXT, created INTEGER, folder_id INTEGER,
        PRIMARY KEY(item, kind)
      )
    ''');
    await db.execute(
        'CREATE TABLE note(item TEXT PRIMARY KEY, text TEXT, color INTEGER, mastery INTEGER)');
    await db.execute('''
      CREATE TABLE user_words(
        word TEXT PRIMARY KEY COLLATE NOCASE, phonetic TEXT, translation TEXT,
        definition TEXT, source TEXT, need_translate INTEGER DEFAULT 0, created INTEGER)
    ''');
    await FavoriteStore.createTables(db);
  }

  // ---------- 用户词库（导入） ----------

  /// 批量写入用户词条；已存在时只补空字段，避免重复导入冲掉已补的释义。
  static Future<int> upsertUserWords(List<UserWord> list) async {
    var n = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final w in list) {
      final word = w.word.trim();
      if (word.isEmpty) continue;
      final old =
          await _user.query('user_words', where: 'word=?', whereArgs: [word]);
      final merged = UserWord(
        word: word,
        phonetic: w.phonetic.isNotEmpty
            ? w.phonetic
            : (old.isEmpty ? '' : (old.first['phonetic'] ?? '') as String),
        translation: w.translation.isNotEmpty
            ? w.translation
            : (old.isEmpty ? '' : (old.first['translation'] ?? '') as String),
        definition: w.definition.isNotEmpty
            ? w.definition
            : (old.isEmpty ? '' : (old.first['definition'] ?? '') as String),
        source: w.source,
        needTranslate: w.translation.isNotEmpty ||
                (old.isNotEmpty &&
                    ((old.first['translation'] ?? '') as String).isNotEmpty)
            ? false
            : true,
        created: old.isEmpty ? now : (old.first['created'] as int?) ?? now,
      );
      await _user.insert('user_words', merged.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      n++;
    }
    return n;
  }

  static Future<List<UserWord>> userWords() async {
    final r = await _user.query('user_words', orderBy: 'created DESC, word');
    return r.map(UserWord.fromMap).toList();
  }

  static Future<List<UserWord>> searchUserWords(String q) async {
    q = q.trim();
    if (q.isEmpty) return [];
    final r = await _user.query('user_words',
        where: 'word LIKE ? OR translation LIKE ?',
        whereArgs: ['%$q%', '%$q%'],
        orderBy: 'word',
        limit: 100);
    return r.map(UserWord.fromMap).toList();
  }

  static Future<void> deleteUserWord(String word) async {
    await _user.delete('user_words', where: 'word=?', whereArgs: [word]);
  }

  static Future<void> updateUserWord(UserWord w) async {
    await _user
        .update('user_words', w.toMap(), where: 'word=?', whereArgs: [w.word]);
  }

  /// 用内置词库离线补释；返回是否找到非空释义。
  static Future<String?> builtInTranslation(String word) async {
    final r = await _dict.query('words',
        columns: ['translation', 'phonetic'],
        where: 'word=?',
        whereArgs: [word],
        limit: 1);
    if (r.isEmpty) return null;
    final tr = (r.first['translation'] ?? '') as String;
    return tr.trim().isEmpty ? null : tr;
  }

  static Future<String?> builtInPhonetic(String word) async {
    final r = await _dict.query('words',
        columns: ['phonetic'], where: 'word=?', whereArgs: [word], limit: 1);
    if (r.isEmpty) return null;
    final p = (r.first['phonetic'] ?? '') as String;
    return p.trim().isEmpty ? null : p;
  }

  // ---------- 词典 ----------
  static const _levelWhere = "(' ' || tags || ' ') LIKE ?";
  static const _order = 'CASE WHEN frq>0 THEN 0 ELSE 1 END, frq, word';

  static Future<int> countByLevel(String level) async {
    final r = await _dict.rawQuery(
        'SELECT COUNT(*) c FROM words WHERE $_levelWhere', ['% $level %']);
    return Sqflite.firstIntValue(r) ?? 0;
  }

  static Future<List<Word>> wordsByLevel(String level,
      {int limit = 50, int offset = 0}) async {
    final r = await _dict.query('words',
        where: _levelWhere,
        whereArgs: ['% $level %'],
        orderBy: _order,
        limit: limit,
        offset: offset);
    return r.map(Word.fromMap).toList();
  }

  /// 教材单元用一批单词名取回词条。按传入顺序返回，SQLite 变量数分块查询。
  static Future<List<Word>> wordsByNames(List<String> names) async {
    if (names.isEmpty) return [];
    final found = <String, Word>{};
    const step = 400;
    for (var i = 0; i < names.length; i += step) {
      final end = i + step > names.length ? names.length : i + step;
      final chunk = names.sublist(i, end);
      final marks = List.filled(chunk.length, '?').join(',');
      final r = await _dict.query('words',
          where: 'word IN ($marks)', whereArgs: chunk);
      for (final row in r) {
        final w = Word.fromMap(row);
        found[w.word.toLowerCase()] = w;
      }
    }
    final out = <Word>[];
    for (final n in names) {
      final w = found[n.toLowerCase()];
      if (w != null) out.add(w);
    }
    return out;
  }

  static Future<List<Word>> searchWords(String q) async {
    q = q.trim();
    if (q.isEmpty) return [];
    final isAscii = RegExp(r'^[\x00-\x7F]+$').hasMatch(q);
    final r = await _dict.query('words',
        where: isAscii ? 'word LIKE ?' : 'translation LIKE ?',
        whereArgs: [isAscii ? '$q%' : '%$q%'],
        orderBy: _order,
        limit: 50);
    return r.map(Word.fromMap).toList();
  }

  static Future<List<Phrase>> phrases({String? q, int limit = 2000}) async {
    final hasQ = q != null && q.trim().isNotEmpty;
    final r = await _dict.query('phrases',
        where: hasQ ? 'phrase LIKE ? OR translation LIKE ?' : null,
        whereArgs: hasQ ? ['%${q.trim()}%', '%${q.trim()}%'] : null,
        orderBy: 'phrase',
        limit: limit);
    return r.map(Phrase.fromMap).toList();
  }

  /// 游戏用：随机取词；level 为空则从全部词库取
  static Future<List<Word>> randomWords(String level, int n) async {
    final r = await _dict.query('words',
        where: level.isEmpty
            ? "translation != ''"
            : "$_levelWhere AND translation != ''",
        whereArgs: level.isEmpty ? null : ['% $level %'],
        orderBy: 'RANDOM()',
        limit: n);
    return r.map(Word.fromMap).toList();
  }

  // ---------- 收藏 ----------
  static FavoriteStore get favoriteStore => FavoriteStore(_user);

  static Future<List<FavoriteFolder>> favoriteFolders() =>
      favoriteStore.folders();

  static Future<List<FavoriteRecord>> favoriteRecords(int? folderId) =>
      favoriteStore.favoritesIn(folderId);

  static Future<List<FavoriteRecord>> allFavoriteRecords() =>
      favoriteStore.allFavorites();

  static Future<int> createFavoriteFolder(String name, {int? parentId}) async {
    final id = await favoriteStore.createFolder(name, parentId: parentId);
    favVersion.value++;
    return id;
  }

  static Future<void> renameFavoriteFolder(int id, String name) async {
    await favoriteStore.renameFolder(id, name);
    favVersion.value++;
  }

  static Future<void> moveFavorite(
      String item, String kind, int? folderId) async {
    await favoriteStore.moveFavorite(item, kind, folderId);
    favVersion.value++;
  }

  static Future<int> deleteFavoriteFolderSafely(int id) async {
    final moved = await favoriteStore.deleteFolderSafely(id);
    favVersion.value++;
    return moved;
  }

  static Future<void> removeFavorite(String item, String kind) async {
    await favoriteStore.removeFavorite(item, kind);
    favVersion.value++;
  }

  static Future<bool> isFav(String item, String kind) async {
    final r = await _user
        .query('fav', where: 'item=? AND kind=?', whereArgs: [item, kind]);
    return r.isNotEmpty;
  }

  static Future<bool> toggleFav(String item, String kind) async {
    final fav = await isFav(item, kind);
    if (fav) {
      await _user
          .delete('fav', where: 'item=? AND kind=?', whereArgs: [item, kind]);
    } else {
      await _user.insert('fav', {
        'item': item,
        'kind': kind,
        'created': DateTime.now().millisecondsSinceEpoch,
      });
    }
    favVersion.value++;
    return !fav;
  }

  static Future<List<Word>> favoriteWords() async {
    final f =
        await _user.query('fav', where: "kind='word'", orderBy: 'created DESC');
    final out = <Word>[];
    for (final row in f) {
      final r = await _dict.query('words',
          where: 'word=?', whereArgs: [row['item']], limit: 1);
      if (r.isNotEmpty) {
        out.add(Word.fromMap(r.first));
      } else {
        final u = await _user.query('user_words',
            where: 'word=?', whereArgs: [row['item']], limit: 1);
        if (u.isNotEmpty) {
          final w = UserWord.fromMap(u.first);
          out.add(Word(
              word: w.word,
              phonetic: w.phonetic,
              translation: w.translation,
              definition: w.definition,
              tags: w.needTranslate ? '待翻译' : ''));
        }
      }
    }
    return out;
  }

  static Future<List<Phrase>> favoritePhrases() async {
    final f = await _user.query('fav',
        where: "kind='phrase'", orderBy: 'created DESC');
    final out = <Phrase>[];
    for (final row in f) {
      final r = await _dict.query('phrases',
          where: 'phrase=?', whereArgs: [row['item']], limit: 1);
      if (r.isNotEmpty) out.add(Phrase.fromMap(r.first));
    }
    return out;
  }

  // ---------- 标注 ----------
  static Future<Note?> getNote(String item) async {
    final r = await _user.query('note', where: 'item=?', whereArgs: [item]);
    if (r.isEmpty) return null;
    final m = r.first;
    return Note(
        text: (m['text'] ?? '') as String,
        color: (m['color'] ?? 0) as int,
        mastery: (m['mastery'] ?? 0) as int);
  }

  static Future<void> saveNote(String item, Note n) async {
    await _user.insert('note',
        {'item': item, 'text': n.text, 'color': n.color, 'mastery': n.mastery},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
