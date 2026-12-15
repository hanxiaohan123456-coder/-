import 'package:english_learner/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Word model', () {
    test('firstMeaning returns only the first translation line', () {
      final word = Word(
        word: 'apple',
        translation: 'n. 苹果\n公司',
        phonetic: 'ˈæpl',
        tags: 'primary',
      );
      expect(word.word, 'apple');
      expect(word.firstMeaning, 'n. 苹果');
    });

    test('fromMap tolerates missing optional columns', () {
      final word = Word.fromMap({'word': 'book'});
      expect(word.phonetic, isEmpty);
      expect(word.translation, isEmpty);
      expect(word.definition, isEmpty);
      expect(word.tags, isEmpty);
      expect(word.exchange, isEmpty);
    });
  });

  group('formatExchange', () {
    test('formats known inflection codes', () {
      expect(
        formatExchange('p:went/d:gone/i:going/3:goes'),
        '过去式: went   过去分词: gone   现在分词: going   第三人称单数: goes',
      );
    });

    test('ignores unknown codes and malformed entries', () {
      expect(formatExchange('x:unknown/s:books/garbage'), '复数: books');
      expect(formatExchange(''), isEmpty);
    });
  });

  test('level catalogue contains the eight supplied sections', () {
    expect(levels.map((level) => level.key), [
      'primary',
      'zk',
      'gk',
      'cet4',
      'cet6',
      'ky',
      'toefl',
      'ielts',
    ]);
  });
}
