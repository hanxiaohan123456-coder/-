import 'dart:convert';

import 'package:http/http.dart' as http;

/// 免费、无需密钥的在线翻译兜底（MyMemory 公共接口）。
///
/// 仅在离线词库匹配不到时使用；网络不可用时抛 [TranslationException]，
/// 由调用方保留原文并标记「待翻译」。绝不收集或上传密钥。
class TranslationException implements Exception {
  final String message;
  const TranslationException(this.message);
  @override
  String toString() => message;
}

class TranslateService {
  final http.Client _client;
  TranslateService({http.Client? client}) : _client = client ?? http.Client();

  Future<String> translate(String text,
      {String from = 'en', String to = 'zh-CN'}) async {
    final q = text.trim();
    if (q.isEmpty) throw const TranslationException('没有可翻译的文本');
    final uri = Uri.https('api.mymemory.translated.net', '/get', {
      'q': q,
      'langpair': '$from|$to',
    });
    http.Response response;
    try {
      response = await _client.get(uri).timeout(const Duration(seconds: 12));
    } on TranslationException {
      rethrow;
    } catch (e) {
      throw TranslationException('网络连接失败，请稍后再试');
    }
    if (response.statusCode != 200) {
      throw TranslationException('翻译服务暂时不可用（${response.statusCode}）');
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw const TranslationException('翻译服务返回异常');
    }
    final status = data['responseStatus'];
    final detail = (data['responseDetails'] ?? '').toString();
    if (status is int && status >= 400) {
      if (detail.contains('QUERY LENGTH') || detail.contains('LENGTH')) {
        throw const TranslationException('文本过长，请分批翻译');
      }
      if (detail.contains('QUERY') || detail.contains('LIMIT')) {
        throw const TranslationException('免费额度已用完，请稍后再试');
      }
      throw const TranslationException('翻译服务拒绝了请求');
    }
    final rd = data['responseData'];
    if (rd is! Map<String, dynamic>) {
      throw const TranslationException('翻译结果格式异常');
    }
    var out = (rd['translatedText'] ?? '').toString().trim();
    if (out.isEmpty) throw const TranslationException('翻译结果为空');
    if (out.toUpperCase().contains('MYMEMORY WARNING')) {
      throw const TranslationException('免费额度已用完，请稍后再试');
    }
    return decodeEntities(out);
  }

  /// MyMemory 偶尔返回 HTML 转义字符，做最小集合解码。
  static String decodeEntities(String s) => s
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&');
}
