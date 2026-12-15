import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_settings.dart';
import 'background_surface.dart';
import 'crystal_theme.dart';
import 'db.dart';
import 'games/games_page.dart';
import 'pages.dart';
import 'user_words_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 全屏铺底：内容（含背景图）延伸到状态栏后面，去掉顶部状态栏白边。
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  ));
  await AppDb.init();
  await AppSettings.instance.load();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '晓寒词典',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          useMaterial3: true,
          scaffoldBackgroundColor: Colors.transparent,
          appBarTheme: AppBarTheme(
            backgroundColor: Colors.white.withValues(alpha: 0.72),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
          ),
        ),
        builder: (context, child) => AppBackground(child: child),
        home: const Shell(),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: AppSettings.instance,
        builder: (context, _) => Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: IndexedStack(index: _i, children: const [
            HomePage(),
            SearchPage(),
            GamesPage(),
            FavoritesPage(),
            MyWordsPage(),
          ]),
          bottomNavigationBar: _CrystalNavigation(
            selected: _i,
            onSelected: (i) => setState(() => _i = i),
          ),
        ),
      );
}

class _CrystalNavigation extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelected;
  const _CrystalNavigation({
    required this.selected,
    required this.onSelected,
  });

  static const _items = [
    (Icons.menu_book_outlined, '词库'),
    (Icons.search, '搜索'),
    (Icons.sports_esports_outlined, '游戏'),
    (Icons.star_outline, '收藏'),
    (Icons.person_outline, '我的词库'),
  ];

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final palette = CrystalPalette.values[settings.buttonPalette];
    return SafeArea(
      top: false,
      child: Padding(
        // 底部间距交给 SafeArea 处理手势导航区，不再额外留白。
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 0),
        child: Row(
          // 导航图标整体水平居中，窄屏自适应收缩、宽屏不拉散。
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _items.length; i++)
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 108),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: CrystalButton(
                      label: _items[i].$2,
                      icon: _items[i].$1,
                      palette: palette,
                      opacity: settings.buttonOpacity,
                      rounded: settings.roundedButtons,
                      active: selected == i,
                      onTap: () => onSelected(i),
                      minHeight: 54,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
