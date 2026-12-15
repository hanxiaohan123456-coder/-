import 'package:flutter_tts/flutter_tts.dart';

import 'pronunciation_text.dart';

abstract class SpeechBackend {
  Future<dynamic> setSpeechRate(double rate);
  Future<dynamic> setLanguage(String language);
  Future<dynamic> stop();
  Future<dynamic> speak(String text);
}

class FlutterTtsBackend implements SpeechBackend {
  final FlutterTts tts;
  FlutterTtsBackend(this.tts);

  @override
  Future<dynamic> setSpeechRate(double rate) => tts.setSpeechRate(rate);
  @override
  Future<dynamic> setLanguage(String language) => tts.setLanguage(language);
  @override
  Future<dynamic> stop() => tts.stop();
  @override
  Future<dynamic> speak(String text) => tts.speak(text);
}

/// 全 App 共用的系统 TTS 封装。任何平台异常都在此吞掉，调用方无需处理。
class Speaker {
  static SpeechBackend? _testBackend;
  static FlutterTtsBackend? _realBackend;

  static SpeechBackend get _backend =>
      _testBackend ?? (_realBackend ??= FlutterTtsBackend(FlutterTts()));

  /// 返回是否真正送达系统 TTS；UI 的静默降级不需要展示错误。
  static Future<bool> speak(String raw, {bool uk = false, double? rate}) async {
    final text = PronunciationText.speechText(raw);
    if (text.isEmpty) return false;
    try {
      final backend = _backend;
      await backend.setSpeechRate(rate ?? PronunciationText.rateFor(text));
      await backend.setLanguage(uk ? 'en-GB' : 'en-US');
      await backend.stop();
      await backend.speak(text);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _backend.stop();
    } catch (_) {
      // 无 TTS/引擎退出时停止操作同样静默降级。
    }
  }

  static void setBackendForTesting(SpeechBackend? backend) {
    _testBackend = backend;
  }
}
