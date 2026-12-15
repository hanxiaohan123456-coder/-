import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models.dart';
import '../pronounceable_text.dart';
import '../tts.dart';
import 'game_common.dart';

/// 打地鼠：看中文，点击举着正确英文单词的地鼠。
class MoleGame extends StatefulWidget {
  final GamePool pool;
  const MoleGame({super.key, required this.pool});
  @override
  State<MoleGame> createState() => _MoleGameState();
}

class _MoleGameState extends State<MoleGame> {
  final _rnd = Random();
  Timer? _timer;
  late Question _q;
  Map<int, Word> _moles = {};
  double _left = 0, _total = 1, _pause = 0.4;
  int _score = 0, _health = gameHealthMax;
  bool _over = false;
  String _flash = '', _hint = '';

  @override
  void initState() {
    super.initState();
    _q = widget.pool.question(3);
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _restart() {
    setState(() {
      _score = 0;
      _health = gameHealthMax;
      _over = false;
      _moles = {};
      _pause = 0.4;
      _flash = '';
      _hint = '';
    });
  }

  void _newRound() {
    _q = widget.pool.question(3);
    _hint = '';
    final idx = List.generate(9, (i) => i)..shuffle(_rnd);
    _moles = {
      for (var i = 0; i < _q.options.length; i++) idx[i]: _q.options[i]
    };
    _total = max(1.3, 3.0 - _score * 0.08);
    _left = _total;
  }

  void _showHint() {
    if (_over) return;
    setState(() => _hint = hintText(_q));
    Speaker.speak(_q.answer.word);
  }

  void _tick() {
    if (_over) return;
    setState(() {
      if (_moles.isEmpty) {
        _pause -= 0.1;
        if (_pause <= 0) _newRound();
        return;
      }
      _left -= 0.1;
      if (_left <= 0) {
        _flash = '时间到！答案：${_q.answer.word}';
        _health -= gameWrongDamage;
        _moles = {};
        _pause = 0.8;
        playWrong();
      }
    });
    _checkEnd();
  }

  void _tap(int i) {
    final w = _moles[i];
    if (w == null || _over) return;
    setState(() {
      if (w.word == _q.answer.word) {
        _score++;
        _flash = '✔ ${w.word}';
        Speaker.speak(w.word);
        _moles = {};
        _pause = 0.4;
      } else {
        _health -= gameWrongDamage;
        _flash = '✘ ${w.word} 不对';
        _moles.remove(i);
        playWrong();
      }
    });
    _checkEnd();
  }

  void _checkEnd() {
    if (_health <= 0 && !_over) {
      _over = true;
      showGameOver(context,
          title: '本局结束',
          summary: '本局打中 $_score 只正确的地鼠',
          shareText: '我在「打地鼠」本局打中 $_score 只正确的地鼠！',
          onRestart: _restart);
    }
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
        title: '打地鼠',
        actions: [
          IconButton(
            icon: const Icon(Icons.lightbulb_outline),
            tooltip: '无限提示',
            onPressed: _showHint,
          ),
        ],
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Row(children: [
              Text('得分 $_score', style: const TextStyle(fontSize: 16)),
            ]),
            const SizedBox(height: 6),
            GameHealthBar(health: _health, max: gameHealthMax),
            const SizedBox(height: 10),
            PronounceableText(_q.answer.firstMeaning,
                style: const TextStyle(
                    fontSize: 30, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: _moles.isEmpty ? 0 : (_left / _total).clamp(0.0, 1.0)),
            const SizedBox(height: 4),
            SizedBox(
              height: 28,
              child: PronounceableText(
                _hint.isEmpty ? _flash : _hint,
                style: TextStyle(
                    color: _hint.isEmpty ? Colors.grey : Colors.amber.shade800),
                dense: true,
              ),
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: [
                  for (var i = 0; i < 9; i++)
                    GestureDetector(
                      onTap: () => _tap(i),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _moles.containsKey(i)
                              ? const Color(0xFF8D6E63)
                              : const Color(0xFF4E342E),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: _moles.containsKey(i)
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                    const Text('🐹',
                                        style: TextStyle(fontSize: 34)),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6),
                                      child: FittedBox(
                                          child: PronounceableText(
                                              _moles[i]!.word,
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w600),
                                              dense: true)),
                                    ),
                                    WordPhonetic(_moles[i]!,
                                        color: Colors.white70),
                                  ])
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ),
      );
}
