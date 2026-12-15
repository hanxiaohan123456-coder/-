import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'dart:math';
import '../models.dart';
import '../pronounceable_text.dart';
import '../tts.dart';
import 'game_common.dart';

class _Enemy {
  final Word word;
  final bool correct;
  final double x; // 0..1
  double y;
  _Enemy(this.word, this.correct, this.x, this.y);
}

/// 雷霆战机：看中文，左右拖动战机，击落写着正确英文的敌机
class FighterGame extends StatefulWidget {
  final GamePool pool;
  const FighterGame({super.key, required this.pool});
  @override
  State<FighterGame> createState() => _FighterGameState();
}

class _FighterGameState extends State<FighterGame>
    with SingleTickerProviderStateMixin {
  static const _white =
      TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  Size _size = Size.zero;
  double _px = 0.5, _fireCd = 0;
  final _bullets = <Offset>[]; // dx: 0..1, dy: 像素
  final _enemies = <_Enemy>[];
  late Question _q;
  int _score = 0, _lives = 3;
  bool _over = false;
  String _flash = '';

  @override
  void initState() {
    super.initState();
    _newWave();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _newWave() {
    _q = widget.pool.question(3);
    _bullets.clear();
    _enemies.clear();
    const xs = [0.2, 0.5, 0.8];
    for (var i = 0; i < _q.options.length; i++) {
      _enemies.add(_Enemy(
          _q.options[i], _q.options[i].word == _q.answer.word, xs[i], 70));
    }
  }

  void _restart() {
    setState(() {
      _score = 0;
      _lives = 3;
      _over = false;
      _flash = '';
      _newWave();
    });
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = t;
    if (_over || _size.isEmpty) return;
    final w = _size.width, h = _size.height;

    _fireCd -= dt;
    if (_fireCd <= 0) {
      _fireCd = 0.3;
      _bullets.add(Offset(_px, h - 90));
    }
    for (var i = 0; i < _bullets.length; i++) {
      _bullets[i] = Offset(_bullets[i].dx, _bullets[i].dy - 520 * dt);
    }
    _bullets.removeWhere((b) => b.dy < -20);

    final sp = min(55 + _score * 4.0, 150.0);
    for (final e in _enemies) {
      e.y += sp * dt;
    }

    // 碰撞检测
    final used = <Offset>[];
    for (final e in List.of(_enemies)) {
      final ex = e.x * w;
      for (final b in _bullets) {
        if (used.contains(b)) continue;
        if ((b.dx * w - ex).abs() < 48 && (b.dy - e.y).abs() < 22) {
          used.add(b);
          if (e.correct) {
            _score++;
            _flash = '✔ ${e.word.word}';
            Speaker.speak(e.word.word);
            _newWave();
          } else {
            _enemies.remove(e);
            _lives--;
            _flash = '✘ ${e.word.word} 不是答案';
          }
          break;
        }
      }
    }
    _bullets.removeWhere(used.contains);

    // 敌机落到底部
    final bottom = h - 60;
    if (_enemies.any((e) => e.correct && e.y > bottom)) {
      _lives--;
      _flash = '答案是 ${_q.answer.word}';
      _newWave();
    } else {
      _enemies.removeWhere((e) => !e.correct && e.y > bottom);
    }

    setState(() {});
    if (_lives <= 0) _end();
  }

  void _end() {
    _over = true;
    _ticker.stop();
    showGameOver(context,
        title: '游戏结束', summary: '击落 $_score 个正确单词', onRestart: _restart);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('雷霆战机')),
      body: LayoutBuilder(builder: (context, cons) {
        _size = Size(cons.maxWidth, cons.maxHeight);
        final w = cons.maxWidth, h = cons.maxHeight;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) =>
              setState(() => _px = (_px + d.delta.dx / w).clamp(0.05, 0.95)),
          child: Container(
            color: const Color(0xFF0B1033),
            child: Stack(children: [
              Positioned(
                  top: 8,
                  left: 12,
                  right: 12,
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('得分 $_score', style: _white),
                        Text('❤️' * _lives),
                      ])),
              Positioned(
                  top: 34,
                  left: 0,
                  right: 0,
                  child: Center(
                      child: Text(_q.answer.firstMeaning,
                          style: const TextStyle(
                              color: Colors.amber,
                              fontSize: 24,
                              fontWeight: FontWeight.bold)))),
              for (final e in _enemies)
                Positioned(
                    left: e.x * w - 45,
                    top: e.y,
                    width: 90,
                    height: 36,
                    child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: const Color(0xFFB71C1C),
                            borderRadius: BorderRadius.circular(8)),
                        child: FittedBox(
                            child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: PronounceableText(
                                  e.word.word,
                                  style: _white,
                                  dense: true,
                                ))))),
              for (final b in _bullets)
                Positioned(
                    left: b.dx * w - 2,
                    top: b.dy,
                    child: Container(
                        width: 4, height: 14, color: Colors.yellowAccent)),
              Positioned(
                  left: _px * w - 22,
                  top: h - 80,
                  child: const Text('✈️', style: TextStyle(fontSize: 40))),
              if (_flash.isNotEmpty)
                Positioned(
                    bottom: 6,
                    left: 0,
                    right: 0,
                    child: Center(
                        child: PronounceableText(_flash,
                            style: const TextStyle(color: Colors.white70)))),
            ]),
          ),
        );
      }),
    );
  }
}
