import 'package:flutter/material.dart';
import 'db.dart';
import 'games/games_page.dart';
import 'pages.dart';
import 'user_words_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDb.init();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '晓寒词典',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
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
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _i, children: const [
          HomePage(), SearchPage(), GamesPage(), FavoritesPage(), MyWordsPage(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: (i) => setState(() => _i = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: '词库'),
            NavigationDestination(icon: Icon(Icons.search), label: '搜索'),
            NavigationDestination(icon: Icon(Icons.sports_esports_outlined), label: '游戏'),
            NavigationDestination(icon: Icon(Icons.star_outline), label: '收藏'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: '我的词库'),
          ],
        ),
      );
}
