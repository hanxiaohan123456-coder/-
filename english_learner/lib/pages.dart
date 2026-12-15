import 'package:flutter/material.dart';
import 'book_library_page.dart';
import 'db.dart';
import 'favorite_store.dart';
import 'games/games_page.dart';
import 'materials_page.dart';
import 'models.dart';
import 'pronounceable_text.dart';
import 'settings_page.dart';
import 'shadowing_page.dart';
import 'textbook_catalog.dart';
import 'tts.dart';
import 'user_words_page.dart';

// ======================= 首页：分级词库 =======================
class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('晓寒词典'),
          actions: [
            IconButton(
              tooltip: '设置',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              ),
            ),
          ],
        ),
        body: ListView(children: [
          ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text('教材词库（按出版社）'),
            subtitle: const Text('出版社 → 年级 → 册 → 单元'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const TextbookPage())),
          ),
          ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text('词书（分类浏览）'),
            subtitle: const Text('中考 / 高考 / 四六级 / 考研 / 雅思…'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const BookLibraryPage())),
          ),
          ListTile(
            leading: const Icon(Icons.local_library_outlined),
            title: const Text('初中英语资料'),
            subtitle: const Text('课文 · 重点讲解 · 语法解释 · 课间练习'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const MaterialsHomePage())),
          ),
          ListTile(
            leading: const Icon(Icons.mic_none_outlined),
            title: const Text('发音跟读练习'),
            subtitle: const Text('听原音 → 录音 → 回放对比'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final words = await AppDb.wordsByLevel('primary', limit: 20);
              if (!context.mounted) return;
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ShadowingPage(words: words)));
            },
          ),
          const Divider(height: 1),
          for (final l in levels)
            FutureBuilder<int>(
              future: AppDb.countByLevel(l.key),
              builder: (c, s) => ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(l.label),
                subtitle: Text(s.hasData ? '${s.data} 词' : ''),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => WordListPage(level: l))),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.format_quote),
            title: const Text('常用短语'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const PhraseListPage())),
          ),
        ]),
      );
}

// ======================= 教材词库：四级级联选择 =======================
class TextbookPage extends StatefulWidget {
  const TextbookPage({super.key});
  @override
  State<TextbookPage> createState() => _TextbookPageState();
}

class _TextbookPageState extends State<TextbookPage> {
  Future<TextbookCatalog>? _future;
  String? _pub, _grade, _vol;

  @override
  void initState() {
    super.initState();
    _future = TextbookCatalog.load();
  }

  List<DropdownMenuItem<String>> _items(
          Iterable<String> ids, Iterable<String> labels) =>
      [
        for (var i = 0; i < ids.length; i++)
          DropdownMenuItem(
            value: ids.elementAt(i),
            child: PronounceableText(labels.elementAt(i), dense: true),
          ),
      ];

  Widget _dropdown(String label, String? value,
      List<DropdownMenuItem<String>> items, void Function(String?) onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(children: [
        SizedBox(
            width: 56,
            child: Text(label, style: const TextStyle(color: Colors.grey))),
        Expanded(
          child: DropdownButtonFormField<String>(
            isExpanded: true,
            value: value,
            hint: const Text('请选择'),
            items: items,
            onChanged: items.isEmpty ? null : onChanged,
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('教材词库')),
        body: FutureBuilder<TextbookCatalog>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                  child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('教材词库加载失败，请回到分级词库查看。\n${snap.error}',
                    textAlign: TextAlign.center),
              ));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final cat = snap.data!;
            if (cat.publishers.isEmpty) {
              return const Center(child: Text('暂无教材数据，请回到分级词库查看。'));
            }
            _pub ??= cat.publishers.first.id;
            final grades = cat.gradesOf(_pub!);
            if (_grade == null || grades.every((g) => g.id != _grade)) {
              _grade = grades.isEmpty ? null : grades.first.id;
            }
            final vols = _grade == null
                ? <TextbookVolume>[]
                : cat.volumesOf(_pub!, _grade!);
            if (_vol == null || vols.every((v) => v.id != _vol)) {
              _vol = vols.isEmpty ? null : vols.first.id;
            }
            final units = _vol == null
                ? <TextbookUnit>[]
                : cat.unitsOf(_pub!, _grade!, _vol!);

            return ListView(children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text('选择教材',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              _dropdown(
                  '出版社',
                  _pub,
                  _items(cat.publishers.map((p) => p.id),
                      cat.publishers.map((p) => p.name)),
                  (v) => setState(() {
                        _pub = v;
                        _grade = null;
                        _vol = null;
                      })),
              _dropdown(
                  '年级',
                  _grade,
                  _items(grades.map((g) => g.id), grades.map((g) => g.label)),
                  (v) => setState(() {
                        _grade = v;
                        _vol = null;
                      })),
              _dropdown(
                  '册',
                  _vol,
                  _items(vols.map((v) => v.id), vols.map((v) => v.label)),
                  (v) => setState(() => _vol = v)),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child:
                    Text('单元', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              if (units.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(16),
                    child:
                        Text('该册暂无单元数据', style: TextStyle(color: Colors.grey))),
              for (final u in units)
                ListTile(
                  leading: const Icon(Icons.bookmark_border),
                  title: PronounceableText(u.label),
                  subtitle: Text('${u.words.length} 词'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => UnitWordListPage(
                                unit: u,
                                title:
                                    '${cat.publishers.firstWhere((p) => p.id == _pub).name} · '
                                    '${grades.firstWhere((g) => g.id == _grade).label} · '
                                    '${vols.firstWhere((v) => v.id == _vol).label} · ${u.label}',
                              ))),
                ),
            ]);
          },
        ),
      );
}

// ======================= 单元词表（搜索 + 进游戏） =======================
class UnitWordListPage extends StatefulWidget {
  final TextbookUnit unit;
  final String title;
  const UnitWordListPage({super.key, required this.unit, required this.title});
  @override
  State<UnitWordListPage> createState() => _UnitWordListPageState();
}

class _UnitWordListPageState extends State<UnitWordListPage> {
  List<Word> _all = [];
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    AppDb.wordsByNames(widget.unit.words).then((w) {
      if (!mounted) return;
      setState(() {
        _all = w;
        _loading = false;
      });
    });
  }

  List<Word> get _shown {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _all;
    return _all
        .where((w) =>
            w.word.toLowerCase().contains(q) ||
            w.translation.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: PronounceableText(
            widget.title,
            style: const TextStyle(fontSize: 16),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.mic_none_outlined),
              tooltip: '跟读练习',
              onPressed: _all.isEmpty
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ShadowingPage(
                                words: _shown.isNotEmpty ? _shown : _all,
                                title: '跟读 · ${widget.unit.label}',
                              ))),
            ),
            IconButton(
              icon: const Icon(Icons.sports_esports_outlined),
              tooltip: '用本单元单词玩游戏',
              onPressed: _all.isEmpty
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => GamesPage(
                                unitNames: widget.unit.words,
                                unitLabel: widget.title,
                              ))),
            ),
          ],
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: InputDecoration(
                hintText: '在本单元中搜索（${widget.unit.words.length} 词）',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _shown.isEmpty
                    ? const Center(child: Text('没有匹配的单词'))
                    : ListView.builder(
                        itemCount: _shown.length,
                        itemBuilder: (c, i) => WordTile(_shown[i]),
                      ),
          ),
        ]),
      );
}

// ======================= 单词列表（分页） =======================
class WordListPage extends StatefulWidget {
  final Level level;
  const WordListPage({super.key, required this.level});
  @override
  State<WordListPage> createState() => _WordListPageState();
}

class _WordListPageState extends State<WordListPage> {
  final _items = <Word>[];
  final _ctrl = ScrollController();
  bool _loading = false, _done = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() {
      if (_ctrl.position.pixels > _ctrl.position.maxScrollExtent - 300) _load();
    });
    _load();
  }

  Future<void> _load() async {
    if (_loading || _done) return;
    _loading = true;
    final r = await AppDb.wordsByLevel(widget.level.key, offset: _items.length);
    if (!mounted) return;
    setState(() {
      _items.addAll(r);
      if (r.length < 50) _done = true;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.level.label)),
        body: ListView.builder(
          controller: _ctrl,
          itemCount: _items.length,
          itemBuilder: (c, i) => WordTile(_items[i]),
        ),
      );
}

// ======================= 短语列表 =======================
class PhraseListPage extends StatelessWidget {
  const PhraseListPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('常用短语')),
        body: FutureBuilder<List<Phrase>>(
          future: AppDb.phrases(),
          builder: (c, s) {
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(children: [for (final p in s.data!) PhraseTile(p)]);
          },
        ),
      );
}

// ======================= 搜索 =======================
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  List<Word> _words = [];
  List<UserWord> _userWords = [];
  List<Phrase> _phrases = [];
  String _lastQuery = '';

  Future<void> _search(String q) async {
    _lastQuery = q;
    final w = await AppDb.searchWords(q);
    final u = await AppDb.searchUserWords(q);
    final p =
        q.trim().isEmpty ? <Phrase>[] : await AppDb.phrases(q: q, limit: 30);
    if (!mounted) return;
    setState(() {
      _words = w;
      _userWords = u;
      _phrases = p;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: TextField(
            decoration: const InputDecoration(
                hintText: '输入英文或中文搜索', border: InputBorder.none),
            onChanged: _search,
          ),
        ),
        body: ListView(children: [
          if (_words.isNotEmpty)
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('内置词库',
                    style: TextStyle(fontWeight: FontWeight.bold))),
          for (final w in _words) WordTile(w),
          if (_userWords.isNotEmpty)
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('我的词库',
                    style: TextStyle(fontWeight: FontWeight.bold))),
          for (final w in _userWords)
            UserWordTile(w, onChanged: () => _search(_lastQuery)),
          if (_phrases.isNotEmpty)
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child:
                    Text('短语', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final p in _phrases) PhraseTile(p),
        ]),
      );
}

// ======================= 收藏 =======================
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  int? _folderId;
  List<FavoriteFolder> _folders = [];
  List<FavoriteRecord> _records = [];
  final Map<String, Word> _words = {};
  final Map<String, Phrase> _phrases = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    AppDb.favVersion.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    AppDb.favVersion.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final folders = await AppDb.favoriteFolders();
    if (_folderId != null && !folders.any((folder) => folder.id == _folderId)) {
      _folderId = null;
    }
    final records = await AppDb.favoriteRecords(_folderId);
    final allWords = await AppDb.favoriteWords();
    final allPhrases = await AppDb.favoritePhrases();
    if (!mounted) return;
    setState(() {
      _folders = folders;
      _records = records;
      _words
        ..clear()
        ..addEntries(
          allWords.map((word) => MapEntry(word.word.toLowerCase(), word)),
        );
      _phrases
        ..clear()
        ..addEntries(
          allPhrases.map((phrase) => MapEntry(phrase.phrase, phrase)),
        );
      _loading = false;
    });
  }

  void _goFolder(int? id) {
    setState(() {
      _folderId = id;
      _loading = true;
    });
    _reload();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createFolder() async {
    final name = await _askFolderName(title: '新建文件夹');
    if (name == null) return;
    try {
      await AppDb.createFavoriteFolder(name, parentId: _folderId);
      _toast('已新建文件夹“$name”');
    } catch (e) {
      _toast(_cleanError(e));
    }
  }

  Future<void> _renameFolder(FavoriteFolder folder) async {
    final name = await _askFolderName(title: '重命名文件夹', initial: folder.name);
    if (name == null || name == folder.name) return;
    try {
      await AppDb.renameFavoriteFolder(folder.id, name);
      _toast('已重命名为“$name”');
    } catch (e) {
      _toast(_cleanError(e));
    }
  }

  Future<void> _deleteFolder(FavoriteFolder folder) async {
    final descendantIds = <int>{folder.id};
    final nodes = flattenFavoriteFolders(_folders, parentId: folder.id);
    descendantIds.addAll(nodes.map((node) => node.folder.id));
    final allRecords = await AppDb.allFavoriteRecords();
    final affected = allRecords
        .where((record) =>
            record.folderId != null && descendantIds.contains(record.folderId))
        .length;
    if (!mounted) return;
    final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('删除文件夹？'),
            content: Text(
              '将删除“${folder.name}”及其中 ${nodes.length} 个子文件夹。\n\n'
              '收藏不会被删除：其中 $affected 个收藏将移到'
              '${folder.parentId == null ? '根目录的“未分类”' : '上一级文件夹'}。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('删除并保留收藏'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    final parent = folder.parentId;
    try {
      final moved = await AppDb.deleteFavoriteFolderSafely(folder.id);
      if (_folderId == folder.id) _folderId = parent;
      await _reload();
      _toast('文件夹已删除，$moved 个收藏已移到上一级');
    } catch (e) {
      _toast(_cleanError(e));
    }
  }

  Future<void> _move(FavoriteRecord record) async {
    final nodes = flattenFavoriteFolders(_folders);
    final choice = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('移动到…'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.inbox_outlined),
                title: const Text('未分类（根目录）'),
                selected: record.folderId == null,
                trailing: record.folderId == null
                    ? const Icon(Icons.check, size: 18)
                    : null,
                onTap: () => Navigator.pop(dialogContext, 0),
              ),
              const Divider(),
              for (final node in nodes)
                ListTile(
                  contentPadding: EdgeInsets.only(
                    left: 16 + node.depth * 20,
                    right: 16,
                  ),
                  leading: const Icon(Icons.folder_outlined, size: 21),
                  title: Text(node.path),
                  selected: record.folderId == node.folder.id,
                  trailing: record.folderId == node.folder.id
                      ? const Icon(Icons.check, size: 18)
                      : null,
                  onTap: () => Navigator.pop(dialogContext, node.folder.id),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, -1),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (choice == null || choice < 0) return;
    final target = choice == 0 ? null : choice;
    if (target == record.folderId) return;
    try {
      await AppDb.moveFavorite(record.item, record.kind, target);
      _toast(target == null ? '已移到未分类' : '已移入所选文件夹');
    } catch (e) {
      _toast(_cleanError(e));
    }
  }

  Future<void> _removeFavorite(FavoriteRecord record) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('取消收藏？'),
            content: Text('“${record.item}”会从收藏中移除，词库正文不受影响。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('保留'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('取消收藏'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    await AppDb.removeFavorite(record.item, record.kind);
  }

  Future<String?> _askFolderName({
    required String title,
    String initial = '',
  }) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(
            labelText: '文件夹名称',
            hintText: '例如：中考高频 / 易混淆',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) return null;
    return result;
  }

  String _cleanError(Object error) {
    final text = error.toString();
    return text.replaceFirst('Bad state: ', '');
  }

  @override
  Widget build(BuildContext context) {
    final chain = favoriteFolderChain(_folders, _folderId);
    final current = chain.isEmpty ? null : chain.last;
    final children =
        _folders.where((folder) => folder.parentId == _folderId).toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    final favoriteTiles = <Widget>[];
    for (final record in _records) {
      if (record.kind == 'word') {
        final word = _words[record.item.toLowerCase()];
        if (word == null) continue;
        favoriteTiles.add(Card(
          child: ListTile(
            title: PronounceableText(
              word.word,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              word.firstMeaning,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _FavoriteMenu(
              onMove: () => _move(record),
              onRemove: () => _removeFavorite(record),
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WordDetailPage(word: word),
              ),
            ),
          ),
        ));
      } else if (record.kind == 'phrase') {
        final phrase = _phrases[record.item];
        if (phrase == null) continue;
        favoriteTiles.add(Card(
          child: ListTile(
            title: PronounceableText(
              phrase.phrase,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              phrase.translation,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _FavoriteMenu(
              onMove: () => _move(record),
              onRemove: () => _removeFavorite(record),
            ),
          ),
        ));
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('收藏'),
        actions: [
          IconButton(
            tooltip: '新建文件夹',
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: _createFolder,
          ),
          if (current != null) ...[
            IconButton(
              tooltip: '重命名文件夹',
              icon: const Icon(Icons.drive_file_rename_outline),
              onPressed: () => _renameFolder(current),
            ),
            IconButton(
              tooltip: '删除文件夹',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteFolder(current),
            ),
          ],
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            children: [
              ActionChip(
                avatar: const Icon(Icons.star_outline, size: 17),
                label: const Text('收藏'),
                onPressed: () => _goFolder(null),
              ),
              for (final folder in chain) ...[
                const Icon(Icons.chevron_right, size: 18),
                ActionChip(
                  label: PronounceableText(folder.name, dense: true),
                  onPressed: () => _goFolder(folder.id),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : children.isEmpty && _records.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.folder_open_outlined, size: 48),
                          const SizedBox(height: 10),
                          Text(_folderId == null ? '还没有收藏或文件夹' : '这个文件夹是空的'),
                          const SizedBox(height: 6),
                          const Text(
                            '可用右上角新建文件夹；收藏条目菜单可移动。',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(8, 2, 8, 12),
                      children: [
                        for (final folder in children)
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.folder_rounded,
                                  color: Color(0xFFF0A83A)),
                              title: PronounceableText(
                                folder.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                '${_folders.where((item) => item.parentId == folder.id).length} 个子文件夹',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _goFolder(folder.id),
                              onLongPress: () => _renameFolder(folder),
                            ),
                          ),
                        ...favoriteTiles,
                      ],
                    ),
        ),
      ]),
    );
  }
}

class _FavoriteMenu extends StatelessWidget {
  final VoidCallback onMove;
  final VoidCallback onRemove;
  const _FavoriteMenu({required this.onMove, required this.onRemove});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: '收藏操作',
        onSelected: (value) => value == 'move' ? onMove() : onRemove(),
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'move',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.drive_file_move_outline),
              title: Text('移动到…'),
            ),
          ),
          PopupMenuItem(
            value: 'remove',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.star_outline),
              title: Text('取消收藏'),
            ),
          ),
        ],
      );
}

// ======================= 列表项 =======================
class WordTile extends StatelessWidget {
  final Word w;
  const WordTile(this.w, {super.key});
  @override
  Widget build(BuildContext context) => ListTile(
        title: Row(children: [
          Expanded(
            child: PronounceableText(
              w.word,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (w.phonetic.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text('/${w.phonetic}/',
                  style: TextStyle(
                      fontSize: 13, color: Theme.of(context).hintColor)),
            ),
        ]),
        subtitle:
            Text(w.firstMeaning, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          FavButton(item: w.word, kind: 'word'),
        ]),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => WordDetailPage(word: w))),
      );
}

class PhraseTile extends StatelessWidget {
  final Phrase p;
  const PhraseTile(this.p, {super.key});
  @override
  Widget build(BuildContext context) => ListTile(
        title: PronounceableText(
          p.phrase,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(p.translation),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          FavButton(item: p.phrase, kind: 'phrase'),
        ]),
      );
}

class FavButton extends StatefulWidget {
  final String item, kind;
  const FavButton({super.key, required this.item, required this.kind});
  @override
  State<FavButton> createState() => _FavButtonState();
}

class _FavButtonState extends State<FavButton> {
  bool _fav = false;
  @override
  void initState() {
    super.initState();
    AppDb.isFav(widget.item, widget.kind).then((v) {
      if (mounted) setState(() => _fav = v);
    });
  }

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(_fav ? Icons.star : Icons.star_outline,
            color: _fav ? Colors.amber : null),
        onPressed: () async {
          final v = await AppDb.toggleFav(widget.item, widget.kind);
          if (mounted) setState(() => _fav = v);
        },
      );
}

// ======================= 单词详情 + 标注 =======================
class WordDetailPage extends StatefulWidget {
  final Word word;
  const WordDetailPage({super.key, required this.word});
  @override
  State<WordDetailPage> createState() => _WordDetailPageState();
}

class _WordDetailPageState extends State<WordDetailPage> {
  final _noteCtrl = TextEditingController();
  int _mastery = 0, _color = 0;
  static const _colors = [0, 0xFFFFF59D, 0xFFC8E6C9, 0xFFF8BBD0, 0xFFBBDEFB];
  static const _masteryLabels = ['陌生', '模糊', '已掌握'];

  @override
  void initState() {
    super.initState();
    AppDb.getNote(widget.word.word).then((n) {
      if (!mounted || n == null) return;
      setState(() {
        _noteCtrl.text = n.text;
        _mastery = n.mastery;
        _color = n.color;
      });
    });
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await AppDb.saveNote(widget.word.word,
        Note(text: _noteCtrl.text, color: _color, mastery: _mastery));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存标注')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.word;
    final tags = w.tags.split(' ').where(tagLabels.containsKey).toList();
    final ex = formatExchange(w.exchange);
    return Scaffold(
      appBar: AppBar(
          title: PronounceableText(w.word),
          actions: [FavButton(item: w.word, kind: 'word')]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          color: _color == 0 ? null : Color(_color),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: PronounceableText(
            w.word,
            style: Theme.of(context).textTheme.headlineLarge,
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          if (w.phonetic.isNotEmpty)
            Text('/${w.phonetic}/', style: const TextStyle(fontSize: 18)),
          const Spacer(),
          OutlinedButton.icon(
              onPressed: () => Speaker.speak(w.word),
              icon: const Icon(Icons.volume_up, size: 18),
              label: const Text('美音')),
          const SizedBox(width: 8),
          OutlinedButton.icon(
              onPressed: () => Speaker.speak(w.word, uk: true),
              icon: const Icon(Icons.volume_up, size: 18),
              label: const Text('英音')),
        ]),
        if (tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 6, children: [
              for (final t in tags)
                Chip(
                    label: Text(tagLabels[t]!),
                    visualDensity: VisualDensity.compact),
            ]),
          ),
        const Divider(height: 28),
        Text(w.translation, style: const TextStyle(fontSize: 16, height: 1.5)),
        if (w.definition.isNotEmpty) ...[
          const SizedBox(height: 12),
          PronounceableText(
            w.definition,
            style: TextStyle(color: Theme.of(context).hintColor, height: 1.4),
          ),
        ],
        if (ex.isNotEmpty) ...[
          const SizedBox(height: 12),
          PronounceableText(ex),
        ],
        const Divider(height: 32),
        const Text('我的标注', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (var i = 0; i < 3; i++)
            ChoiceChip(
                label: Text(_masteryLabels[i]),
                selected: _mastery == i,
                onSelected: (_) => setState(() => _mastery = i)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          const Text('高亮  '),
          for (final c in _colors)
            GestureDetector(
              onTap: () => setState(() => _color = c),
              child: Container(
                margin: const EdgeInsets.only(right: 10),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: c == 0 ? null : Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(
                      width: _color == c ? 2.5 : 1,
                      color: _color == c ? Colors.indigo : Colors.grey),
                ),
                child: c == 0
                    ? const Icon(Icons.block, size: 16, color: Colors.grey)
                    : null,
              ),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _noteCtrl,
          maxLines: 4,
          decoration: const InputDecoration(
              hintText: '写下你的笔记、例句、记忆方法…', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _save, child: const Text('保存标注')),
      ]),
    );
  }
}
