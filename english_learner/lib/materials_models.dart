import 'dart:convert';

import 'package:flutter/services.dart';

/// 离线课程资料的数据模型。数据来自 assets/materials.json，由
/// tools/import_materials.py 从初中英语资料站生成。
class MaterialsLibrary {
  final String sourceName;
  final String sourceUrl;
  final String contentLicense;
  final String usage;
  final Map<String, dynamic> stats;
  final List<MaterialVolume> volumes;
  final Map<String, GrammarGuide> grammarGuides;
  final List<MaterialQuizSet> practiceSets;

  const MaterialsLibrary({
    required this.sourceName,
    required this.sourceUrl,
    required this.contentLicense,
    required this.usage,
    required this.stats,
    required this.volumes,
    required this.grammarGuides,
    required this.practiceSets,
  });

  static Future<MaterialsLibrary> load() async =>
      parse(await rootBundle.loadString('assets/materials.json'));

  static MaterialsLibrary parse(String source) {
    final root = jsonDecode(source) as Map<String, dynamic>;
    final info = root['source'] as Map<String, dynamic>? ?? const {};
    final guides = <String, GrammarGuide>{};
    for (final raw in root['grammarGuides'] as List<dynamic>? ?? const []) {
      final guide = GrammarGuide.fromMap(raw as Map<String, dynamic>);
      guides[guide.id] = guide;
    }
    return MaterialsLibrary(
      sourceName: info['name'] as String? ?? '',
      sourceUrl: info['url'] as String? ?? '',
      contentLicense: info['contentLicense'] as String? ?? '',
      usage: info['usage'] as String? ?? '',
      stats: (root['stats'] as Map<String, dynamic>?) ?? const {},
      volumes: (root['volumes'] as List<dynamic>? ?? const [])
          .map((v) => MaterialVolume.fromMap(v as Map<String, dynamic>))
          .toList(),
      grammarGuides: guides,
      practiceSets: (root['practiceSets'] as List<dynamic>? ?? const [])
          .map((s) => MaterialQuizSet.fromMap(s as Map<String, dynamic>))
          .toList(),
    );
  }

  List<MaterialVolume> volumesForGrade(String grade) =>
      volumes.where((volume) => volume.grade == grade).toList();

  List<String> get grades {
    final seen = <String>{};
    return [
      for (final volume in volumes)
        if (seen.add(volume.grade)) volume.grade,
    ];
  }

  MaterialQuizSet? setById(String id) {
    for (final set in practiceSets) {
      if (set.id == id) return set;
    }
    return null;
  }
}

class MaterialVolume {
  final String id;
  final String grade;
  final String label;
  final List<MaterialLesson> lessons;

  const MaterialVolume({
    required this.id,
    required this.grade,
    required this.label,
    required this.lessons,
  });

  factory MaterialVolume.fromMap(Map<String, dynamic> map) => MaterialVolume(
        id: map['id'] as String,
        grade: map['grade'] as String,
        label: map['label'] as String,
        lessons: (map['lessons'] as List<dynamic>)
            .map((e) => MaterialLesson.fromMap(e as Map<String, dynamic>))
            .toList(),
      );
}

class MaterialLesson {
  final String id;
  final String label;
  final int? unitNo;
  final List<MaterialArticle> articles;
  final List<MaterialBlock> keyPoints;
  final List<VocabularyNote> vocabulary;
  final List<PracticeQuestion> questions;
  final List<String> practiceSetIds;
  final String grammarGuideId;
  final MaterialWriting writing;

  const MaterialLesson({
    required this.id,
    required this.label,
    required this.unitNo,
    required this.articles,
    required this.keyPoints,
    required this.vocabulary,
    required this.questions,
    required this.practiceSetIds,
    required this.grammarGuideId,
    required this.writing,
  });

  factory MaterialLesson.fromMap(Map<String, dynamic> map) => MaterialLesson(
        id: map['id'] as String,
        label: map['label'] as String,
        unitNo: (map['unitNo'] as num?)?.toInt(),
        articles: (map['articles'] as List<dynamic>)
            .map((e) => MaterialArticle.fromMap(e as Map<String, dynamic>))
            .toList(),
        keyPoints: (map['keyPoints'] as List<dynamic>)
            .map((e) => MaterialBlock.fromMap(e as Map<String, dynamic>))
            .toList(),
        vocabulary: (map['vocabulary'] as List<dynamic>)
            .map((e) => VocabularyNote.fromMap(e as Map<String, dynamic>))
            .toList(),
        questions: (map['questions'] as List<dynamic>)
            .map((e) => PracticeQuestion.fromMap(e as Map<String, dynamic>))
            .toList(),
        practiceSetIds: (map['practiceSetIds'] as List<dynamic>).cast<String>(),
        grammarGuideId: map['grammarGuideId'] as String,
        writing: MaterialWriting.fromMap(
          (map['writing'] as Map<String, dynamic>?) ?? const {},
        ),
      );
}

class MaterialArticle {
  final String id;
  final String title;
  final String tag;
  final String theme;
  final List<MaterialSentence> sentences;
  final List<MaterialBlock> blocks;

  const MaterialArticle({
    required this.id,
    required this.title,
    required this.tag,
    required this.theme,
    required this.sentences,
    required this.blocks,
  });

  factory MaterialArticle.fromMap(Map<String, dynamic> map) => MaterialArticle(
        id: map['id'] as String,
        title: map['title'] as String,
        tag: map['tag'] as String? ?? '',
        theme: map['theme'] as String? ?? '',
        sentences: (map['sentences'] as List<dynamic>)
            .map((e) => MaterialSentence.fromMap(e as Map<String, dynamic>))
            .toList(),
        blocks: (map['blocks'] as List<dynamic>)
            .map((e) => MaterialBlock.fromMap(e as Map<String, dynamic>))
            .toList(),
      );
}

class MaterialSentence {
  final String en;
  final String cn;
  final String note;

  const MaterialSentence(this.en, this.cn, this.note);

  factory MaterialSentence.fromMap(Map<String, dynamic> map) =>
      MaterialSentence(
        map['en'] as String? ?? '',
        map['cn'] as String? ?? '',
        map['note'] as String? ?? '',
      );
}

class MaterialBlock {
  final String kind;
  final String title;
  final String text;

  const MaterialBlock({
    required this.kind,
    required this.title,
    required this.text,
  });

  factory MaterialBlock.fromMap(Map<String, dynamic> map) => MaterialBlock(
        kind: map['kind'] as String? ?? '',
        title: map['title'] as String? ?? '',
        text: map['text'] as String? ?? '',
      );
}

class VocabularyNote {
  final String word;
  final String variant;
  final String phonetic;
  final String pos;
  final String meaning;
  final List<VocabularyExplanation> notes;

  const VocabularyNote({
    required this.word,
    required this.variant,
    required this.phonetic,
    required this.pos,
    required this.meaning,
    required this.notes,
  });

  factory VocabularyNote.fromMap(Map<String, dynamic> map) => VocabularyNote(
        word: map['word'] as String? ?? '',
        variant: map['variant'] as String? ?? '',
        phonetic: map['phonetic'] as String? ?? '',
        pos: map['pos'] as String? ?? '',
        meaning: map['meaning'] as String? ?? '',
        notes: (map['notes'] as List<dynamic>? ?? const [])
            .map(
                (e) => VocabularyExplanation.fromMap(e as Map<String, dynamic>))
            .toList(),
      );
}

class VocabularyExplanation {
  final String tag;
  final String text;

  const VocabularyExplanation(this.tag, this.text);

  factory VocabularyExplanation.fromMap(Map<String, dynamic> map) =>
      VocabularyExplanation(
        map['tag'] as String? ?? '',
        map['text'] as String? ?? '',
      );
}

class GrammarGuide {
  final String id;
  final String title;
  final List<GrammarSection> sections;
  final List<GrammarSection> cheatsheet;

  const GrammarGuide({
    required this.id,
    required this.title,
    required this.sections,
    required this.cheatsheet,
  });

  factory GrammarGuide.fromMap(Map<String, dynamic> map) => GrammarGuide(
        id: map['id'] as String,
        title: map['title'] as String? ?? '',
        sections: (map['sections'] as List<dynamic>? ?? const [])
            .map((e) => GrammarSection.fromMap(e as Map<String, dynamic>))
            .toList(),
        cheatsheet: (map['cheatsheet'] as List<dynamic>? ?? const [])
            .map((e) => GrammarSection.fromMap(e as Map<String, dynamic>))
            .toList(),
      );
}

class GrammarSection {
  final String title;
  final String text;

  const GrammarSection(this.title, this.text);

  factory GrammarSection.fromMap(Map<String, dynamic> map) => GrammarSection(
        map['title'] as String? ?? '',
        map['text'] as String? ?? '',
      );
}

class MaterialQuizSet {
  final String id;
  final String title;
  final List<QuizLevel> levels;
  final List<PracticeQuestion> questions;

  const MaterialQuizSet({
    required this.id,
    required this.title,
    required this.levels,
    required this.questions,
  });

  factory MaterialQuizSet.fromMap(Map<String, dynamic> map) => MaterialQuizSet(
        id: map['id'] as String,
        title: map['title'] as String? ?? '',
        levels: (map['levels'] as List<dynamic>? ?? const [])
            .map((e) => QuizLevel.fromMap(e as Map<String, dynamic>))
            .toList(),
        questions: (map['questions'] as List<dynamic>)
            .map((e) => PracticeQuestion.fromMap(e as Map<String, dynamic>))
            .toList(),
      );
}

class QuizLevel {
  final int? id;
  final String name;
  final String description;

  const QuizLevel(this.id, this.name, this.description);

  factory QuizLevel.fromMap(Map<String, dynamic> map) => QuizLevel(
        (map['id'] as num?)?.toInt(),
        map['name'] as String? ?? '',
        map['description'] as String? ?? '',
      );
}

class PracticeQuestion {
  final String id;
  final String type;
  final int? level;
  final String stem;
  final List<String> options;
  final int answer;
  final String answerText;
  final String explanation;

  const PracticeQuestion({
    required this.id,
    required this.type,
    required this.level,
    required this.stem,
    required this.options,
    required this.answer,
    required this.answerText,
    required this.explanation,
  });

  factory PracticeQuestion.fromMap(Map<String, dynamic> map) =>
      PracticeQuestion(
        id: map['id'] as String,
        type: map['type'] as String? ?? 'choice',
        level: (map['level'] as num?)?.toInt(),
        stem: map['stem'] as String? ?? '',
        options: (map['options'] as List<dynamic>? ?? const []).cast<String>(),
        answer: (map['answer'] as num?)?.toInt() ?? -1,
        answerText: map['answerText'] as String? ?? '',
        explanation: map['explanation'] as String? ?? '',
      );
}

class MaterialWriting {
  final List<WritingPattern> patterns;
  final List<MaterialEssay> essays;

  const MaterialWriting({required this.patterns, required this.essays});

  factory MaterialWriting.fromMap(Map<String, dynamic> map) => MaterialWriting(
        patterns: (map['patterns'] as List<dynamic>? ?? const [])
            .map((e) => WritingPattern.fromMap(e as Map<String, dynamic>))
            .toList(),
        essays: (map['essays'] as List<dynamic>? ?? const [])
            .map((e) => MaterialEssay.fromMap(e as Map<String, dynamic>))
            .toList(),
      );
}

class WritingPattern {
  final String en;
  final String cn;
  final String usage;

  const WritingPattern(this.en, this.cn, this.usage);

  factory WritingPattern.fromMap(Map<String, dynamic> map) => WritingPattern(
        map['en'] as String? ?? '',
        map['cn'] as String? ?? '',
        map['usage'] as String? ?? '',
      );
}

class MaterialEssay {
  final String id;
  final String label;
  final String group;
  final String titleEn;
  final String titleCn;
  final String words;
  final List<String> paragraphs;
  final String translation;
  final String analysis;
  final String highlight;
  final String highlightCn;

  const MaterialEssay({
    required this.id,
    required this.label,
    required this.group,
    required this.titleEn,
    required this.titleCn,
    required this.words,
    required this.paragraphs,
    required this.translation,
    required this.analysis,
    required this.highlight,
    required this.highlightCn,
  });

  factory MaterialEssay.fromMap(Map<String, dynamic> map) => MaterialEssay(
        id: map['id'] as String,
        label: map['label'] as String? ?? '',
        group: map['group'] as String? ?? '',
        titleEn: map['titleEn'] as String? ?? '',
        titleCn: map['titleCn'] as String? ?? '',
        words: map['words'] as String? ?? '',
        paragraphs:
            (map['paragraphs'] as List<dynamic>? ?? const []).cast<String>(),
        translation: map['translation'] as String? ?? '',
        analysis: map['analysis'] as String? ?? '',
        highlight: map['highlight'] as String? ?? '',
        highlightCn: map['highlightCn'] as String? ?? '',
      );
}
