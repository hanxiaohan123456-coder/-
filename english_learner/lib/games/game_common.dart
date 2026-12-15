import 'dart:math';
import 'package:flutter/material.dart';
import '../db.dart';
import '../models.dart';

/// 一道选择题：正确答案 + 干扰项（已打乱）
class Question {
  final Word answer;
  final List<Word> options;
  Question(this.answer, this.options);
}

/// 游戏用的词池，所有游戏共用
class GamePool {
  final List<Word> words;
  final _rnd = Random();
  GamePool(this.words);

  static Future<GamePool> load(String level) async {
    var w = await AppDb.randomWords(level, 300);
    if (w.length < 6) w = await AppDb.randomWords('', 300); // 词太少就用全部词库
    return GamePool(w);
  }

  /// 直接用指定词表开局（教材单元）。
  static Future<GamePool> fromNames(List<String> names) async {
    var w = await AppDb.wordsByNames(names);
    if (w.length < 6) w = await AppDb.randomWords('', 300); // 词太少就用全部词库兜底
    return GamePool(w);
  }

  Question question(int options) {
    final answer = words[_rnd.nextInt(words.length)];
    final others = words
        .where((w) =>
            w.word != answer.word && w.firstMeaning != answer.firstMeaning)
        .toList()
      ..shuffle(_rnd);
    final opts = [answer, ...others.take(options - 1)]..shuffle(_rnd);
    return Question(answer, opts);
  }
}

Future<void> showGameOver(
  BuildContext context, {
  required String title,
  required String summary,
  required VoidCallback onRestart,
}) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(summary),
      actions: [
        TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('退出')),
        FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              onRestart();
            },
            child: const Text('再来一局')),
      ],
    ),
  );
}
