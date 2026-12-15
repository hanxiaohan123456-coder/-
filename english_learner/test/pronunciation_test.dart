import 'package:english_learner/pronunciation_text.dart';
import 'package:english_learner/tts.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBackend implements SpeechBackend {
  final calls = <String>[];
  bool fail = false;

  @override
  Future<dynamic> setSpeechRate(double rate) async {
    calls.add('rate:$rate');
    if (fail) throw StateError('no engine');
  }

  @override
  Future<dynamic> setLanguage(String language) async {
    calls.add('language:$language');
    return 1;
  }

  @override
  Future<dynamic> stop() async {
    calls.add('stop');
    return 1;
  }

  @override
  Future<dynamic> speak(String text) async {
    calls.add('speak:$text');
    return 1;
  }
}

void main() {
  tearDown(() => Speaker.setBackendForTesting(null));

  group('发音文本判定', () {
    test('区分单词与短句', () {
      expect(PronunciationText.modeFor('apple'), PronunciationMode.word);
      expect(PronunciationText.modeFor("don't"), PronunciationMode.word);
      expect(PronunciationText.modeFor('well-known'), PronunciationMode.word);
      expect(
        PronunciationText.modeFor('ice cream'),
        PronunciationMode.sentence,
      );
      expect(
        PronunciationText.modeFor('Keep trying!'),
        PronunciationMode.sentence,
      );
    });

    test('纯英文保留原句，中英混排只提取英文', () {
      expect(
        PronunciationText.speechText('  Read   this book. '),
        'Read this book.',
      );
      expect(
        PronunciationText.speechText('正确答案是 apple，请再读 Good morning!'),
        'apple Good morning!',
      );
      expect(PronunciationText.speechText('没有英文 123'), '');
    });

    test('单词和句子使用不同语速', () {
      expect(PronunciationText.rateFor('book'), 0.38);
      expect(PronunciationText.rateFor('Read the book.'), 0.42);
    });
  });

  group('Speaker 统一封装', () {
    test('调用系统引擎并传递语言和文本', () async {
      final backend = _FakeBackend();
      Speaker.setBackendForTesting(backend);
      expect(await Speaker.speak('Good morning!'), isTrue);
      expect(backend.calls, [
        'rate:0.42',
        'language:en-US',
        'stop',
        'speak:Good morning!',
      ]);
    });

    test('英音与自定义语速', () async {
      final backend = _FakeBackend();
      Speaker.setBackendForTesting(backend);
      await Speaker.speak('book', uk: true, rate: 0.3);
      expect(backend.calls, [
        'rate:0.3',
        'language:en-GB',
        'stop',
        'speak:book',
      ]);
    });

    test('无引擎或调用异常时静默降级', () async {
      final backend = _FakeBackend()..fail = true;
      Speaker.setBackendForTesting(backend);
      expect(await Speaker.speak('hello'), isFalse);
      expect(await Speaker.speak('没有英文'), isFalse);
      await Speaker.stop();
    });
  });
}
