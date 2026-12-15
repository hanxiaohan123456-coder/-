import 'package:flutter_tts/flutter_tts.dart';

/// 使用系统自带语音(TTS)发音，离线可用。
class Speaker {
  static final FlutterTts _tts = FlutterTts();
  static bool _ready = false;

  static Future<void> speak(String text, {bool uk = false}) async {
    if (!_ready) {
      await _tts.setSpeechRate(0.45);
      _ready = true;
    }
    await _tts.setLanguage(uk ? 'en-GB' : 'en-US');
    await _tts.stop();
    await _tts.speak(text);
  }
}
