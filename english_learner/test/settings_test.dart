import 'package:english_learner/app_settings.dart';
import 'package:english_learner/background_image.dart';
import 'package:english_learner/crystal_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('外观设置持久化', () {
    test('首次启动使用稳定默认值', () async {
      final storage = MemorySettingsStorage();
      final settings = AppSettings.forTesting(storage);
      await settings.load();
      expect(settings.buttonPalette, 0);
      expect(settings.roundedButtons, isTrue);
      expect(settings.buttonOpacity, 0.82);
      expect(settings.backgroundOpacity, 0.42);
      expect(settings.customBackgroundPath, isNull);
      expect(settings.gameHealth, 50);
      expect(settings.fighterPlaneSpeed, 1.0);
      expect(settings.fighterEnemySpeed, 1.0);
      expect(settings.fighterBulletSpeed, 1.0);
    });

    test('配色、形状、透明度、背景路径重启后保留', () async {
      final storage = MemorySettingsStorage();
      final first = AppSettings.forTesting(storage);
      await first.load();
      await first.setButtonPalette(4);
      await first.setRoundedButtons(false);
      await first.setButtonOpacity(0.55);
      await first.setBackgroundOpacity(0.73);
      await first.setCustomBackground('/private/bg.png');

      final restarted = AppSettings.forTesting(storage);
      await restarted.load();
      expect(restarted.buttonPalette, 4);
      expect(restarted.roundedButtons, isFalse);
      expect(restarted.buttonOpacity, 0.55);
      expect(restarted.backgroundOpacity, 0.73);
      expect(restarted.customBackgroundPath, '/private/bg.png');

      await restarted.restoreDefaultBackground();
      final again = AppSettings.forTesting(storage);
      await again.load();
      expect(again.customBackgroundPath, isNull);
    });

    test('损坏数据和越界值安全归一', () async {
      final storage = MemorySettingsStorage()
        ..value = '{"buttonPalette":99,"roundedButtons":"x",'
            '"buttonOpacity":2,"backgroundOpacity":-3}';
      final settings = AppSettings.forTesting(storage);
      await settings.load();
      expect(settings.buttonPalette, 0);
      expect(settings.roundedButtons, isTrue);
      expect(settings.buttonOpacity, 1);
      expect(settings.backgroundOpacity, 0);

      await settings.setButtonOpacity(-1);
      expect(settings.buttonOpacity, 0);
      storage.value = 'not json';
      final fallback = AppSettings.forTesting(storage);
      await fallback.load();
      expect(fallback.buttonPalette, 0);
    });
  });

  group('水晶按钮样式计算', () {
    test('透明度和选中态改变渐变且限制范围', () {
      final palette = CrystalPalette.values[0];
      final normal = crystalButtonColors(
        palette: palette,
        opacity: 0.5,
        rounded: true,
        active: false,
      );
      final active = crystalButtonColors(
        palette: palette,
        opacity: 0.5,
        rounded: false,
        active: true,
      );
      final clear = crystalButtonColors(
        palette: palette,
        opacity: 0,
        rounded: true,
        active: false,
      );
      expect(clear.start.a, 0);
      expect(clear.end.a, 0);
      expect(normal.end, isNot(active.end));
      expect(normal.radius, 22);
      expect(active.radius, 3);
    });

    test('六套配色均有名称和不同主色', () {
      expect(CrystalPalette.values, hasLength(6));
      expect(
        CrystalPalette.values.map((palette) => palette.name).toSet(),
        hasLength(6),
      );
      expect(
        CrystalPalette.values.map((palette) => palette.ink).toSet(),
        hasLength(6),
      );
    });
  });

  test('背景缩放保持比例并把长边限制在 1600', () {
    expect(targetBackgroundSize(1080, 1920).width, 900);
    expect(targetBackgroundSize(1080, 1920).height, 1600);
    expect(targetBackgroundSize(800, 600).height, 600);
    expect(
      () => targetBackgroundSize(0, 100),
      throwsA(isA<FormatException>()),
    );
  });
}
