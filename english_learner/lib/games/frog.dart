import 'package:flutter/material.dart';
import '../models.dart';
import '../pronounceable_text.dart';
import '../tts.dart';
import 'game_common.dart';

/// 青蛙过河：每排荷叶只有一个是正确单词，点对才能跳过去。
class FrogGame extends StatefulWidget {
  final GamePool pool;
  const FrogGame({super.key, required this.pool});
  @override
  State<FrogGame> createState() => _FrogGameState();
}

class _FrogGameState extends State<FrogGame> {
  static const rows = 10;
  late List<Question> _qs;
  late List<int> _chosen;
  final _wrong = <int>{};
  int _row = 0, _health = gameHealthMax, _score = 0, _frogCol = 1;
  bool _over = false;
  String _hint = '';

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _qs = List.generate(rows, (_) => widget.pool.question(3));
    _chosen = List.filled(rows, -1);
    _wrong.clear();
    _row = 0;
    _health = gameHealthMax;
    _score = 0;
    _frogCol = 1;
    _over = false;
    _hint = '';
  }

  void _showHint() {
    if (_over || _row >= rows) return;
    setState(() => _hint = hintText(_qs[_row]));
    Speaker.speak(_qs[_row].answer.word);
  }

  void _tap(int j) {
    if (_over || _row >= rows) return;
    final q = _qs[_row];
    final Word w = q.options[j];
    if (w.word == q.answer.word) {
      Speaker.speak(w.word);
      setState(() {
        _chosen[_row] = j;
        _frogCol = j;
        _score += 10;
        _row++;
        _wrong.clear();
        _hint = '';
      });
      if (_row >= rows) {
        _over = true;
        showGameOver(context,
            title: '成功过河！',
            summary: '本局得分：$_score',
            shareText: '我在「青蛙过河」本局拿到 $_score 分，成功过河！',
            onRestart: () => setState(_reset));
      }
    } else {
      setState(() {
        _wrong.add(j);
        _health -= gameWrongDamage;
      });
      playWrong();
      if (_health <= 0) {
        _over = true;
        showGameOver(context,
            title: '青蛙掉进水里了',
            summary: '本局得分：$_score',
            shareText: '我在「青蛙过河」本局拿到 $_score 分。',
            onRestart: () => setState(_reset));
      }
    }
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
        title: '青蛙过河',
        actions: [
          IconButton(
            icon: const Icon(Icons.lightbulb_outline),
            tooltip: '无限提示',
            onPressed: _showHint,
          ),
        ],
        body: Column(children: [
          _Hud(
              score: _score,
              health: _health,
              max: gameHealthMax,
              prompt: _row < rows
                  ? '跳到：${_qs[_row].answer.firstMeaning}'
                  : '成功过河！',
              hint: _hint),
          Expanded(
            child: LayoutBuilder(builder: (context, cons) {
              const bankH = 60.0;
              final h = cons.maxHeight, laneW = cons.maxWidth / 3;
              final rowH = (h - bankH) / rows;
              final frogTop = _row == 0
                  ? h - bankH + 10
                  : (rows - _row) * rowH + rowH / 2 - 18;
              return Stack(children: [
                Positioned.fill(
                    child: Container(color: const Color(0xFF4FC3F7))),
                Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: bankH,
                    child: Container(color: const Color(0xFF8D6E63))),
                for (var i = 0; i < rows; i++)
                  for (var j = 0; j < 3; j++)
                    Positioned(
                      left: laneW * j + 8,
                      top: (rows - 1 - i) * rowH + 5,
                      width: laneW - 16,
                      height: rowH - 10,
                      child: GestureDetector(
                        onTap: i == _row ? () => _tap(j) : null,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: (i == _row && _wrong.contains(j))
                                ? Colors.red.shade300
                                : (i == _row
                                    ? Colors.lightGreen
                                    : Colors.green.shade400),
                            borderRadius: BorderRadius.circular(rowH),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PronounceableText(
                                (i == _row || (i < _row && _chosen[i] == j))
                                    ? _qs[i].options[j].word
                                    : '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 16),
                                dense: true,
                              ),
                              if (i == _row || (i < _row && _chosen[i] == j))
                                WordPhonetic(_qs[i].options[j],
                                    color: Colors.green.shade900),
                            ],
                          ),
                        ),
                      ),
                    ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  left: laneW * _frogCol + laneW / 2 - 18,
                  top: frogTop,
                  child: const IgnorePointer(
                      child: Text('🐸', style: TextStyle(fontSize: 32))),
                ),
              ]);
            }),
          ),
        ]),
      );
}

class _Hud extends StatelessWidget {
  final int score;
  final int health;
  final int max;
  final String prompt;
  final String hint;
  const _Hud({
    required this.score,
    required this.health,
    required this.max,
    required this.prompt,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Theme.of(context).colorScheme.primaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(children: [
          Row(children: [
            Text('得分 $score',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 6),
          GameHealthBar(health: health, max: max),
          const SizedBox(height: 6),
          PronounceableText(prompt,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (hint.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: PronounceableText(hint,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, color: Colors.brown)),
            ),
        ]),
      );
}
