import 'package:flutter/material.dart';

import 'pages.dart';
import 'pronounceable_text.dart';
import 'textbook_catalog.dart';

/// 其余词书：分类（中考/高考/四级…）→ 词书 → 全书词表。
class BookLibraryPage extends StatefulWidget {
  const BookLibraryPage({super.key});
  @override
  State<BookLibraryPage> createState() => _BookLibraryPageState();
}

class _BookLibraryPageState extends State<BookLibraryPage> {
  Future<TextbookCatalog>? _future;
  String? _category;

  @override
  void initState() {
    super.initState();
    _future = TextbookCatalog.load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('词书分类')),
        body: FutureBuilder<TextbookCatalog>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                  child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('词书目录加载失败：${snap.error}')));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final cat = snap.data!;
            if (cat.categories.isEmpty) {
              return const Center(child: Text('暂无词书数据'));
            }
            _category ??= cat.categories.first.id;
            final books = cat.categories
                .where((c) => c.id == _category)
                .expand((c) => c.books)
                .toList();
            return ListView(children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _category,
                  decoration: const InputDecoration(
                      labelText: '分类', border: OutlineInputBorder()),
                  items: [
                    for (final c in cat.categories)
                      DropdownMenuItem(
                          value: c.id,
                          child: PronounceableText(
                            '${c.name}（${c.books.length} 本）',
                          )),
                  ],
                  onChanged: (v) => setState(() => _category = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('共 ${books.length} 本词书',
                    style: const TextStyle(color: Colors.grey)),
              ),
              for (final b in books)
                ListTile(
                  leading: const Icon(Icons.auto_stories_outlined),
                  title: PronounceableText(b.title),
                  subtitle: Text('全书 · ${b.count} 词'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => UnitWordListPage(
                                unit:
                                    TextbookUnit(b.id, '全书', cat.bookWords(b)),
                                title: b.title,
                              ))),
                ),
            ]);
          },
        ),
      );
}
