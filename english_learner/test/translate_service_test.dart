import 'dart:convert';

import 'package:english_learner/translate_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('百度之外的免费兜底接口（MyMemory）', () {
    test('解析成功结果并解码 HTML 实体', () async {
      Uri? called;
      final client = MockClient((req) async {
        called = req.url;
        return http.Response(
          jsonEncode({
            'responseData': {'translatedText': '苹果 &amp; 水果'},
            'responseStatus': 200,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final svc = TranslateService(client: client);
      expect(await svc.translate('apple'), '苹果 & 水果');
      expect(called!.host, 'api.mymemory.translated.net');
      expect(called!.queryParameters['langpair'], 'en|zh-CN');
      expect(called!.queryParameters['q'], 'apple');
    });

    test('额度用尽时给出可读中文错误', () async {
      final client = MockClient((req) async => http.Response(
          jsonEncode({
            'responseStatus': 403,
            'responseDetails': 'MYMEMORY WARNING: QUERY LIMIT REACHED',
          }),
          200,
          headers: {'content-type': 'application/json'}));
      final svc = TranslateService(client: client);
      expect(
          () => svc.translate('hello'),
          throwsA(isA<TranslationException>()
              .having((e) => e.message, 'message', contains('额度'))));
    });

    test('HTTP 错误与无效 JSON 都转成 TranslationException', () async {
      final bad = TranslateService(
          client: MockClient((_) async => http.Response('oops', 500)));
      expect(() => bad.translate('x'), throwsA(isA<TranslationException>()));

      final invalid = TranslateService(
          client: MockClient((_) async => http.Response('not json', 200)));
      expect(
          () => invalid.translate('x'), throwsA(isA<TranslationException>()));
    });

    test('网络异常转成可读错误', () async {
      final svc = TranslateService(
          client: MockClient((_) async => throw 'socket error'));
      expect(
          () => svc.translate('x'),
          throwsA(isA<TranslationException>()
              .having((e) => e.message, 'message', contains('网络'))));
    });

    test('实体解码覆盖常见字符', () {
      expect(
          TranslateService.decodeEntities(
              'a &amp; b &lt;c&gt; &quot;d&quot; &#39;e&#39;'),
          'a & b <c> "d" \'e\'');
    });
  });
}
