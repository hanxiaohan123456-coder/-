import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 分享目标。微信/QQ/抖音优先拉起对应 App，未安装或不支持时由原生层降级到
/// 系统分享面板（Android 的 ACTION_SEND chooser）；抖音不支持纯文本直接分享，
/// 降级时原生层会把文案复制到剪贴板并提示用户。
enum ShareTarget { wechat, qq, douyin, system }

const _channel = MethodChannel('com.xiaohan.english_learner/share');

const defaultShareText = '我在用「晓寒词典」背单词，边玩边学，推荐给你！';

class ShareService {
  /// 返回原生层给出的状态：started / fallback / copied / unavailable 等。
  static Future<String> share(
    ShareTarget target, {
    String text = defaultShareText,
  }) async {
    final method = switch (target) {
      ShareTarget.wechat => 'shareToWeChat',
      ShareTarget.qq => 'shareToQQ',
      ShareTarget.douyin => 'shareToDouyin',
      ShareTarget.system => 'shareSystem',
    };
    try {
      final result = await _channel.invokeMethod<String>(method, {
        'text': text,
        'title': '晓寒词典',
      });
      return result ?? 'done';
    } on PlatformException catch (e) {
      return e.code;
    } catch (_) {
      return 'unavailable';
    }
  }
}

/// 一键分享面板：微信 / QQ / 抖音 / 系统分享。
Future<void> showShareSheet(
  BuildContext context, {
  String text = defaultShareText,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('一键分享', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          for (final item in const [
            (ShareTarget.wechat, '分享到微信', Icons.chat_bubble_outline),
            (ShareTarget.qq, '分享到 QQ', Icons.forum_outlined),
            (ShareTarget.douyin, '分享到抖音', Icons.music_note_outlined),
            (ShareTarget.system, '更多分享方式', Icons.share),
          ])
            ListTile(
              leading: Icon(item.$3),
              title: Text(item.$2),
              onTap: () async {
                final status = await ShareService.share(item.$1, text: text);
                if (ctx.mounted) Navigator.pop(ctx);
                if (!context.mounted) return;
                _notify(context, item.$2, status);
              },
            ),
        ]),
      ),
    ),
  );
}

void _notify(BuildContext context, String label, String status) {
  final message = switch (status) {
    'started' => '已打开$label',
    'fallback' || 'copied' => '已复制文案，请在$label中粘贴分享',
    'unavailable' => '当前设备不支持$label，请用系统分享',
    _ => '已发起分享',
  };
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}
