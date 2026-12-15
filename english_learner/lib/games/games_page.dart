import 'package:flutter/material.dart';
import '../models.dart';
import 'fighter.dart';
import 'frog.dart';
import 'game_common.dart';
import 'mole.dart';
import 'tetris.dart';

class GamesPage extends StatefulWidget {
  const GamesPage({super.key});
  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  String _level = 'primary';

  Future<void> _start(Widget Function(GamePool) builder) async {
    final pool = await GamePool.load(_level);
    if (!mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => builder(pool)));
  }

  Widget _card(String emoji, String name, String desc, Widget Function(GamePool) b) => Card(
        child: ListTile(
          leading: Text(emoji, style: const TextStyle(fontSize: 34)),
          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(desc),
          trailing: const Icon(Icons.play_arrow),
          onTap: () => _start(b),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('单词游戏')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            const Text('选择词库：'),
            DropdownButton<String>(
              value: _level,
              items: [
                for (final l in levels) DropdownMenuItem(value: l.key, child: Text(l.label)),
              ],
              onChanged: (v) => setState(() => _level = v ?? _level),
            ),
          ]),
          _card('✈️', '雷霆战机', '看中文，拖动战机击落写着正确单词的敌机', (p) => FighterGame(pool: p)),
          _card('🐸', '青蛙过河', '选对单词，青蛙跳一步，连跳 10 步过河', (p) => FrogGame(pool: p)),
          _card('🧱', '单词俄罗斯方块', '消行后答题，答对加分，答错升起方块行', (p) => TetrisGame(pool: p)),
          _card('🐹', '大地鼠', '看中文，点击举着正确单词的地鼠', (p) => MoleGame(pool: p)),
        ]),
      );
}
