import 'dart:math';
import 'package:flutter/material.dart';
import '../app_settings.dart';
import '../db.dart';
import '../game_audio.dart';
import '../models.dart';
import '../share_service.dart';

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

/// 本局血条上限（10 / 50 / 100，设置里三档可调，所有游戏共用）。
int get gameHealthMax => AppSettings.instance.gameHealth;
int get gameWrongDamage => 1;

/// 带血条数值的游戏 Scaffold：透明背景 + 延展到状态栏后面 + 全屏铺底，
/// 顶部状态栏由透明叠加铺满背景，不留白边。
class GameScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  const GameScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        extendBody: true,
        appBar: AppBar(
          title: Text(title),
          backgroundColor: Colors.white.withValues(alpha: 0.72),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          actions: actions,
        ),
        body: body,
        floatingActionButton: floatingActionButton,
      );
}

/// 血条：显示 当前/上限 与进度，选错扣血。
class GameHealthBar extends StatelessWidget {
  final int health;
  final int max;
  const GameHealthBar({super.key, required this.health, required this.max});

  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.favorite, color: Colors.red, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: max <= 0 ? 0 : (health / max).clamp(0.0, 1.0),
              minHeight: 10,
              color: Colors.red.shade400,
              backgroundColor: Colors.red.shade100,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$health/$max',
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700)),
      ]);
}

/// 单词音标（有则显示）。所有游戏共用，统一 /.../ 格式。
class WordPhonetic extends StatelessWidget {
  final Word word;
  final Color color;
  const WordPhonetic(
    this.word, {
    super.key,
    this.color = Colors.grey,
  });

  @override
  Widget build(BuildContext context) {
    if (word.phonetic.trim().isEmpty) return const SizedBox.shrink();
    return Text(
      '/${word.phonetic.trim()}/',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: color, fontSize: 12),
    );
  }
}

/// 无限提示文案：直接给出答案单词、音标与释义。不限次数。
String hintText(Question q) =>
    '提示：${q.answer.word} '
    '${q.answer.phonetic.trim().isEmpty ? '' : '/${q.answer.phonetic.trim()}/'}'
    ' = ${q.answer.firstMeaning}';

/// 统一的选错反馈（音效 + 震动式提示由各游戏自行展示文案）。
void playWrong() => GameAudio.playWrong();

Future<void> showGameOver(
  BuildContext context, {
  required String title,
  required String summary,
  required VoidCallback onRestart,
  String? shareText,
}) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(summary),
      actions: [
        if (shareText != null)
          TextButton.icon(
            icon: const Icon(Icons.share),
            label: const Text('分享成绩'),
            onPressed: () {
              Navigator.pop(ctx);
              showShareSheet(context, text: shareText);
            },
          ),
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
