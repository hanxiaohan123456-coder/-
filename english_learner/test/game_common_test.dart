import 'package:english_learner/games/game_common.dart';
import 'package:english_learner/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('无限提示包含答案单词、音标与释义', () {
    final answer = Word(
      word: 'apple',
      phonetic: 'ˈæpl',
      translation: '苹果\n苹果树',
    );
    final q = Question(answer, [answer]);
    expect(hintText(q), contains('apple'));
    expect(hintText(q), contains('/ˈæpl/'));
    expect(hintText(q), contains('苹果'));
  });

  test('无音标时提示仍可用', () {
    final answer = Word(word: 'book', translation: '书');
    final text = hintText(Question(answer, [answer]));
    expect(text, contains('book'));
    expect(text, contains('书'));
    expect(text, isNot(contains('/')));
  });

  test('每局扣血固定为 1', () {
    expect(gameWrongDamage, 1);
  });
}
