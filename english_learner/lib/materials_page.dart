import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'db.dart';
import 'materials_models.dart';
import 'pages.dart';
import 'pronounceable_text.dart';
import 'tts.dart';

class MaterialsHomePage extends StatefulWidget {
  const MaterialsHomePage({super.key});

  @override
  State<MaterialsHomePage> createState() => _MaterialsHomePageState();
}

class _MaterialsHomePageState extends State<MaterialsHomePage> {
  late final Future<MaterialsLibrary> _future = MaterialsLibrary.load();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('初中英语资料')),
        body: FutureBuilder<MaterialsLibrary>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('课程资料加载失败：${snapshot.error}'),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final library = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _SourceNotice(library: library),
                for (final grade in library.grades)
                  ExpansionTile(
                    initiallyExpanded: grade == library.grades.first,
                    leading: const Icon(Icons.school_outlined),
                    title: Text(grade,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    children: [
                      for (final volume in library.volumesForGrade(grade))
                        ListTile(
                          leading: const Icon(Icons.menu_book_outlined),
                          title: PronounceableText(volume.label),
                          subtitle: Text(
                            '${volume.lessons.length} 课时 · '
                            '${volume.lessons.fold<int>(0, (n, l) => n + l.articles.length)} 篇课文',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MaterialVolumePage(
                                library: library,
                                volume: volume,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      );
}

class _SourceNotice extends StatelessWidget {
  final MaterialsLibrary library;
  const _SourceNotice({required this.library});

  @override
  Widget build(BuildContext context) {
    final stats = library.stats;
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('人教版初中英语 · 离线资料',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text('七至九年级 · 课文 / 重点讲解 / 语法解释 / 课间练习'),
          const SizedBox(height: 8),
          Text(
            '${stats['lessons'] ?? 0} 课时 · ${stats['articles'] ?? 0} 篇课文 · '
            '${stats['practiceQuestions'] ?? 0} 道专项题 · ${stats['essays'] ?? 0} 篇范文',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Divider(height: 22),
          Text(
            '来源：${library.sourceName}\n${library.contentLicense}\n${library.usage}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ]),
      ),
    );
  }
}

class MaterialVolumePage extends StatelessWidget {
  final MaterialsLibrary library;
  final MaterialVolume volume;
  const MaterialVolumePage(
      {super.key, required this.library, required this.volume});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: PronounceableText(volume.label)),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (var index = 0; index < volume.lessons.length; index++)
              Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: PronounceableText(volume.lessons[index].label),
                  subtitle: Text(
                    '${volume.lessons[index].articles.length} 篇课文 · '
                    '${volume.lessons[index].questions.length} 道阅读练习 · '
                    '${volume.lessons[index].keyPoints.length} 个讲解点',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MaterialLessonPage(
                        library: library,
                        volume: volume,
                        lesson: volume.lessons[index],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class MaterialLessonPage extends StatelessWidget {
  final MaterialsLibrary library;
  final MaterialVolume volume;
  final MaterialLesson lesson;
  const MaterialLessonPage({
    super.key,
    required this.library,
    required this.volume,
    required this.lesson,
  });

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: PronounceableText(lesson.label,
                maxLines: 2, overflow: TextOverflow.ellipsis),
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(icon: Icon(Icons.article_outlined), text: '课文'),
              Tab(icon: Icon(Icons.lightbulb_outline), text: '重点讲解'),
              Tab(icon: Icon(Icons.rule), text: '语法解释'),
              Tab(icon: Icon(Icons.quiz_outlined), text: '课间练习'),
            ]),
          ),
          body: TabBarView(children: [
            _ReadingTab(lesson: lesson),
            _KeyPointsTab(lesson: lesson),
            _GrammarTab(
              lesson: lesson,
              guide: library.grammarGuides[lesson.grammarGuideId],
            ),
            _PracticeTab(library: library, lesson: lesson),
          ]),
        ),
      );
}

class _ReadingTab extends StatelessWidget {
  final MaterialLesson lesson;
  const _ReadingTab({required this.lesson});

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const _Hint('点喇叭或长按英文可读整句，点句中的任意单词可查词典并听发音；中文和讲解可长按选择复制。'),
          for (var index = 0; index < lesson.articles.length; index++)
            Card(
              child: ExpansionTile(
                initiallyExpanded: index == 0,
                title: PronounceableText(lesson.articles[index].title),
                subtitle: lesson.articles[index].theme.isEmpty
                    ? null
                    : PronounceableText(lesson.articles[index].theme),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                children: [
                  if (lesson.articles[index].tag.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        label: PronounceableText(lesson.articles[index].tag),
                      ),
                    ),
                  for (final sentence in lesson.articles[index].sentences)
                    _SentenceCard(sentence: sentence),
                  for (final block in lesson.articles[index].blocks)
                    if (block.text.trim().isNotEmpty)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: PronounceableText(block.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: PronounceableText(
                              block.text,
                              selectable: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                ],
              ),
            ),
        ],
      );
}

class _SentenceCard extends StatelessWidget {
  final MaterialSentence sentence;
  const _SentenceCard({required this.sentence});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _TappableEnglishText(text: sentence.en),
          if (sentence.cn.isNotEmpty) ...[
            const SizedBox(height: 5),
            PronounceableText(sentence.cn,
                selectable: true,
                style: TextStyle(color: Theme.of(context).hintColor)),
          ],
          if (sentence.note.isNotEmpty) ...[
            const SizedBox(height: 7),
            PronounceableText(sentence.note,
                selectable: true, style: Theme.of(context).textTheme.bodySmall),
          ],
        ]),
      );
}

class _TappableEnglishText extends StatefulWidget {
  final String text;
  const _TappableEnglishText({required this.text});

  @override
  State<_TappableEnglishText> createState() => _TappableEnglishTextState();
}

class _TappableEnglishTextState extends State<_TappableEnglishText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
    final spans = <InlineSpan>[
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: SpeakIconButton(text: widget.text, dense: true),
      ),
      const TextSpan(text: ' '),
    ];
    var cursor = 0;
    for (final match
        in RegExp(r"[A-Za-z][A-Za-z'’\-]*").allMatches(widget.text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: widget.text.substring(cursor, match.start)));
      }
      final word = match.group(0)!;
      final recognizer = TapGestureRecognizer()
        ..onTap = () => _openWord(context, word);
      _recognizers.add(recognizer);
      spans.add(TextSpan(
        text: word,
        recognizer: recognizer,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.dotted,
        ),
      ));
      cursor = match.end;
    }
    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor)));
    }
    return SelectableText.rich(
      TextSpan(style: Theme.of(context).textTheme.bodyLarge, children: spans),
    );
  }

  Future<void> _openWord(BuildContext context, String raw) async {
    final lookup = raw.toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
    if (lookup.isEmpty) return;
    var words = await AppDb.wordsByNames([lookup]);
    if (words.isEmpty) {
      words = await AppDb.searchWords(lookup);
    }
    if (!context.mounted) return;
    if (words.isEmpty) {
      await Speaker.speak(lookup);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('词典未收录“$lookup”，已提供发音')),
        );
      }
      return;
    }
    if (words.length == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => WordDetailPage(word: words.first)),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text('选择词条',
                style: Theme.of(sheetContext).textTheme.titleMedium),
          ),
          for (final word in words.take(20))
            ListTile(
              leading: IconButton(
                icon: const Icon(Icons.volume_up),
                onPressed: () => Speaker.speak(word.word),
              ),
              title: PronounceableText(word.word),
              subtitle: Text(word.firstMeaning),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => WordDetailPage(word: word)),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _KeyPointsTab extends StatelessWidget {
  final MaterialLesson lesson;
  const _KeyPointsTab({required this.lesson});

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (lesson.vocabulary.isNotEmpty) ...[
            const _SectionTitle('本课重点词汇'),
            for (final note in lesson.vocabulary)
              Card(
                child: ExpansionTile(
                  title: PronounceableText(note.word),
                  subtitle: Text(
                    '${note.phonetic} ${note.pos} ${note.meaning}'.trim(),
                  ),
                  children: [
                    for (final explanation in note.notes)
                      ListTile(
                        dense: true,
                        leading: explanation.tag.isEmpty
                            ? null
                            : Chip(label: Text(explanation.tag)),
                        title: PronounceableText(explanation.text),
                      ),
                    if (note.variant.isNotEmpty)
                      ListTile(
                        dense: true,
                        title: PronounceableText('词形：${note.variant}'),
                      ),
                  ],
                ),
              ),
          ],
          lesson.keyPoints.isNotEmpty
              ? const _SectionTitle('课文里的重点、短语、句型与考点')
              : const SizedBox.shrink(),
          for (final block in lesson.keyPoints)
            Card(
              child: ExpansionTile(
                title: PronounceableText(block.title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PronounceableText(block.text, selectable: true),
                ],
              ),
            ),
          if (lesson.writing.patterns.isNotEmpty) ...[
            const _SectionTitle('重点写作句型'),
            for (final pattern in lesson.writing.patterns)
              Card(
                child: ExpansionTile(
                  title: _TappableEnglishText(text: pattern.en),
                  subtitle: PronounceableText(pattern.cn),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PronounceableText(pattern.usage, selectable: true),
                  ],
                ),
              ),
          ],
          if (lesson.writing.essays.isNotEmpty) ...[
            const _SectionTitle('范文与亮点解析'),
            for (final essay in lesson.writing.essays)
              Card(
                child: ExpansionTile(
                  title: Text('${essay.label} · ${essay.titleCn}'),
                  subtitle: PronounceableText(
                    '${essay.titleEn} · ${essay.words}',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final paragraph in essay.paragraphs) ...[
                      _TappableEnglishText(text: paragraph),
                      const SizedBox(height: 8),
                    ],
                    if (essay.translation.isNotEmpty) ...[
                      PronounceableText(essay.translation,
                          selectable: true,
                          style: TextStyle(color: Theme.of(context).hintColor)),
                      const SizedBox(height: 8),
                    ],
                    if (essay.analysis.isNotEmpty)
                      PronounceableText(
                        '亮点：${essay.analysis}',
                        selectable: true,
                      ),
                    if (essay.highlight.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      PronounceableText(essay.highlight,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      PronounceableText(
                        essay.highlightCn,
                        selectable: true,
                      ),
                    ],
                  ],
                ),
              ),
          ],
          if (lesson.vocabulary.isEmpty &&
              lesson.keyPoints.isEmpty &&
              lesson.writing.patterns.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('本课暂无重点讲解')),
            ),
        ],
      );
}

class _GrammarTab extends StatelessWidget {
  final MaterialLesson lesson;
  final GrammarGuide? guide;
  const _GrammarTab({required this.lesson, required this.guide});

  @override
  Widget build(BuildContext context) {
    final current = guide;
    if (current == null) {
      return const Center(child: Text('本册暂无语法资料'));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        PronounceableText(
          current.title,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        const _Hint('以下按本册语法专题整理，可逐项展开；速查表适合复习时快速回看。'),
        if (current.cheatsheet.isNotEmpty) ...[
          const _SectionTitle('一页速查表'),
          for (final cell in current.cheatsheet)
            Card(
              child: ExpansionTile(
                title: PronounceableText(cell.title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PronounceableText(cell.text, selectable: true),
                ],
              ),
            ),
        ],
        const _SectionTitle('语法专题讲解'),
        for (final section in current.sections)
          Card(
            child: ExpansionTile(
              title: PronounceableText(section.title,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PronounceableText(section.text, selectable: true),
              ],
            ),
          ),
      ],
    );
  }
}

class _PracticeTab extends StatefulWidget {
  final MaterialsLibrary library;
  final MaterialLesson lesson;
  const _PracticeTab({required this.library, required this.lesson});

  @override
  State<_PracticeTab> createState() => _PracticeTabState();
}

class _PracticeTabState extends State<_PracticeTab> {
  late String? _selectedSet = widget.lesson.practiceSetIds.isEmpty
      ? null
      : widget.lesson.practiceSetIds.first;

  @override
  Widget build(BuildContext context) {
    final sets = [
      for (final id in widget.lesson.practiceSetIds)
        if (widget.library.setById(id) case final set?) set,
    ];
    final selected = sets.where((set) => set.id == _selectedSet).firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const _Hint('选择题点选后立即判分并显示解析；可随时重新作答。全部练习与判分均在本地完成。'),
        if (widget.lesson.questions.isNotEmpty) ...[
          const _SectionTitle('本课练习'),
          _QuizCard(
            key: ValueKey('reading-${widget.lesson.id}'),
            title: '${widget.lesson.label} · 阅读理解',
            questions: widget.lesson.questions,
          ),
        ],
        if (sets.isNotEmpty) ...[
          const _SectionTitle('语法专项练习'),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final set in sets)
                ChoiceChip(
                  label: Text(set.title.split('·').first.trim()),
                  selected: selected?.id == set.id,
                  onSelected: (_) => setState(() => _selectedSet = set.id),
                ),
            ],
          ),
          if (selected != null) ...[
            const SizedBox(height: 8),
            _QuizCard(
              key: ValueKey(selected.id),
              title: selected.title,
              questions: selected.questions,
            ),
          ],
        ],
      ],
    );
  }
}

class _QuizCard extends StatefulWidget {
  final String title;
  final List<PracticeQuestion> questions;
  const _QuizCard({
    super.key,
    required this.title,
    required this.questions,
  });

  @override
  State<_QuizCard> createState() => _QuizCardState();
}

class _QuizCardState extends State<_QuizCard> {
  int _index = 0;
  int _selected = -1;
  int _answered = 0;
  int _correct = 0;
  bool _finished = false;

  void _choose(int option) {
    if (_selected != -1 || _finished) return;
    final question = widget.questions[_index];
    setState(() {
      _selected = option;
      _answered++;
      if (option == question.answer) _correct++;
    });
  }

  void _next() {
    if (_index >= widget.questions.length - 1) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _selected = -1;
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _selected = -1;
      _answered = 0;
      _correct = 0;
      _finished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) return const SizedBox.shrink();
    if (_finished) {
      final percent = (_correct * 100 / widget.questions.length).round();
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            PronounceableText(
              widget.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Text('$percent 分',
                style: Theme.of(context).textTheme.headlineMedium),
            Text('答对 $_correct / ${widget.questions.length} 题'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _restart,
              icon: const Icon(Icons.restart_alt),
              label: const Text('重新作答'),
            ),
          ]),
        ),
      );
    }
    final question = widget.questions[_index];
    final answered = _selected != -1;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: PronounceableText(widget.title,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            Text('${_index + 1}/${widget.questions.length}'),
          ]),
          const SizedBox(height: 4),
          Text(
            '已答 $_answered · 答对 $_correct',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Divider(),
          PronounceableText(question.stem,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          for (var option = 0; option < question.options.length; option++)
            _OptionTile(
              label: String.fromCharCode(65 + option),
              text: question.options[option],
              answered: answered,
              selected: _selected == option,
              correct: option == question.answer,
              onTap: () => _choose(option),
            ),
          if (question.type == 'self-check' && !answered)
            OutlinedButton(
              onPressed: () => _choose(question.answer),
              child: const Text('查看答案'),
            ),
          if (answered) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    (_selected == question.answer ? Colors.green : Colors.red)
                        .withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PronounceableText(
                      _selected == question.answer
                          ? '回答正确'
                          : '回答错误 · 正确答案：${question.answerText}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _selected == question.answer
                            ? Colors.green
                            : Colors.red,
                      ),
                    ),
                    if (question.explanation.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      PronounceableText(
                        '解析：${question.explanation}',
                        selectable: true,
                      ),
                    ],
                  ]),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _next,
                child: Text(
                    _index == widget.questions.length - 1 ? '查看成绩' : '下一题'),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final String text;
  final bool answered;
  final bool selected;
  final bool correct;
  final VoidCallback onTap;

  const _OptionTile({
    required this.label,
    required this.text,
    required this.answered,
    required this.selected,
    required this.correct,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color? background;
    Color? border;
    if (answered && correct) {
      background = Colors.green.withValues(alpha: 0.12);
      border = Colors.green;
    } else if (answered && selected) {
      background = Colors.red.withValues(alpha: 0.10);
      border = Colors.red;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: background ?? Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: border ?? Theme.of(context).dividerColor),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: answered ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            child: Row(children: [
              CircleAvatar(
                  radius: 12,
                  child: Text(label, style: const TextStyle(fontSize: 12))),
              const SizedBox(width: 10),
              Expanded(child: PronounceableText(text)),
              if (answered && correct)
                const Icon(Icons.check_circle, color: Colors.green, size: 19),
              if (answered && selected && !correct)
                const Icon(Icons.cancel, color: Colors.red, size: 19),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 7),
        child: PronounceableText(
          text,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
        child: PronounceableText(
          text,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
}
