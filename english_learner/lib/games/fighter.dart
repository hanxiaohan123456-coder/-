import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'dart:math';
import '../app_settings.dart';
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

/// 雷霆战机：看中文，输入正确英文单词后战机启动并发射子弹，
/// 左右拖动战机击落写着正确单词的敌机。输入为空或错误时战机不启动、不发射。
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
  final _controller = TextEditingController();
  Duration _last = Duration.zero;
  Size _size = Size.zero;
  double _px = 0.5, _fireCd = 0;
  final _bullets = <Offset>[]; // dx: 0..1, dy: 像素
  final _enemies = <_Enemy>[];
  late Question _q;
  int _score = 0, _health = gameHealthMax;
  bool _over = false, _unlocked = false;
  String _hint = '';

  @override
  void initState() {
    super.initState();
    _newWave();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _newWave() {
    _q = widget.pool.question(3);
    _bullets.clear();
    _enemies.clear();
    _hint = '';
    _unlocked = false;
    _controller.clear();
    const xs = [0.2, 0.5, 0.8];
    for (var i = 0; i < _q.options.length; i++) {
      _enemies.add(_Enemy(
          _q.options[i], _q.options[i].word == _q.answer.word, xs[i], 70));
    }
  }

  void _checkInput(String value) {
    final typed = value.trim().toLowerCase();
    final expected = _q.answer.word.trim().toLowerCase();
    final unlocked = typed.isNotEmpty && typed == expected;
    if (unlocked == _unlocked) return;
    setState(() => _unlocked = unlocked);
  }

  void _showHint() {
    if (_over) return;
    setState(() => _hint = hintText(_q));
    Speaker.speak(_q.answer.word);
  }

  void _restart() {
    _newWave();
    setState(() {
      _score = 0;
      _health = gameHealthMax;
      _over = false;
    });
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = t;
    if (_over || _size.isEmpty) return;
    final w = _size.width, h = _size.height;
    final settings = AppSettings.instance;

    // 只有输入正确单词解锁后，战机才发射子弹。
    if (_unlocked) {
      _fireCd -= dt;
      if (_fireCd <= 0) {
        _fireCd = 0.3;
        _bullets.add(Offset(_px, h - 90));
      }
    }
    final bulletSpeed = 520.0 * settings.fighterBulletSpeed;
    for (var i = 0; i < _bullets.length; i++) {
      _bullets[i] = Offset(_bullets[i].dx, _bullets[i].dy - bulletSpeed * dt);
    }
    _bullets.removeWhere((b) => b.dy < -20);

    final sp = min(55 + _score * 4.0, 150.0) * settings.fighterEnemySpeed;
    for (final e in _enemies) {
      e.y += sp * dt;
    }

    // 碰撞检测
    final used = <Offset>[];
    for (final e in List.of(_enemies)) {
      final ex = e.x * w;
      for (final b in _bullets) {
        if (used.contains(b)) continue;
        if ((b.dx * w - ex).abs() < 55 && (b.dy - e.y).abs() < 26) {
          used.add(b);
          if (e.correct) {
            _score++;
            Speaker.speak(e.word.word);
            _newWave();
          } else {
            _enemies.remove(e);
            _health -= gameWrongDamage;
            _flashWrong('✘ ${e.word.word} 不是答案');
          }
          break;
        }
      }
    }
    _bullets.removeWhere(used.contains);

    // 敌机落到底部
    final bottom = h - 60;
    if (_enemies.any((e) => e.correct && e.y > bottom)) {
      _health -= gameWrongDamage;
      _flashWrong('答案是 ${_q.answer.word}');
      _newWave();
    } else {
      _enemies.removeWhere((e) => !e.correct && e.y > bottom);
    }

    setState(() {});
    if (_health <= 0) _end();
  }

  void _flashWrong(String message) {
    playWrong();
    // 短时显示错误提示，由下一次 setState 刷新。
    _hint = message;
  }

  void _end() {
    _over = true;
    _ticker.stop();
    showGameOver(context,
        title: '本局结束',
        summary: '本局击落 $_score 个正确单词',
        shareText: '我在「雷霆战机」本局击落 $_score 个正确单词！',
        onRestart: _restart);
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
        title: '雷霆战机',
        actions: [
          IconButton(
            icon: const Icon(Icons.lightbulb_outline),
            tooltip: '无限提示',
            onPressed: _showHint,
          ),
        ],
        body: Column(children: [
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.primaryContainer,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(children: [
              Text(
                _q.answer.firstMeaning,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.amber),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _controller,
                enabled: !_over,
                onChanged: _checkInput,
                textInputAction: TextInputAction.go,
                decoration: InputDecoration(
                  hintText: '输入正确单词解锁战机',
                  prefixIcon: const Icon(Icons.keyboard),
                  suffixIcon: _unlocked
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : null,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_hint.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: PronounceableText(
                    _hint,
                    style: const TextStyle(fontSize: 12, color: Colors.brown),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              const SizedBox(height: 8),
              GameHealthBar(health: _health, max: gameHealthMax),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, cons) {
              _size = Size(cons.maxWidth, cons.maxHeight);
              final w = cons.maxWidth, h = cons.maxHeight;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) {
                  if (!_unlocked || _over) return;
                  final speed = AppSettings.instance.fighterPlaneSpeed;
                  setState(() => _px =
                      (_px + d.delta.dx / w * speed).clamp(0.05, 0.95));
                },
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
                              Text(_unlocked ? '已解锁' : '未解锁',
                                  style: TextStyle(
                                      color: _unlocked
                                          ? Colors.lightGreenAccent
                                          : Colors.orangeAccent)),
                            ])),
                    for (final e in _enemies)
                      Positioned(
                          left: e.x * w - 55,
                          top: e.y,
                          width: 110,
                          height: 54,
                          child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  color: const Color(0xFFB71C1C),
                                  borderRadius: BorderRadius.circular(8)),
                              child: FittedBox(
                                  child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          PronounceableText(
                                            e.word.word,
                                            style: _white,
                                            dense: true,
                                          ),
                                          WordPhonetic(e.word,
                                              color: Colors.white70),
                                        ],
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
                        child: _unlocked
                            ? const Text('✈️',
                                style: TextStyle(fontSize: 40))
                            : const Text('🔒',
                                style: TextStyle(fontSize: 36))),
                    if (!_unlocked && !_over)
                      Positioned(
                        bottom: 8,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Text(
                            '输入正确单词后战机启动并发射子弹',
                            style: TextStyle(
                                color: Colors.amber.shade200, fontSize: 13),
                          ),
                        ),
                      ),
                  ]),
                ),
              );
            }),
          ),
        ]),
      );
}
