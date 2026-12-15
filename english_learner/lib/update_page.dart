import 'dart:async';

import 'package:flutter/material.dart';

import 'app_version.dart';
import 'update_manifest.dart';
import 'update_service.dart';

class UpdatePage extends StatefulWidget {
  final UpdateService? service;
  const UpdatePage({super.key, this.service});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  late final UpdateService _service = widget.service ?? UpdateService();
  UpdateManifest? _available;
  bool _checking = true;
  bool _downloading = false;
  double? _progress;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_check());
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
      _message = null;
      _available = null;
    });
    try {
      final latest = await _service.checkUpdate();
      if (!mounted) return;
      setState(() {
        _checking = false;
        if (latest != null && latest.isNewerThan(appVersionCode)) {
          _available = latest;
        } else {
          _message = '当前已是最新版本 v$appVersionName';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _downloadAndInstall() async {
    final manifest = _available;
    if (manifest == null || _downloading) return;
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
      _message = '正在下载并校验签名一致的正式 APK…';
    });
    try {
      final path = await _service.download(
        manifest,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      final result = await _service.install(path);
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _message = result == 'permission-required'
            ? '请在系统页面允许本 App 安装更新，返回后再点一次“安装更新”。'
            : '已打开系统安装器；确认覆盖安装后会自动保留词库、收藏和设置。';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = e.toString();
        _message = null;
      });
    }
  }

  String _size(int bytes) {
    final mb = bytes / 1024 / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final manifest = _available;
    return Scaffold(
      appBar: AppBar(title: const Text('热更新')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.system_update_alt_rounded),
              title: const Text('当前版本'),
              subtitle: Text('v$appVersionName（版本代码 $appVersionCode）'),
              trailing: IconButton(
                tooltip: '重新检查',
                onPressed: _checking || _downloading ? null : _check,
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '安全更新说明',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            '检查更新只读取本仓库的公开清单。下载完成会核对大小和 SHA-256，再交给 Android 系统安装器覆盖安装；系统会再次核验发布证书。不会静默替换 Dart 代码，也不会删除收藏、设置或背景。',
          ),
          const SizedBox(height: 18),
          if (_checking) ...[
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 8),
            const Center(child: Text('正在检查更新…')),
          ],
          if (manifest != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '发现新版本 v${manifest.versionName}',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text('安装包 ${_size(manifest.sizeBytes)}'),
                    if (manifest.notes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(manifest.notes),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _downloading ? null : _downloadAndInstall,
                      icon: Icon(_downloading
                          ? Icons.downloading
                          : Icons.download_rounded),
                      label: Text(_downloading ? '下载中…' : '下载并安装更新'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_downloading && _progress != null) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 6),
            Text(
              _progress == null
                  ? ''
                  : '${(_progress! * 100).clamp(0, 100).round()}%',
              textAlign: TextAlign.center,
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, textAlign: TextAlign.center),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 8),
            Center(
              child: OutlinedButton.icon(
                onPressed: _check,
                icon: const Icon(Icons.refresh),
                label: const Text('重试检查'),
              ),
            ),
          ],
          const SizedBox(height: 24),
          const Text(
            '回退机制：源码由 Git 保存。若更新有问题，维护者可用 git revert 生成后续修复版本；普通覆盖安装不会自动降级，紧急回退旧包前请先备份 user.db。',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
