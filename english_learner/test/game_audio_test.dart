import 'package:english_learner/game_audio.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingPlayer implements GameSoundPlayer {
  int calls = 0;
  final bool throwError;

  _RecordingPlayer({this.throwError = false});

  @override
  Future<void> playWrong() async {
    calls++;
    if (throwError) throw StateError('no audio engine');
  }
}

void main() {
  tearDown(() => GameAudio.setPlayerForTesting(null));

  test('选错时播放错误音效', () async {
    final player = _RecordingPlayer();
    GameAudio.setPlayerForTesting(player);
    await GameAudio.playWrong();
    expect(player.calls, 1);
  });

  test('无音频引擎时静默降级，不影响游戏', () async {
    final player = _RecordingPlayer(throwError: true);
    GameAudio.setPlayerForTesting(player);
    await GameAudio.playWrong();
    expect(player.calls, 1);
  });
}
