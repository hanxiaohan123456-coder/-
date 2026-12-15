import 'package:english_learner/importers.dart';
import 'package:english_learner/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('手动输入 / 文本解析', () {
    test('支持纯单词、逗号与制表符分隔', () {
      final w = Importers.fromWordsText('# 注释\napple\nbook,书\ndog,狗,附加\ngo\t去');
      expect(w.length, 4);
      expect(w[0].word, 'apple');
      expect(w[0].translation, isEmpty);
      expect(w[1].word, 'book');
      expect(w[1].translation, '书');
      expect(w[2].translation, '狗 附加');
      expect(w[3].translation, '去');
    });
  });

  group('CSV 解析', () {
    test('识别中英文表头', () {
      final w = Importers.fromCsv(
          'word,translation,phonetic\napple,苹果,/ˈæpl/\nbook,书,/bʊk/');
      expect(w.length, 2);
      expect(w.first.word, 'apple');
      expect(w.first.translation, '苹果');
      expect(w.first.phonetic, '/ˈæpl/');
    });

    test('支持引号内的逗号与转义', () {
      final w = Importers.fromCsv('en,zh\n"fly","飞，飞行"\n"say","说 "" hello"');
      expect(w.length, 2);
      expect(w[0].translation, '飞，飞行');
      expect(w[1].translation, '说 " hello');
    });

    test('无表头时取前两列', () {
      final w = Importers.fromCsv('apple,苹果\nbook,书');
      expect(w.map((e) => e.word), ['apple', 'book']);
      expect(w[0].translation, '苹果');
    });
  });

  group('JSON 词表', () {
    test('支持 App 导出格式与 en/zh 字段', () {
      final json = '{"format":"xiaohan-wordlist-v1","name":"我的表","words":['
          '{"word":"apple","translation":"苹果"},'
          '{"en":"book","zh":"书"},'
          '"cat"]}';
      final w = Importers.fromJson(json);
      expect(w.length, 3);
      expect(w[0].source, '我的表');
      expect(w[0].translation, '苹果');
      expect(w[1].word, 'book');
      expect(w[1].translation, '书');
      expect(w[2].word, 'cat');
    });

    test('支持顶层数组', () {
      final w = Importers.fromJson('[{"en":"dog","zh":"狗"},"fish"]');
      expect(w.length, 2);
      expect(w[1].word, 'fish');
    });

    test('导出后能再导入（往返一致）', () {
      final original = [
        const UserWord(word: 'apple', translation: '苹果', phonetic: 'ˈæpl'),
        const UserWord(word: 'book', translation: '书'),
      ];
      final again = Importers.fromJson(Importers.exportJson(original));
      expect(again.map((e) => e.word), ['apple', 'book']);
      expect(again.first.translation, '苹果');
      expect(again.first.phonetic, 'ˈæpl');
    });
  });

  test('不支持的格式给出可读提示', () {
    expect(() => Importers.fromFile('a.xlsx', ''),
        throwsA(isA<UnsupportedError>()));
    expect(() => Importers.fromFile('a.csv', 'a,1'), returnsNormally);
  });
}
