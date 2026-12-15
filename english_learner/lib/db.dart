import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'models.dart';

class AppDb {
  static late Database _dict; // 词典库（只读，随 App 发布）
  static late Database _user; // 用户库（收藏、标注，词典更新不会丢）
  static const _dictVersion = 2; // 替换 assets/words.db 后把它 +1
  static final favVersion = ValueNotifier<int>(0);

  static Future<void> init() async {
    final dir = await getDatabasesPath();
    await Directory(dir).create(recursive: true);
    final dictPath = join(dir, 'words.db');
    final verFile = File(join(dir, 'words.ver'));
    final cur = await verFile.exists() ? int.tryParse(await verFile.readAsString()) : null;
    if (!await File(dictPath).exists() || cur != _dictVersion) {
      final data = await rootBundle.load('assets/words.db');
      await File(dictPath).writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true);
      await verFile.writeAsString('$_dictVersion');
    }
    _dict = await openDatabase(dictPath, readOnly: true);
    _user = await openDatabase(join(dir, 'user.db'), version: 1, onCreate: (db, v) async {
      await db.execute('CREATE TABLE fav(item TEXT, kind TEXT, created INTEGER, PRIMARY KEY(item, kind))');
      await db.execute('CREATE TABLE note(item TEXT PRIMARY KEY, text TEXT, color INTEGER, mastery INTEGER)');
    });
  }

  // ---------- 词典 ----------
  static const _levelWhere = "(' ' || tags || ' ') LIKE ?";
  static const _order = 'CASE WHEN frq>0 THEN 0 ELSE 1 END, frq, word';

  static Future<int> countByLevel(String level) async {
    final r = await _dict.rawQuery(
        'SELECT COUNT(*) c FROM words WHERE $_levelWhere', ['% $level %']);
    return Sqflite.firstIntValue(r) ?? 0;
  }

  static Future<List<Word>> wordsByLevel(String level, {int limit = 50, int offset = 0}) async {
    final r = await _dict.query('words',
        where: _levelWhere, whereArgs: ['% $level %'],
        orderBy: _order, limit: limit, offset: offset);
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
        orderBy: _order, limit: 50);
    return r.map(Word.fromMap).toList();
  }

  static Future<List<Phrase>> phrases({String? q, int limit = 2000}) async {
    final hasQ = q != null && q.trim().isNotEmpty;
    final r = await _dict.query('phrases',
        where: hasQ ? 'phrase LIKE ? OR translation LIKE ?' : null,
        whereArgs: hasQ ? ['%${q.trim()}%', '%${q.trim()}%'] : null,
        orderBy: 'phrase', limit: limit);
    return r.map(Phrase.fromMap).toList();
  }

  /// 游戏用：随机取词；level 为空则从全部词库取
  static Future<List<Word>> randomWords(String level, int n) async {
    final r = await _dict.query('words',
        where: level.isEmpty ? "translation != ''" : "$_levelWhere AND translation != ''",
        whereArgs: level.isEmpty ? null : ['% $level %'],
        orderBy: 'RANDOM()',
        limit: n);
    return r.map(Word.fromMap).toList();
  }

  // ---------- 收藏 ----------
  static Future<bool> isFav(String item, String kind) async {
    final r = await _user.query('fav', where: 'item=? AND kind=?', whereArgs: [item, kind]);
    return r.isNotEmpty;
  }

  static Future<bool> toggleFav(String item, String kind) async {
    final fav = await isFav(item, kind);
    if (fav) {
      await _user.delete('fav', where: 'item=? AND kind=?', whereArgs: [item, kind]);
    } else {
      await _user.insert('fav', {
        'item': item, 'kind': kind,
        'created': DateTime.now().millisecondsSinceEpoch,
      });
    }
    favVersion.value++;
    return !fav;
  }

  static Future<List<Word>> favoriteWords() async {
    final f = await _user.query('fav', where: "kind='word'", orderBy: 'created DESC');
    final out = <Word>[];
    for (final row in f) {
      final r = await _dict.query('words', where: 'word=?', whereArgs: [row['item']], limit: 1);
      if (r.isNotEmpty) out.add(Word.fromMap(r.first));
    }
    return out;
  }

  static Future<List<Phrase>> favoritePhrases() async {
    final f = await _user.query('fav', where: "kind='phrase'", orderBy: 'created DESC');
    final out = <Phrase>[];
    for (final row in f) {
      final r = await _dict.query('phrases', where: 'phrase=?', whereArgs: [row['item']], limit: 1);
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
