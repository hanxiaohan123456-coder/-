/// 发音文本的纯逻辑：不依赖 Flutter 平台功能，便于单元测试。
enum PronunciationMode { word, sentence }

class PronunciationText {
  PronunciationText._();

  static final RegExp _english = RegExp(r"[A-Za-z][A-Za-z'’\-]*");
  static final RegExp _cjk = RegExp(r'[\u3400-\u9fff]');
  static final RegExp _mixedRun = RegExp(
    r"[A-Za-z0-9][A-Za-z0-9'’\-]*(?:[ \t,;:]+[A-Za-z0-9][A-Za-z0-9'’\-]*)*[.!?]?",
  );

  static bool containsEnglish(String text) => _english.hasMatch(text);

  /// 纯英文保留原句；中英混排只读英文片段，避免把中文提示也送进英文引擎。
  static String speechText(String raw) {
    final text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (!containsEnglish(text)) return '';
    if (!_cjk.hasMatch(text)) return text;
    return _mixedRun
        .allMatches(text)
        .map((match) => match.group(0)!.trim())
        .where((part) => containsEnglish(part))
        .join(' ')
        .trim();
  }

  /// 单个英文词（可带撇号、连字符）按词读，其余按句读。
  static PronunciationMode modeFor(String raw) {
    final text = speechText(raw);
    final tokens = RegExp(r"[A-Za-z]+(?:['’\-][A-Za-z]+)*")
        .allMatches(text)
        .map((match) => match.group(0)!)
        .toList();
    return tokens.length == 1
        ? PronunciationMode.word
        : PronunciationMode.sentence;
  }

  static double rateFor(String raw) =>
      modeFor(raw) == PronunciationMode.word ? 0.38 : 0.42;
}
