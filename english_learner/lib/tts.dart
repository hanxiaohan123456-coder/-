import 'package:flutter_tts/flutter_tts.dart';

/// 使用系统自带语音(TTS)发音，离线可用。
class Speaker {
  static final FlutterTts _tts = FlutterTts();
  static bool _ready = false;

  static Future<void> speak(String text, {bool uk = false, double? rate}) async {
    if (!_ready || rate != null) {
      await _tts.setSpeechRate(rate ?? 0.45);
      _ready = rate == null;
    }
    await _tts.setLanguage(uk ? 'en-GB' : 'en-US');
    await _tts.stop();
    await _tts.speak(text);
  }

  static Future<void> stop() => _tts.stop();
}
