import 'dart:io';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:english_learner/app_version.dart';
import 'package:english_learner/update_manifest.dart';
import 'package:english_learner/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _apkUrl =
    'https://raw.githubusercontent.com/hanxiaohan123456-coder/-/main/'
    'releases/english-learner-v0.6.1.apk';
const _checksum =
    'a6701485f6dd0fbfec4c414d9041c03ddcc6cf8389e39b13ee0f17c8b46490d4';

void main() {
  test('pubspec 版本与应用内版本常量一致', () async {
    final pubspec = await File('pubspec.yaml').readAsString();
    expect(pubspec, contains('version: $appVersionName+$appVersionCode'));
  });

  group('更新清单', () {
    test('解析有效清单并按版本代码判断更新', () {
      final manifest = UpdateManifest.parse(jsonEncode({
        'versionName': '0.6.1',
        'versionCode': 7,
        'apkUrl': _apkUrl,
        'sha256': _checksum,
        'sizeBytes': 62000000,
        'notes': ' 修复问题\n增加功能 ',
      }));
      expect(manifest.versionName, '0.6.1');
      expect(manifest.notes, '修复问题\n增加功能');
      expect(manifest.isNewerThan(6), isTrue);
      expect(manifest.isNewerThan(7), isFalse);
    });

    test('拒绝不安全下载地址与无效校验值', () {
      Map<String, dynamic> valid() => {
            'versionName': '0.6.1',
            'versionCode': 7,
            'apkUrl': _apkUrl,
            'sha256': _checksum,
            'sizeBytes': 123,
            'notes': '',
          };
      expect(
        () => UpdateManifest.parse(
            jsonEncode(valid()..['apkUrl'] = 'http://x/a.apk')),
        throwsFormatException,
      );
      expect(
        () => UpdateManifest.parse(jsonEncode(valid()..['sha256'] = 'abc')),
        throwsFormatException,
      );
      expect(
        () => UpdateManifest.parse(jsonEncode(valid()..['sizeBytes'] = 0)),
        throwsFormatException,
      );
    });
  });

  group('更新下载与校验', () {
    late Directory temp;
    final payload = utf8.encode('signed-apk-test-payload');
    final digest = sha256.convert(payload).toString();

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('xiaohan_update_');
    });

    tearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    UpdateManifest manifest({String? sha}) => UpdateManifest(
          versionName: '0.6.1',
          versionCode: 7,
          apkUrl: _apkUrl,
          sha256: sha ?? digest,
          sizeBytes: payload.length,
          notes: '',
        );

    UpdateService service() => UpdateService(
          clientFactory: () => MockClient(
            (_) async => http.Response.bytes(
              payload,
              200,
              headers: {'content-length': '${payload.length}'},
            ),
          ),
          tempDirectory: () async => temp,
        );

    test('流式下载后核对大小和 SHA-256', () async {
      final values = <double?>[];
      final path = await service().download(
        manifest(),
        onProgress: values.add,
      );
      final file = File(path);
      expect(await file.length(), payload.length);
      expect(await sha256File(file), digest);
      expect(values.first, closeTo(1, 0.00001));
    });

    test('校验不一致时删除临时文件并拒绝安装', () async {
      await expectLater(
        service().download(
          manifest(sha: List.filled(64, '0').join()),
        ),
        throwsA(isA<UpdateException>()),
      );
      final updates = Directory('${temp.path}${Platform.pathSeparator}updates');
      if (await updates.exists()) {
        expect(await updates.list().toList(), isEmpty);
      }
    });

    test('检查更新使用清单并忽略非 200 响应', () async {
      final source = jsonEncode({
        'versionName': '0.6.1',
        'versionCode': 7,
        'apkUrl': _apkUrl,
        'sha256': _checksum,
        'sizeBytes': 123,
        'notes': '更新',
      });
      final found = UpdateService(
        clientFactory: () => MockClient(
          (_) async => http.Response.bytes(utf8.encode(source), 200),
        ),
      );
      expect((await found.checkUpdate())?.versionCode, 7);
      final failed = UpdateService(
        clientFactory: () => MockClient((_) async => http.Response('no', 404)),
      );
      await expectLater(
        failed.checkUpdate(),
        throwsA(isA<UpdateException>()),
      );
    });
  });
}
