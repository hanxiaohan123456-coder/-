import 'package:english_learner/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('游戏设置持久化', () {
    test('默认血量为 50，战机三档速度为 1.0x', () async {
      final settings = AppSettings.forTesting(MemorySettingsStorage());
      await settings.load();
      expect(gameHealthOptions, [10, 50, 100]);
      expect(settings.gameHealth, 50);
      expect(settings.fighterPlaneSpeed, 1.0);
      expect(settings.fighterEnemySpeed, 1.0);
      expect(settings.fighterBulletSpeed, 1.0);
    });

    test('血量三档可选并跨重启保留，非法值被忽略', () async {
      final storage = MemorySettingsStorage();
      final first = AppSettings.forTesting(storage);
      await first.load();
      await first.setGameHealth(10);
      await first.setGameHealth(999); // 非法，保持 10
      expect(first.gameHealth, 10);

      final restarted = AppSettings.forTesting(storage);
      await restarted.load();
      expect(restarted.gameHealth, 10);
      await restarted.setGameHealth(100);
      expect(restarted.gameHealth, 100);
    });

    test('战机速度限制在 0.5x~2.0x 并跨重启保留', () async {
      final storage = MemorySettingsStorage();
      final first = AppSettings.forTesting(storage);
      await first.load();
      await first.setFighterPlaneSpeed(5.0);
      await first.setFighterEnemySpeed(-3);
      await first.setFighterBulletSpeed(1.4);
      expect(first.fighterPlaneSpeed, fighterSpeedMax);
      expect(first.fighterEnemySpeed, fighterSpeedMin);
      expect(first.fighterBulletSpeed, 1.4);

      final restarted = AppSettings.forTesting(storage);
      await restarted.load();
      expect(restarted.fighterPlaneSpeed, fighterSpeedMax);
      expect(restarted.fighterEnemySpeed, fighterSpeedMin);
      expect(restarted.fighterBulletSpeed, 1.4);
    });

    test('损坏数据归一到安全默认值', () async {
      final storage = MemorySettingsStorage()
        ..value =
            '{"gameHealth":7,"fighterPlaneSpeed":"fast","fighterEnemySpeed":99}';
      final settings = AppSettings.forTesting(storage);
      await settings.load();
      expect(settings.gameHealth, 50);
      expect(settings.fighterPlaneSpeed, 1.0);
      expect(settings.fighterEnemySpeed, fighterSpeedMax);
    });
  });
}
