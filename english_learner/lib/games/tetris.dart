import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../pronounceable_text.dart';
import '../tts.dart';
import 'game_common.dart';

/// 俄罗斯方块单词版：经典玩法，消行后要答一道单词题。
/// 答对：额外加分；答错：底部多出一行垃圾行并扣血。血量耗尽本局结束。
class TetrisGame extends StatefulWidget {
  final GamePool pool;
  const TetrisGame({super.key, required this.pool});
  @override
  State<TetrisGame> createState() => _TetrisGameState();
}

const _cols = 10, _rows = 18;

// 每个方块：相对枢轴的 [行偏移, 列偏移]
const _shapes = <List<List<int>>>[
  [
    [0, -1],
    [0, 0],
    [0, 1],
    [0, 2]
  ], // I
  [
    [0, 0],
    [0, 1],
    [1, 0],
    [1, 1]
  ], // O
  [
    [0, -1],
    [0, 0],
    [0, 1],
    [1, 0]
  ], // T
  [
    [0, -1],
    [0, 0],
    [0, 1],
    [1, 1]
  ], // J
  [
    [0, -1],
    [0, 0],
    [0, 1],
    [1, -1]
  ], // L
  [
    [0, 0],
    [0, 1],
    [1, -1],
    [1, 0]
  ], // S
  [
    [0, -1],
    [0, 0],
    [1, 0],
    [1, 1]
  ], // Z
];

const _colors = <Color>[
  Colors.transparent,
  Colors.cyan,
  Colors.yellow,
  Colors.purple,
  Colors.blue,
  Colors.orange,
  Colors.green,
  Colors.red,
  Color(0xFF9E9E9E),
];

class _TetrisGameState extends State<TetrisGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late List<List<int>> _board;
  List<List<int>> _cells = [];
  int _shape = 0, _pr = 0, _pc = 4, _score = 0, _lines = 0;
  int _health = gameHealthMax;
  double _acc = 0;
  bool _paused = false, _over = false;
  final _rnd = Random();

  @override
  void initState() {
    super.initState();
    _reset();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _reset() {
    _board = List.generate(_rows, (_) => List.filled(_cols, 0));
    _score = 0;
    _lines = 0;
    _health = gameHealthMax;
    _acc = 0;
    _paused = false;
    _over = false;
    _spawn();
  }

  bool _fits(List<List<int>> cells, int r, int c) {
    for (final p in cells) {
      final rr = r + p[0], cc = c + p[1];
      if (cc < 0 || cc >= _cols || rr >= _rows) return false;
      if (rr >= 0 && _board[rr][cc] != 0) return false;
    }
    return true;
  }

  void _spawn() {
    _shape = _rnd.nextInt(7);
    _cells = _shapes[_shape].map((e) => List<int>.of(e)).toList();
    _pr = 0;
    _pc = 4;
    if (!_fits(_cells, _pr, _pc)) _gameOver();
  }

  void _gameOver() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    showGameOver(context,
        title: '本局结束',
        summary: '本局得分：$_score',
        shareText: '我在「单词俄罗斯方块」本局拿到 $_score 分！', onRestart: () {
      setState(_reset);
      _last = Duration.zero;
      _ticker.start();
    });
  }

  void _tick(Duration e) {
    final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _last = e;
    if (_paused || _over) return;
    _acc += dt;
    final interval = max(0.12, 0.7 - _lines * 0.02);
    if (_acc >= interval) {
      _acc = 0;
      _step();
    }
  }

  void _step() {
    if (_over || _paused) return;
    if (_fits(_cells, _pr + 1, _pc)) {
      setState(() => _pr++);
    } else {
      _lock();
    }
  }

  void _move(int dc) {
    if (_over || _paused) return;
    if (_fits(_cells, _pr, _pc + dc)) setState(() => _pc += dc);
  }

  void _rotate() {
    if (_over || _paused || _shape == 1) return;
    final rot = _cells.map((p) => [p[1], -p[0]]).toList();
    for (final k in [0, -1, 1, -2, 2]) {
      if (_fits(rot, _pr, _pc + k)) {
        setState(() {
          _cells = rot;
          _pc += k;
        });
        return;
      }
    }
  }

  void _hardDrop() {
    if (_over || _paused) return;
    while (_fits(_cells, _pr + 1, _pc)) {
      _pr++;
    }
    _lock();
  }

  Future<void> _lock() async {
    for (final p in _cells) {
      final r = _pr + p[0], c = _pc + p[1];
      if (r >= 0) _board[r][c] = _shape + 1;
    }
    var cleared = 0;
    for (var r = _rows - 1; r >= 0;) {
      if (_board[r].every((v) => v != 0)) {
        _board.removeAt(r);
        _board.insert(0, List.filled(_cols, 0));
        cleared++;
      } else {
        r--;
      }
    }
    _score += const [0, 10, 30, 60, 100][cleared];
    _lines += cleared;
    if (cleared > 0) {
      _paused = true;
      setState(() {});
      await _quiz(cleared);
      _paused = false;
    }
    if (!_over) _spawn();
    if (mounted) setState(() {});
  }

  Future<void> _quiz(int lines) async {
    final q = widget.pool.question(4);
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        var showHint = false;
        return StatefulBuilder(builder: (dctx, setDialogState) {
          return AlertDialog(
            title: Text('消除 $lines 行！答题有奖励'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              PronounceableText(
                q.answer.firstMeaning,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              if (showHint) ...[
                const SizedBox(height: 8),
                PronounceableText(hintText(q),
                    style: const TextStyle(
                        fontSize: 13, color: Colors.brown)),
              ],
              const SizedBox(height: 12),
              for (final w in q.options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                        onPressed: () =>
                            Navigator.pop(dctx, w.word == q.answer.word),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PronounceableText(w.word),
                            WordPhonetic(w),
                          ],
                        )),
                  ),
                ),
            ]),
            actions: [
              TextButton(
                onPressed: () => setDialogState(() => showHint = true),
                child: const Text('提示（不限次）'),
              ),
            ],
          );
        });
      },
    );
    if (!mounted) return;
    final msg = ScaffoldMessenger.of(context);
    if (ok == true) {
      _score += lines * 50;
      Speaker.speak(q.answer.word);
      msg.showSnackBar(SnackBar(content: Text('答对了！+${lines * 50}')));
    } else {
      _health -= gameWrongDamage;
      playWrong();
      _addGarbage();
      msg.showSnackBar(SnackBar(
          content: PronounceableText(
              '答错了：${q.answer.word} = ${q.answer.firstMeaning}，底部多了一行')));
      if (_health <= 0) _gameOver();
    }
  }

  void _addGarbage() {
    if (_board[0].any((v) => v != 0)) {
      _gameOver();
      return;
    }
    _board.removeAt(0);
    final hole = _rnd.nextInt(_cols);
    _board.add(List.generate(_cols, (c) => c == hole ? 0 : 8));
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
        title: '俄罗斯方块·单词版',
        body: Column(children: [
          _Hud(
              score: _score,
              health: _health,
              max: gameHealthMax,
              extra: '已消 $_lines 行',
              prompt: '消行后答题：对了加分，错了加一行并扣血'),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: _cols / _rows,
                child: CustomPaint(
                  painter: _BoardPainter(_board, _cells, _pr, _pc, _shape + 1),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.filledTonal(
                      iconSize: 32,
                      onPressed: () => _move(-1),
                      icon: const Icon(Icons.arrow_left)),
                  IconButton.filledTonal(
                      iconSize: 32,
                      onPressed: _rotate,
                      icon: const Icon(Icons.rotate_right)),
                  IconButton.filledTonal(
                      iconSize: 32,
                      onPressed: _step,
                      icon: const Icon(Icons.arrow_drop_down)),
                  IconButton.filledTonal(
                      iconSize: 32,
                      onPressed: _hardDrop,
                      icon: const Icon(Icons.vertical_align_bottom)),
                  IconButton.filledTonal(
                      iconSize: 32,
                      onPressed: () => _move(1),
                      icon: const Icon(Icons.arrow_right)),
                ]),
          ),
        ]),
      );
}

class _BoardPainter extends CustomPainter {
  final List<List<int>> board, cells;
  final int pr, pc, colorIdx;
  _BoardPainter(this.board, this.cells, this.pr, this.pc, this.colorIdx);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _cols;
    canvas.drawRect(
        Offset.zero & size, Paint()..color = const Color(0xFF1B1B2F));
    final grid = Paint()
      ..color = Colors.white10
      ..style = PaintingStyle.stroke;
    void block(int r, int c, int idx) {
      final rect =
          Rect.fromLTWH(c * cell + 1, r * cell + 1, cell - 2, cell - 2);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)),
          Paint()..color = _colors[idx]);
    }

    for (var r = 0; r < _rows; r++) {
      for (var c = 0; c < _cols; c++) {
        canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell, cell), grid);
        if (board[r][c] != 0) block(r, c, board[r][c]);
      }
    }
    for (final p in cells) {
      final r = pr + p[0], c = pc + p[1];
      if (r >= 0 && r < _rows && c >= 0 && c < _cols) block(r, c, colorIdx);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _Hud extends StatelessWidget {
  final int score;
  final int health;
  final int max;
  final String? extra;
  final String prompt;
  const _Hud({
    required this.score,
    required this.health,
    required this.max,
    this.extra,
    required this.prompt,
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
            const Spacer(),
            if (extra != null) Text(extra!),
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
        ]),
      );
}
