import 'package:flutter/material.dart';
import 'db.dart';
import 'models.dart';
import 'tts.dart';

// ======================= 首页：分级词库 =======================
class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('晓寒词典')),
        body: ListView(children: [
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
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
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
  List<Phrase> _phrases = [];

  Future<void> _search(String q) async {
    final w = await AppDb.searchWords(q);
    final p = q.trim().isEmpty ? <Phrase>[] : await AppDb.phrases(q: q, limit: 30);
    if (!mounted) return;
    setState(() {
      _words = w;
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
          for (final w in _words) WordTile(w),
          if (_phrases.isNotEmpty)
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('短语', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final p in _phrases) PhraseTile(p),
        ]),
      );
}

// ======================= 收藏 =======================
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('收藏')),
        body: ValueListenableBuilder<int>(
          valueListenable: AppDb.favVersion,
          builder: (c, _, __) => FutureBuilder<List<dynamic>>(
            future: Future.wait([AppDb.favoriteWords(), AppDb.favoritePhrases()]),
            builder: (c, s) {
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final words = s.data![0] as List<Word>;
              final phrases = s.data![1] as List<Phrase>;
              if (words.isEmpty && phrases.isEmpty) {
                return const Center(child: Text('还没有收藏'));
              }
              return ListView(children: [
                for (final w in words) WordTile(w),
                for (final p in phrases) PhraseTile(p),
              ]);
            },
          ),
        ),
      );
}

// ======================= 列表项 =======================
class WordTile extends StatelessWidget {
  final Word w;
  const WordTile(this.w, {super.key});
  @override
  Widget build(BuildContext context) => ListTile(
        title: Row(children: [
          Flexible(child: Text(w.word, style: const TextStyle(fontWeight: FontWeight.w600))),
          if (w.phonetic.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text('/${w.phonetic}/',
                  style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor)),
            ),
        ]),
        subtitle: Text(w.firstMeaning, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
              icon: const Icon(Icons.volume_up_outlined),
              onPressed: () => Speaker.speak(w.word)),
          FavButton(item: w.word, kind: 'word'),
        ]),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => WordDetailPage(word: w))),
      );
}

class PhraseTile extends StatelessWidget {
  final Phrase p;
  const PhraseTile(this.p, {super.key});
  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(p.phrase, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(p.translation),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
              icon: const Icon(Icons.volume_up_outlined),
              onPressed: () => Speaker.speak(p.phrase)),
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
          title: Text(w.word),
          actions: [FavButton(item: w.word, kind: 'word')]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          color: _color == 0 ? null : Color(_color),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(w.word, style: Theme.of(context).textTheme.headlineLarge),
        ),
        const SizedBox(height: 8),
        Row(children: [
          if (w.phonetic.isNotEmpty) Text('/${w.phonetic}/', style: const TextStyle(fontSize: 18)),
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
              for (final t in tags) Chip(label: Text(tagLabels[t]!), visualDensity: VisualDensity.compact),
            ]),
          ),
        const Divider(height: 28),
        Text(w.translation, style: const TextStyle(fontSize: 16, height: 1.5)),
        if (w.definition.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(w.definition, style: TextStyle(color: Theme.of(context).hintColor, height: 1.4)),
        ],
        if (ex.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(ex),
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
                child: c == 0 ? const Icon(Icons.block, size: 16, color: Colors.grey) : null,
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
