import 'dart:convert';

import 'package:flutter/services.dart';

/// 教材词库目录：出版社 → 学段/年级 → 册 → 单元。
///
/// 数据来自 assets/textbooks.json（由 tools/import_textbooks.py 生成）。
/// 词条本身仍存于 words.db，这里只存层级与「单元 → 单词」归属关系，
/// 同一个单词可属于多个单元，天然保留多归属；词条在 words.db 中按 word 去重。
class TextbookUnit {
  final String id;
  final String label;
  final List<String> words;
  const TextbookUnit(this.id, this.label, this.words);
}

class TextbookVolume {
  final String id;
  final String label;
  final List<TextbookUnit> units;
  const TextbookVolume(this.id, this.label, this.units);
}

class TextbookGrade {
  final String id;
  final String label;
  final String stage;
  final List<TextbookVolume> volumes;
  const TextbookGrade(this.id, this.label, this.stage, this.volumes);
}

class TextbookPublisher {
  final String id;
  final String name;
  final List<TextbookGrade> grades;
  const TextbookPublisher(this.id, this.name, this.grades);
}

/// 分类（中考/高考/四级…）下的一本词书；words 为 delta-varint + base64 编码的词 id 序列。
class WordBook {
  final String id;
  final String title;
  final int count;
  final String encoded;
  const WordBook(this.id, this.title, this.count, this.encoded);
}

class BookCategory {
  final String id;
  final String name;
  final List<WordBook> books;
  const BookCategory(this.id, this.name, this.books);
}

class TextbookCatalog {
  final List<TextbookPublisher> publishers;
  final List<String> vocab;
  final List<BookCategory> categories;

  const TextbookCatalog(this.publishers, this.vocab, this.categories);

  static Future<TextbookCatalog> load() async {
    final s = await rootBundle.loadString('assets/textbooks.json');
    return parse(s);
  }

  static TextbookCatalog parse(String source) {
    final root = jsonDecode(source) as Map<String, dynamic>;
    final vocab = (root['vocab'] as List<dynamic>? ?? const []).cast<String>();
    final categories =
        (root['categories'] as List<dynamic>? ?? const []).map((c) {
      final cm = c as Map<String, dynamic>;
      final books = (cm['books'] as List<dynamic>? ?? const []).map((b) {
        final bm = b as Map<String, dynamic>;
        return WordBook(bm['id'] as String, bm['title'] as String,
            (bm['count'] as int?) ?? 0, bm['words'] as String);
      }).toList();
      return BookCategory(cm['id'] as String, cm['name'] as String, books);
    }).toList();
    final list = root['publishers'] as List<dynamic>? ?? const [];
    return TextbookCatalog(
        list.map((p) {
          final pm = p as Map<String, dynamic>;
          final grades = (pm['grades'] as List<dynamic>? ?? const []).map((g) {
            final gm = g as Map<String, dynamic>;
            final volumes =
                (gm['volumes'] as List<dynamic>? ?? const []).map((v) {
              final vm = v as Map<String, dynamic>;
              final units =
                  (vm['units'] as List<dynamic>? ?? const []).map((u) {
                final um = u as Map<String, dynamic>;
                return TextbookUnit(
                  um['id'] as String,
                  um['label'] as String,
                  (um['words'] as List<dynamic>? ?? const []).cast<String>(),
                );
              }).toList();
              return TextbookVolume(
                  vm['id'] as String, vm['label'] as String, units);
            }).toList();
            return TextbookGrade(gm['id'] as String, gm['label'] as String,
                (gm['stage'] as String?) ?? '', volumes);
          }).toList();
          return TextbookPublisher(
              pm['id'] as String, pm['name'] as String, grades);
        }).toList(),
        vocab,
        categories);
  }

  /// delta-varint + base64 解码为词 id，再映射回去重词表。
  static List<int> decodeIds(String encoded, int count) {
    if (encoded.isEmpty || count <= 0) return const [];
    final bytes = base64.decode(encoded);
    final out = <int>[];
    var i = 0, prev = 0;
    while (out.length < count && i < bytes.length) {
      var delta = 0, shift = 0, byte = 0;
      do {
        byte = bytes[i++];
        delta |= (byte & 0x7F) << shift;
        shift += 7;
      } while ((byte & 0x80) != 0 && i < bytes.length);
      prev += delta;
      out.add(prev);
    }
    return out;
  }

  List<String> bookWords(WordBook book) => decodeIds(book.encoded, book.count)
      .where((i) => i >= 0 && i < vocab.length)
      .map((i) => vocab[i])
      .toList();

  WordBook? bookById(String id) {
    for (final c in categories) {
      for (final b in c.books) {
        if (b.id == id) return b;
      }
    }
    return null;
  }

  List<TextbookGrade> gradesOf(String publisherId) => publishers
      .where((p) => p.id == publisherId)
      .expand((p) => p.grades)
      .toList();

  List<TextbookVolume> volumesOf(String publisherId, String gradeId) =>
      gradesOf(publisherId)
          .where((g) => g.id == gradeId)
          .expand((g) => g.volumes)
          .toList();

  List<TextbookUnit> unitsOf(
          String publisherId, String gradeId, String volumeId) =>
      volumesOf(publisherId, gradeId)
          .where((v) => v.id == volumeId)
          .expand((v) => v.units)
          .toList();

  /// 按 id 找到单元（层级 id 全局唯一）。
  TextbookUnit? unitById(String unitId) {
    for (final p in publishers) {
      for (final g in p.grades) {
        for (final v in g.volumes) {
          for (final u in v.units) {
            if (u.id == unitId) return u;
          }
        }
      }
    }
    return null;
  }

  /// 这个单词出现在哪些单元（用于词条详情里显示教材归属）。
  List<String> unitLabelsForWord(String word) {
    final out = <String>[];
    final w = word.toLowerCase();
    for (final p in publishers) {
      for (final g in p.grades) {
        for (final v in g.volumes) {
          for (final u in v.units) {
            if (u.words.any((x) => x.toLowerCase() == w)) {
              out.add('${p.name} · ${g.label} · ${v.label} · ${u.label}');
            }
          }
        }
      }
    }
    return out;
  }

  int get unitCount => publishers.fold(
      0,
      (n, p) =>
          n +
          p.grades.fold(0,
              (m, g) => m + g.volumes.fold(0, (k, v) => k + v.units.length)));
}
