import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'db.dart';
import 'importers.dart';
import 'models.dart';
import 'pronounceable_text.dart';
import 'translate_service.dart';
import 'tts.dart';

/// 我的词库：手动输入 / 文件导入 / 翻译补全 / 导出 / 查看删除。
class MyWordsPage extends StatefulWidget {
  const MyWordsPage({super.key});
  @override
  State<MyWordsPage> createState() => _MyWordsPageState();
}

class _MyWordsPageState extends State<MyWordsPage> {
  List<UserWord> _all = [];
  List<UserWord> _shown = [];
  final _queryCtrl = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _queryCtrl.addListener(_filter);
    _reload();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final w = await AppDb.userWords();
    if (!mounted) return;
    setState(() {
      _all = w;
      _filter();
    });
  }

  void _filter() {
    final q = _queryCtrl.text.trim().toLowerCase();
    setState(() {
      _shown = q.isEmpty
          ? _all
          : _all
              .where((w) =>
                  w.word.toLowerCase().contains(q) ||
                  w.translation.toLowerCase().contains(q))
              .toList();
    });
  }

  Future<void> _confirmImport(List<UserWord> words, String title) async {
    if (words.isEmpty) {
      _toast('没有识别到词条');
      return;
    }
    final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('确认导入'),
            content: Text('$title\n识别到 ${words.length} 个词条。\n'
                '导入后可在「我的词库」查看、删除、翻译。'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('导入')),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    final n = await AppDb.upsertUserWords(words);
    await _reload();
    _toast('已导入 $n 个词条');
  }

  Future<void> _manualInput() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('手动输入单词'),
            content: SizedBox(
              width: double.maxFinite,
              child: TextField(
                controller: ctrl,
                maxLines: 10,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: '一行一个词，支持：\napple\nbook,书\ndog,狗',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('导入')),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    await _confirmImport(Importers.fromWordsText(ctrl.text), '手动输入');
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'csv', 'json'],
      );
      if (picked.isEmpty) return;
      final path = picked.first.path;
      if (path == null) return;
      final content = await File(path).readAsString();
      final words =
          Importers.fromFile(path.split(Platform.pathSeparator).last, content);
      await _confirmImport(words, path.split(Platform.pathSeparator).last);
    } on UnsupportedError catch (e) {
      _toast(e.message ?? '不支持的文件格式');
    } catch (e) {
      _toast('读取文件失败：$e');
    }
  }

  Future<void> _export() async {
    if (_all.isEmpty) {
      _toast('还没有可导出的词条');
      return;
    }
    final json = Importers.exportJson(_all);
    final bytes = utf8.encode(json);
    try {
      final uri = await FilePicker.saveFile(
        dialogTitle: '导出我的词表',
        fileName: 'xiaohan_words.json',
        bytes: bytes,
        mimeType: 'application/json',
      );
      if (uri != null) {
        if (uri.scheme == 'file') await File.fromUri(uri).writeAsBytes(bytes);
        _toast('已导出到 ${uri.toString()}');
      }
    } catch (e) {
      await Clipboard.setData(ClipboardData(text: json));
      _toast('无法保存文件，JSON 已复制到剪贴板');
    }
  }

  /// 先用内置词库离线补齐，再对匹配不到的走免费在线接口。
  Future<void> _translatePending() async {
    final pending = _all.where((w) => w.translation.trim().isEmpty).toList();
    if (pending.isEmpty) {
      _toast('没有待翻译的词条');
      return;
    }
    setState(() => _busy = true);
    var offline = 0, online = 0, failed = 0;
    final svc = TranslateService();
    for (final w in pending) {
      final built = await AppDb.builtInTranslation(w.word);
      String? tr;
      if (built != null && built.isNotEmpty) {
        tr = built;
        offline++;
      } else {
        try {
          tr = await svc.translate(w.word);
          online++;
        } catch (_) {
          failed++;
        }
      }
      if (tr != null) {
        await AppDb.updateUserWord(w.copyWith(
          translation: tr,
          phonetic: w.phonetic.isEmpty
              ? (await AppDb.builtInPhonetic(w.word) ?? '')
              : w.phonetic,
          needTranslate: false,
        ));
      }
    }
    if (mounted) setState(() => _busy = false);
    await _reload();
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('翻译完成'),
        content: Text('内置词库补齐 $offline 个，在线翻译 $online 个，'
            '失败 $failed 个（保留原文并标记「待翻译」，可手动补释义）。'),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(c), child: const Text('知道了'))
        ],
      ),
    );
  }

  void _toast(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('我的词库')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _queryCtrl,
              decoration: InputDecoration(
                hintText: '搜索我的词（共 ${_all.length} 个）',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: _busy ? null : _manualInput,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('手动输入')),
              OutlinedButton.icon(
                  onPressed: _busy ? null : _pickFile,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: const Text('导入文件')),
              OutlinedButton.icon(
                  onPressed: _busy ? null : _translatePending,
                  icon: const Icon(Icons.translate_outlined),
                  label: const Text('翻译待译词')),
              OutlinedButton.icon(
                  onPressed: _export,
                  icon: const Icon(Icons.ios_share_outlined),
                  label: const Text('导出')),
            ]),
          ),
          if (_busy)
            const LinearProgressIndicator()
          else if (_shown.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _all.isEmpty ? '还没有导入的词。点上方「手动输入」或「导入文件」开始。' : '没有匹配的词',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _shown.length,
                itemBuilder: (c, i) =>
                    UserWordTile(_shown[i], onChanged: _reload),
              ),
            ),
        ]),
      );
}

class UserWordTile extends StatelessWidget {
  final UserWord word;
  final VoidCallback? onChanged;
  const UserWordTile(this.word, {super.key, this.onChanged});
  @override
  Widget build(BuildContext context) => ListTile(
        title: Row(children: [
          Expanded(
            child: PronounceableText(
              word.word,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (word.phonetic.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text('/${word.phonetic}/',
                  style: TextStyle(
                      fontSize: 12, color: Theme.of(context).hintColor)),
            ),
        ]),
        subtitle: Text('${word.firstMeaning}  · ${word.source}',
            maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await AppDb.deleteUserWord(word.word);
              onChanged?.call();
            },
          ),
        ]),
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) =>
                    UserWordDetailPage(word: word, onChanged: onChanged))),
      );
}

class UserWordDetailPage extends StatefulWidget {
  final UserWord word;
  final VoidCallback? onChanged;
  const UserWordDetailPage({super.key, required this.word, this.onChanged});
  @override
  State<UserWordDetailPage> createState() => _UserWordDetailPageState();
}

class _UserWordDetailPageState extends State<UserWordDetailPage> {
  late final TextEditingController _tr =
      TextEditingController(text: widget.word.translation);
  late final TextEditingController _note = TextEditingController();
  late UserWord _w = widget.word;
  bool _fav = false, _busy = false;

  @override
  void initState() {
    super.initState();
    AppDb.isFav(widget.word.word, 'word').then((v) {
      if (mounted) setState(() => _fav = v);
    });
    AppDb.getNote(widget.word.word).then((n) {
      if (mounted && n != null) setState(() => _note.text = n.text);
    });
  }

  @override
  void dispose() {
    _tr.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _w = _w.copyWith(
      translation: _tr.text.trim(),
      needTranslate: _tr.text.trim().isEmpty,
    );
    await AppDb.updateUserWord(_w);
    await AppDb.saveNote(widget.word.word, Note(text: _note.text));
    widget.onChanged?.call();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存')));
    }
  }

  Future<void> _translate() async {
    setState(() => _busy = true);
    final built = await AppDb.builtInTranslation(_w.word);
    String? tr;
    if (built != null && built.isNotEmpty) {
      tr = built;
    } else {
      try {
        tr = await TranslateService().translate(_w.word);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
    if (tr != null) {
      setState(() {
        _w = _w.copyWith(translation: tr, needTranslate: false);
        _tr.text = tr!;
      });
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: PronounceableText(_w.word),
          actions: [
            IconButton(
              icon: Icon(_fav ? Icons.star : Icons.star_outline,
                  color: _fav ? Colors.amber : null),
              onPressed: () async {
                final v = await AppDb.toggleFav(_w.word, 'word');
                if (mounted) setState(() => _fav = v);
              },
            ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          PronounceableText(
            _w.word,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Row(children: [
            if (_w.phonetic.isNotEmpty) Text('/${_w.phonetic}/'),
            const Spacer(),
            OutlinedButton.icon(
                onPressed: () => Speaker.speak(_w.word),
                icon: const Icon(Icons.volume_up, size: 18),
                label: const Text('美音')),
            const SizedBox(width: 8),
            OutlinedButton.icon(
                onPressed: () => Speaker.speak(_w.word, uk: true),
                icon: const Icon(Icons.volume_up, size: 18),
                label: const Text('英音')),
          ]),
          if (_w.needTranslate)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Chip(
                  avatar: Icon(Icons.translate, size: 16), label: Text('待翻译')),
            ),
          const Divider(height: 24),
          const Text('中文释义（可直接修改）',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
              controller: _tr,
              maxLines: 5,
              decoration: const InputDecoration(
                  hintText: '填写中文释义', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          OutlinedButton.icon(
              onPressed: _busy ? null : _translate,
              icon: const Icon(Icons.translate_outlined),
              label: const Text('翻译补全（先内置词库，再在线）')),
          const Divider(height: 24),
          const Text('我的笔记', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
              controller: _note,
              maxLines: 4,
              decoration: const InputDecoration(
                  hintText: '笔记、例句…', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text('保存')),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () async {
              await AppDb.deleteUserWord(_w.word);
              if (!context.mounted) return;
              Navigator.pop(context);
              widget.onChanged?.call();
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('删除这个词'),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
          ),
        ]),
      );
}
