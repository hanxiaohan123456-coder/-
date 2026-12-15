import 'package:english_learner/share_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.xiaohan.english_learner/share');
  String? lastMethod;
  Map<dynamic, dynamic>? lastArgs;
  String status = 'started';

  setUp(() {
    lastMethod = null;
    lastArgs = null;
    status = 'started';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      lastMethod = call.method;
      lastArgs = call.arguments as Map<dynamic, dynamic>;
      return status;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('微信 / QQ / 抖音 / 系统分享各自调用原生方法', () async {
    expect(await ShareService.share(ShareTarget.wechat), 'started');
    expect(lastMethod, 'shareToWeChat');

    expect(await ShareService.share(ShareTarget.qq), 'started');
    expect(lastMethod, 'shareToQQ');

    expect(await ShareService.share(ShareTarget.douyin), 'started');
    expect(lastMethod, 'shareToDouyin');

    expect(await ShareService.share(ShareTarget.system), 'started');
    expect(lastMethod, 'shareSystem');
  });

  test('分享文案与标题传给原生层', () async {
    await ShareService.share(ShareTarget.wechat, text: '我的成绩');
    expect(lastArgs!['text'], '我的成绩');
    expect(lastArgs!['title'], '晓寒词典');
  });

  test('原生层返回降级状态时原样回传', () async {
    status = 'fallback';
    expect(await ShareService.share(ShareTarget.douyin), 'fallback');
  });

  test('原生层异常归一为 unavailable', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'unavailable');
    });
    expect(await ShareService.share(ShareTarget.system), 'unavailable');
  });
}
