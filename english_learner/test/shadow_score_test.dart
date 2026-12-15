import 'package:english_learner/shadow_score.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('跟读评分：60 分及格线', () {
    test('59 分不及格，60 分及格', () {
      expect(ShadowScore.band(59), ScoreBand.fail);
      expect(ShadowScore.band(60), ScoreBand.pass);
      expect(ShadowScore.band(74), ScoreBand.pass);
      expect(ShadowScore.band(75), ScoreBand.good);
      expect(ShadowScore.band(89), ScoreBand.good);
      expect(ShadowScore.band(90), ScoreBand.excellent);
      expect(ShadowScore.band(100), ScoreBand.excellent);
    });

    test('分档文案', () {
      expect(ShadowScore.bandLabel(ShadowScore.band(59)), '不及格');
      expect(ShadowScore.bandLabel(ShadowScore.band(60)), '及格');
      expect(ShadowScore.bandLabel(ShadowScore.band(75)), '良好');
      expect(ShadowScore.bandLabel(ShadowScore.band(90)), '优秀');
    });
  });

  group('单词比对评分', () {
    test('完全一致得 100 分', () {
      expect(ShadowScore.score('apple', 'apple'), 100);
      expect(ShadowScore.score('Apple', 'APPLE'), 100);
      expect(ShadowScore.score('apple', ' apple. '), 100);
    });

    test('整句里包含目标词也判为满分命中', () {
      expect(ShadowScore.score('apple', 'I like apple very much'), 100);
    });

    test('拼写接近但读错时按相似度扣分', () {
      final s = ShadowScore.score('apple', 'appla');
      expect(s, greaterThan(60));
      expect(s, lessThan(100));
      expect(ShadowScore.score('apple', 'banana') < 60, isTrue);
    });

    test('识别结果为空得 0 分', () {
      expect(ShadowScore.score('apple', ''), 0);
      expect(ShadowScore.score('', 'apple'), 0);
      expect(ShadowScore.score('', ''), 0);
    });

    test('短语比对', () {
      expect(ShadowScore.score('look after', 'look after'), 100);
      expect(ShadowScore.score('look after', 'look'), lessThan(75));
    });
  });
}
