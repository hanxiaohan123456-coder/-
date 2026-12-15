import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'update_manifest.dart';

class UpdateException implements Exception {
  final String message;
  const UpdateException(this.message);

  @override
  String toString() => message;
}

class _DigestCollector implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

class UpdateService {
  static const MethodChannel _installer =
      MethodChannel('com.xiaohan.english_learner/update_installer');

  final http.Client Function() _clientFactory;
  final Future<Directory> Function() _tempDirectory;

  UpdateService({
    http.Client Function()? clientFactory,
    Future<Directory> Function()? tempDirectory,
  })  : _clientFactory = clientFactory ?? http.Client.new,
        _tempDirectory = tempDirectory ?? getTemporaryDirectory;

  Future<UpdateManifest?> checkUpdate() async {
    final client = _clientFactory();
    try {
      final response = await client
          .get(Uri.parse(updateManifestUrl))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw UpdateException('检查更新失败（HTTP ${response.statusCode}）');
      }
      if (response.bodyBytes.length > 512 * 1024) {
        throw const UpdateException('更新清单异常：内容过大');
      }
      return UpdateManifest.parse(utf8.decode(response.bodyBytes));
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw const UpdateException('检查更新超时，请检查网络后重试');
    } on FormatException catch (e) {
      throw UpdateException('更新清单无效：${e.message}');
    } catch (_) {
      throw const UpdateException('无法连接更新服务，请检查网络后重试');
    } finally {
      client.close();
    }
  }

  Future<String> download(
    UpdateManifest manifest, {
    void Function(double? progress)? onProgress,
  }) async {
    final base = await _tempDirectory();
    final directory = Directory(p.join(base.path, 'updates'));
    await directory.create(recursive: true);
    final target = File(
        p.join(directory.path, 'english-learner-v${manifest.versionName}.apk'));
    final partial = File('${target.path}.part');
    if (await partial.exists()) await partial.delete();

    final client = _clientFactory();
    IOSink? sink;
    try {
      final response = await client
          .send(http.Request('GET', Uri.parse(manifest.apkUrl)))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw UpdateException('下载 APK 失败（HTTP ${response.statusCode}）');
      }
      final declaredLength = response.contentLength;
      if (declaredLength != null &&
          declaredLength > 0 &&
          declaredLength != manifest.sizeBytes) {
        throw const UpdateException('服务器返回的 APK 大小与更新清单不一致');
      }
      sink = partial.openWrite();
      final collector = _DigestCollector();
      final hashSink = sha256.startChunkedConversion(collector);
      var received = 0;
      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 30))) {
        received += chunk.length;
        if (received > manifest.sizeBytes) {
          throw const UpdateException('下载内容超过清单声明大小，已中止');
        }
        sink.add(chunk);
        hashSink.add(chunk);
        onProgress?.call(received / manifest.sizeBytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      hashSink.close();
      if (received != manifest.sizeBytes) {
        throw const UpdateException('APK 下载不完整，请重试');
      }
      final actual = collector.value.toString();
      if (actual != manifest.sha256) {
        throw const UpdateException('APK 校验失败，文件可能已损坏或被替换');
      }
      if (await target.exists()) await target.delete();
      await partial.rename(target.path);
      onProgress?.call(1);
      return target.path;
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw const UpdateException('下载超时，请检查网络后重试');
    } catch (_) {
      throw const UpdateException('下载失败，请检查网络和剩余存储空间');
    } finally {
      client.close();
      if (sink != null) await sink.close();
      if (await partial.exists()) await partial.delete();
    }
  }

  Future<String> install(String apkPath) async {
    try {
      final result = await _installer.invokeMethod<String>(
        'installApk',
        {'path': apkPath},
      );
      return result ?? 'started';
    } on PlatformException catch (e) {
      throw UpdateException(e.message ?? '无法打开系统安装器');
    } on MissingPluginException {
      throw const UpdateException('当前平台不支持应用内更新安装');
    }
  }
}

Future<String> sha256File(File file) async {
  final collector = _DigestCollector();
  final sink = sha256.startChunkedConversion(collector);
  await for (final chunk in file.openRead()) {
    sink.add(chunk);
  }
  sink.close();
  return collector.value.toString();
}
