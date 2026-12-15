/// 跟读评分的纯逻辑：把「语音识别听到的文本」与「目标单词」比对，
/// 换算成 0–100 分，并按 60 分及格线分档。
///
/// 与平台插件完全解耦，便于单元测试；页面在没有语音识别服务时
/// 只做听音/录音/回放，不参与打分（优雅降级）。
library;

enum ScoreBand { excellent, good, pass, fail }

class ShadowScore {
  /// 分档规则：≥90 优秀，75–89 良好，60–74 及格，<60 不及格。
  static ScoreBand band(int score) {
    if (score >= 90) return ScoreBand.excellent;
    if (score >= 75) return ScoreBand.good;
    if (score >= 60) return ScoreBand.pass;
    return ScoreBand.fail;
  }

  static String bandLabel(ScoreBand band) => switch (band) {
        ScoreBand.excellent => '优秀',
        ScoreBand.good => '良好',
        ScoreBand.pass => '及格',
        ScoreBand.fail => '不及格',
      };

  /// 目标为单词或短语；识别结果可能带标点、大小写差异或额外上下文词。
  /// 取「与目标最相似的一个识别片段」计算相似度，避免整句朗读时被扣分。
  static int score(String target, String recognized) {
    final t = normalize(target);
    final r = normalize(recognized);
    if (t.isEmpty || r.isEmpty) return 0;
    if (t == r) return 100;

    final tokens = tokenize(r);
    var best = similarity(t, r);
    for (final tok in tokens) {
      final s = similarity(t, tok);
      if (s > best) best = s;
    }
    // 整句里包含目标词也算命中（如 "I like apple very much"）。
    if (r.contains(t) && t.length >= 2) {
      final contain = 0.9 + 0.1 * similarity(t, t);
      if (contain > best) best = contain;
    }
    final score = (best * 100).round();
    return score.clamp(0, 100);
  }

  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r"[\u2018\u2019']"), "'")
      .replaceAll(RegExp(r'[^a-z0-9\u00c0-\u024f ]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static List<String> tokenize(String s) =>
      normalize(s).split(' ').where((x) => x.isNotEmpty).toList();

  /// 归一化 Levenshtein 相似度，返回 0–1。
  static double similarity(String a, String b) {
    if (a == b) return 1;
    final la = a.length, lb = b.length;
    if (la == 0 || lb == 0) return 0;
    final prev = List<int>.generate(lb + 1, (i) => i);
    final cur = List<int>.filled(lb + 1, 0);
    for (var i = 1; i <= la; i++) {
      cur[0] = i;
      for (var j = 1; j <= lb; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = cur[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        cur[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      for (var j = 0; j <= lb; j++) {
        prev[j] = cur[j];
      }
    }
    final dist = prev[lb];
    return 1 - dist / (la > lb ? la : lb);
  }
}
