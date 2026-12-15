import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';
import 'background_image.dart';
import 'background_surface.dart';
import 'crystal_theme.dart';
import 'share_service.dart';
import 'update_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _processingImage = false;

  Future<void> _pickBackground() async {
    if (_processingImage) return;
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.image,
      );
      if (picked.isEmpty) return;
      final path = picked.first.path;
      if (path == null) throw const FormatException('无法读取所选图片');
      setState(() => _processingImage = true);
      final resized = await prepareCustomBackground(path);
      await AppSettings.instance.setCustomBackground(resized);
      if (mounted) _toast('背景已更新并缩放保存');
    } catch (e) {
      if (mounted) _toast('更换背景失败：$e');
    } finally {
      if (mounted) setState(() => _processingImage = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final palette = CrystalPalette.values[settings.buttonPalette];
        return Scaffold(
          appBar: AppBar(title: const Text('设置')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              const _SectionTitle('水晶按钮'),
              Text(
                '配色与透明度会实时应用到下方预览和底部导航；形状可选直角或圆角。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(22),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.8)),
                ),
                child: Row(children: [
                  for (final item in const [
                    (Icons.menu_book, '词库'),
                    (Icons.search, '搜索'),
                    (Icons.star, '收藏'),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: CrystalButton(
                          label: item.$2,
                          icon: item.$1,
                          palette: palette,
                          opacity: settings.buttonOpacity,
                          rounded: settings.roundedButtons,
                          active: item.$2 == '收藏',
                          onTap: () {},
                          minHeight: 62,
                        ),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 18),
              const Text('配色方案', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              LayoutBuilder(builder: (context, constraints) {
                final width = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < CrystalPalette.values.length; i++)
                      SizedBox(
                        width: width,
                        child: CrystalButton(
                          label: CrystalPalette.values[i].name,
                          icon: settings.buttonPalette == i
                              ? Icons.check_rounded
                              : Icons.diamond_outlined,
                          palette: CrystalPalette.values[i],
                          opacity: settings.buttonOpacity,
                          rounded: settings.roundedButtons,
                          active: settings.buttonPalette == i,
                          onTap: () => settings.setButtonPalette(i),
                          minHeight: 50,
                        ),
                      ),
                  ],
                );
              }),
              const SizedBox(height: 18),
              const Text('形状', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: CrystalButton(
                    label: '圆角矩形',
                    icon: Icons.rounded_corner,
                    palette: palette,
                    opacity: settings.buttonOpacity,
                    rounded: true,
                    active: settings.roundedButtons,
                    onTap: () => settings.setRoundedButtons(true),
                    minHeight: 50,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CrystalButton(
                    label: '直角矩形',
                    icon: Icons.crop_square,
                    palette: palette,
                    opacity: settings.buttonOpacity,
                    rounded: false,
                    active: !settings.roundedButtons,
                    onTap: () => settings.setRoundedButtons(false),
                    minHeight: 50,
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              _SliderLabel(
                label: '按钮不透明度',
                value: settings.buttonOpacity,
              ),
              Slider(
                value: settings.buttonOpacity,
                divisions: 100,
                label: '${(settings.buttonOpacity * 100).round()}%',
                onChanged: settings.setButtonOpacity,
              ),
              const Divider(height: 36),
              const _SectionTitle('App 背景'),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 170,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Color(0xFFF4F7FB)),
                      Opacity(
                        opacity: settings.backgroundOpacity,
                        child: BackgroundPicture(
                          path: settings.customBackgroundPath,
                        ),
                      ),
                      ColoredBox(
                        color: Colors.white.withValues(
                          alpha: 0.18 + (1 - settings.backgroundOpacity) * 0.14,
                        ),
                      ),
                      Center(
                        child: CrystalButton(
                          label: '背景实时预览',
                          icon: Icons.wallpaper_outlined,
                          palette: palette,
                          opacity: settings.buttonOpacity,
                          rounded: settings.roundedButtons,
                          onTap: null,
                          minHeight: 46,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _SliderLabel(
                label: '背景不透明度',
                value: settings.backgroundOpacity,
              ),
              Slider(
                value: settings.backgroundOpacity,
                divisions: 100,
                label: '${(settings.backgroundOpacity * 100).round()}%',
                onChanged: settings.setBackgroundOpacity,
              ),
              Row(children: [
                Expanded(
                  child: CrystalButton(
                    label: _processingImage ? '正在处理…' : '选择本地图片',
                    icon: Icons.photo_library_outlined,
                    palette: palette,
                    opacity: settings.buttonOpacity,
                    rounded: settings.roundedButtons,
                    onTap: _processingImage ? null : _pickBackground,
                    minHeight: 52,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CrystalButton(
                    label: '恢复默认背景',
                    icon: Icons.restore,
                    palette: palette,
                    opacity: settings.buttonOpacity,
                    rounded: settings.roundedButtons,
                    onTap: settings.restoreDefaultBackground,
                    minHeight: 52,
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Text(
                '相册图片会先缩放到长边不超过 1600 像素，再保存在 App 私有目录。读取失败时会继续使用默认背景。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Divider(height: 36),
              const _SectionTitle('游戏设置'),
              Text(
                '所有游戏均为每局制：血量耗尽本局结束；无限提示随时可用。雷霆战机需输入正确单词才会启动并开火。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              const Text('每局血量（三档可调）',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(children: [
                for (final hp in gameHealthOptions)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: CrystalButton(
                        label: '$hp 血',
                        icon: settings.gameHealth == hp
                            ? Icons.check_rounded
                            : Icons.favorite_border,
                        palette: palette,
                        opacity: settings.buttonOpacity,
                        rounded: settings.roundedButtons,
                        active: settings.gameHealth == hp,
                        onTap: () => settings.setGameHealth(hp),
                        minHeight: 46,
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 14),
              const Text('雷霆战机速度',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              _SpeedSlider(
                label: '战机移动',
                value: settings.fighterPlaneSpeed,
                onChanged: settings.setFighterPlaneSpeed,
              ),
              _SpeedSlider(
                label: '敌机下落',
                value: settings.fighterEnemySpeed,
                onChanged: settings.setFighterEnemySpeed,
              ),
              _SpeedSlider(
                label: '子弹飞行',
                value: settings.fighterBulletSpeed,
                onChanged: settings.setFighterBulletSpeed,
              ),
              const Divider(height: 36),
              const _SectionTitle('一键分享'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.share),
                title: const Text('分享到微信 / QQ / 抖音'),
                subtitle: const Text('优先打开对应 App，未安装时降级为系统分享'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showShareSheet(context),
              ),
              const Divider(height: 36),
              const _SectionTitle('帮助'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.system_update_alt_rounded),
                title: const Text('检查更新（热更新）'),
                subtitle: const Text('下载已签名 APK 并由系统覆盖安装'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const UpdatePage()),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.folder_special_outlined),
                title: const Text('收藏与文件夹使用说明'),
                subtitle: const Text('新建、嵌套、移动、重命名与安全删除'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FavoriteHelpPage()),
                ),
              ),
              const _SectionTitle('关于作者'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.alternate_email),
                title: const Text('作者联系方式'),
                subtitle: const Text('QQ 710013903'),
                trailing: const Icon(Icons.copy_rounded),
                onTap: () async {
                  await Clipboard.setData(
                    const ClipboardData(text: '710013903'),
                  );
                  if (mounted) _toast('已复制作者 QQ：710013903');
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      );
}

class _SliderLabel extends StatelessWidget {
  final String label;
  final double value;
  const _SliderLabel({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child:
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        Text('${(value * 100).round()}%'),
      ]);
}

class _SpeedSlider extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  const _SpeedSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            Text('${value.toStringAsFixed(1)}x'),
          ]),
          Slider(
            value: value,
            min: fighterSpeedMin,
            max: fighterSpeedMax,
            divisions: 15,
            label: '${value.toStringAsFixed(1)}x',
            onChanged: onChanged,
          ),
        ],
      );
}

class FavoriteHelpPage extends StatelessWidget {
  const FavoriteHelpPage({super.key});

  static const points = [
    ('新建与嵌套', '在「收藏」页点“新建文件夹”。进入任意文件夹后继续点“新建文件夹”，就能创建不限层级的子文件夹。'),
    ('移动收藏', '在收藏条目的菜单选择“移动到…”，可移入任意文件夹，也可移回根目录或“未分类”。'),
    ('返回多层目录', '顶部面包屑显示当前位置；点任意一级可直接返回。系统返回键从文件夹逐级退回。'),
    ('重命名', '打开一个文件夹后，点顶部“重命名”。同一级不允许重名，名称最多 60 个字符。'),
    ('安全删除', '删除前会再次确认并统计子文件夹与收藏。删除目录不会删除收藏：其中的收藏会移到被删目录的上一级，根目录下的收藏则回到“未分类”。'),
    ('迁移与备份', '旧版本收藏升级后位于根目录，不会丢失。收藏与目录保存在本机 user.db；卸载 App 或清除应用数据会删除它们。'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('收藏与文件夹说明')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              '完整说明也随仓库保存在 docs/favorites.md。',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            for (final point in points)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(
                    point.$1,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(point.$2),
                ),
              ),
          ],
        ),
      );
}
