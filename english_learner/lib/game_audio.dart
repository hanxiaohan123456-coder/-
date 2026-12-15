import 'package:audioplayers/audioplayers.dart';

/// 游戏音效后端，便于单元测试注入。
abstract class GameSoundPlayer {
  Future<void> playWrong();
}

class AudioPlayersGameSound implements GameSoundPlayer {
  final AudioPlayer _player;

  AudioPlayersGameSound(this._player);

  @override
  Future<void> playWrong() async {
    await _player.stop();
    await _player.setVolume(0.85);
    await _player.play(AssetSource('sounds/error.wav'));
  }
}

/// 游戏共用的简短音效。任何平台异常都在此吞掉，调用方无需处理。
class GameAudio {
  static GameSoundPlayer? _testPlayer;
  static AudioPlayersGameSound? _realPlayer;

  static GameSoundPlayer get _player =>
      _testPlayer ?? (_realPlayer ??= AudioPlayersGameSound(AudioPlayer()));

  /// 选错时的提示音；无音频引擎/资源缺失时静默降级。
  static Future<void> playWrong() async {
    try {
      await _player.playWrong();
    } catch (_) {
      // 静默降级，不影响游戏流程。
    }
  }

  static void setPlayerForTesting(GameSoundPlayer? player) {
    _testPlayer = player;
  }
}
