import 'dart:io';

import 'package:english_learner/materials_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('离线课程资料模型', () {
    late MaterialsLibrary library;

    setUpAll(() {
      library = MaterialsLibrary.parse(
        File('assets/materials.json').readAsStringSync(),
      );
    });

    test('年级 → 册 → 课时结构完整', () {
      expect(library.grades, ['七年级', '八年级', '九年级']);
      expect(library.volumes.map((volume) => volume.id), [
        'g7a',
        'g7b',
        'g8a',
        'g8b',
        'g9',
        'g9b',
      ]);
      expect(library.volumes.length, 6);
      expect(
        library.volumes
            .fold<int>(0, (sum, volume) => sum + volume.lessons.length),
        47,
      );
      for (final volume in library.volumes) {
        expect(volume.lessons, isNotEmpty);
        for (final lesson in volume.lessons) {
          expect(lesson.articles, isNotEmpty, reason: lesson.id);
          expect(lesson.keyPoints, isNotEmpty, reason: lesson.id);
          expect(library.grammarGuides[lesson.grammarGuideId], isNotNull);
          expect(lesson.practiceSetIds.length, 4, reason: lesson.id);
        }
      }
    });

    test('课文、讲解、语法与练习数量与来源一致', () {
      final stats = library.stats;
      expect(stats['articles'], 163);
      expect(stats['readingQuestions'], 376);
      expect(stats['grammarLessons'], 41);
      expect(stats['practiceSets'], 24);
      expect(stats['practiceQuestions'], 1152);
      expect(stats['essays'], 440);
      expect(stats['writingPatterns'], 352);
      expect(stats['vocabulary'], 1504);

      final articles = library.volumes
          .expand((volume) => volume.lessons)
          .expand((lesson) => lesson.articles);
      expect(
        articles.fold<int>(0, (sum, article) => sum + article.sentences.length),
        greaterThan(1000),
      );
      final guides = library.grammarGuides.values;
      expect(
        guides.fold<int>(0, (sum, guide) => sum + guide.sections.length),
        41,
      );
      expect(guides.every((guide) => guide.cheatsheet.isNotEmpty), isTrue);
    });

    test('所有题目都有可判分的选项、答案与解析', () {
      final questions = <PracticeQuestion>[
        for (final volume in library.volumes)
          for (final lesson in volume.lessons) ...lesson.questions,
        for (final set in library.practiceSets) ...set.questions,
      ];
      expect(questions.length, 1528);
      for (final question in questions) {
        expect(question.stem, isNotEmpty, reason: question.id);
        expect(question.options.length, greaterThanOrEqualTo(2),
            reason: question.id);
        expect(
            question.answer, inInclusiveRange(0, question.options.length - 1));
        expect(question.answerText, isNotEmpty, reason: question.id);
        expect(question.explanation, isNotEmpty, reason: question.id);
      }
      expect(library.practiceSets.every((set) => set.questions.length == 48),
          isTrue);
    });

    test('范文和语法速查内容可用', () {
      final lesson = library.volumes.first.lessons
          .firstWhere((lesson) => lesson.unitNo == 1);
      expect(lesson.vocabulary, isNotEmpty);
      expect(lesson.writing.patterns, isNotEmpty);
      expect(lesson.writing.essays.length, 10);
      expect(lesson.writing.essays.first.paragraphs, isNotEmpty);
      final guide = library.grammarGuides['g7a']!;
      expect(guide.sections, isNotEmpty);
      expect(guide.sections.first.text.length, greaterThan(100));
      expect(guide.cheatsheet.first.text, isNotEmpty);
    });

    test('来源与内容许可随资源一并内置', () {
      expect(library.sourceName, contains('english-materials'));
      expect(library.contentLicense, contains('CC BY-NC-SA 4.0'));
      expect(library.contentLicense, contains('人民教育出版社'));
      expect(library.usage, contains('不得商业使用'));
    });
  });
}
