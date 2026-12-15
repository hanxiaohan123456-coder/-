import 'dart:convert';

import 'models.dart';

/// 把用户提供的文本/文件解析为用户词条。只做本地解析，不依赖网络。
class Importers {
  /// 一行一个词：支持 `word`、`word,释义`、`word\t释义`、`word，释义`。
  static List<UserWord> fromWordsText(String text, {String source = '手动输入'}) {
    final out = <UserWord>[];
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split(RegExp(r'[,，\t]'));
      final word = parts.first.trim();
      if (word.isEmpty) continue;
      final tr = parts.length > 1 ? parts.sublist(1).join(' ').trim() : '';
      out.add(UserWord(word: word, translation: tr, source: source));
    }
    return out;
  }

  /// 极简 CSV：支持引号包裹与 `""` 转义；有表头时识别英文/中文字段名。
  static List<UserWord> fromCsv(String text, {String source = 'CSV 导入'}) {
    final rows = _csvRows(text);
    if (rows.isEmpty) return [];
    var wordIdx = 0, transIdx = 1, phoneticIdx = -1;
    final head = rows.first.map((s) => s.trim().toLowerCase()).toList();
    final hasHeader = head.any((h) =>
        const ['word', 'en', 'english', '单词', '英文'].contains(h) ||
        const ['translation', 'zh', 'chinese', '中文', '释义'].contains(h));
    if (hasHeader) {
      wordIdx = _find(head, const ['word', 'en', 'english', '单词', '英文'], 0);
      transIdx =
          _find(head, const ['translation', 'zh', 'chinese', '中文', '释义'], 1);
      phoneticIdx = _find(head, const ['phonetic', '音标'], -1);
      rows.removeAt(0);
    }
    final out = <UserWord>[];
    for (final row in rows) {
      if (row.isEmpty) continue;
      String cell(int i) => i >= 0 && i < row.length ? row[i].trim() : '';
      final word = cell(wordIdx);
      if (word.isEmpty) continue;
      out.add(UserWord(
        word: word,
        translation: cell(transIdx),
        phonetic: phoneticIdx >= 0 ? cell(phoneticIdx) : '',
        source: source,
      ));
    }
    return out;
  }

  static int _find(List<String> head, List<String> keys, int fallback) {
    for (final k in keys) {
      final i = head.indexOf(k);
      if (i >= 0) return i;
    }
    return fallback;
  }

  static List<List<String>> _csvRows(String text) {
    final rows = <List<String>>[];
    var field = StringBuffer();
    final row = <String>[];
    var quoted = false;
    final s = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (quoted) {
        if (c == '"') {
          if (i + 1 < s.length && s[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            quoted = false;
          }
        } else {
          field.write(c);
        }
      } else if (c == '"') {
        quoted = true;
      } else if (c == ',') {
        row.add(field.toString());
        field.clear();
      } else if (c == '\n') {
        row.add(field.toString());
        field.clear();
        rows.add(List<String>.from(row));
        row.clear();
      } else {
        field.write(c);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows.where((r) => r.any((c) => c.trim().isNotEmpty)).toList();
  }

  /// 本 App 导出的 JSON，以及常见 `en/zh`、`word/translation` 词表。
  static List<UserWord> fromJson(String text, {String source = 'JSON 词表'}) {
    final decoded = jsonDecode(text);
    final List<dynamic> items;
    String name = source;
    if (decoded is Map<String, dynamic>) {
      final w = decoded['words'] ?? decoded['list'] ?? decoded['data'];
      if (w is! List) {
        throw const FormatException('JSON 缺少 words 数组');
      }
      items = w;
      if (decoded['name'] is String && (decoded['name'] as String).isNotEmpty) {
        name = decoded['name'] as String;
      }
    } else if (decoded is List) {
      items = decoded;
    } else {
      throw const FormatException('JSON 格式不支持');
    }
    final out = <UserWord>[];
    for (final item in items) {
      if (item is String) {
        if (item.trim().isNotEmpty) {
          out.add(UserWord(word: item.trim(), source: name));
        }
      } else if (item is Map<String, dynamic>) {
        final word =
            (item['word'] ?? item['en'] ?? item['english'] ?? item['单词'] ?? '')
                .toString()
                .trim();
        if (word.isEmpty) continue;
        out.add(UserWord(
          word: word,
          translation: (item['translation'] ??
                  item['zh'] ??
                  item['chinese'] ??
                  item['中文'] ??
                  item['释义'] ??
                  '')
              .toString(),
          phonetic: (item['phonetic'] ?? item['音标'] ?? '').toString(),
          source: name,
        ));
      }
    }
    return out;
  }

  /// 按扩展名选择解析方式。xlsx/docx 暂不支持，提示用户另存为 CSV/TXT。
  static List<UserWord> fromFile(String name, String content) {
    final ext = name.split('.').last.toLowerCase();
    switch (ext) {
      case 'txt':
      case 'md':
        return fromWordsText(content, source: name);
      case 'csv':
        return fromCsv(content, source: name);
      case 'json':
        return fromJson(content, source: name);
      case 'xlsx':
      case 'xls':
      case 'docx':
        throw UnsupportedError('暂不支持 $ext，请在电脑上另存为 CSV UTF-8 或 TXT 后导入');
      default:
        throw UnsupportedError('不支持的文件类型：.$ext（支持 txt / csv / json）');
    }
  }

  /// 导出为本 App 可再导入的 JSON。
  static String exportJson(Iterable<UserWord> words,
      {String name = '晓寒词典-我的词表'}) {
    final data = {
      'format': 'xiaohan-wordlist-v1',
      'name': name,
      'words': words
          .map((w) => {
                'word': w.word,
                'phonetic': w.phonetic,
                'translation': w.translation,
              })
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }
}
