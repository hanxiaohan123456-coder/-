import 'dart:io';

import 'package:english_learner/textbook_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const fixture = '''
  {
    "version": 1,
    "publishers": [
      {"id":"p1","name":"甲出版社","grades":[
        {"id":"g1","label":"小学三年级","stage":"primary","volumes":[
          {"id":"v1","label":"上册","units":[
            {"id":"u1","label":"Unit 1","words":["apple","book"]},
            {"id":"u2","label":"Unit 2","words":["book","cat"]}
          ]},
          {"id":"v2","label":"下册","units":[
            {"id":"u3","label":"全书","words":["dog"]}
          ]}
        ]}
      ]},
      {"id":"p2","name":"乙出版社","grades":[
        {"id":"g2","label":"初中七年级","stage":"junior","volumes":[
          {"id":"v3","label":"全册","units":[
            {"id":"u4","label":"Unit 1","words":["apple"]}
          ]}
        ]}
      ]}
    ]
  }
  ''';

  group('TextbookCatalog 层级查询', () {
    test('按出版社 → 年级 → 册 → 单元逐层查询', () {
      final c = TextbookCatalog.parse(fixture);
      expect(c.publishers.map((p) => p.name), ['甲出版社', '乙出版社']);
      expect(c.gradesOf('p1').map((g) => g.label), ['小学三年级']);
      expect(c.volumesOf('p1', 'g1').map((v) => v.label), ['上册', '下册']);
      expect(c.unitsOf('p1', 'g1', 'v1').map((u) => u.label), ['Unit 1', 'Unit 2']);
      expect(c.unitsOf('p1', 'g1', 'v2').map((u) => u.label), ['全书']);
      expect(c.unitById('u1')!.words, ['apple', 'book']);
    });

    test('同一单词跨单元 / 跨出版社保留多归属', () {
      final c = TextbookCatalog.parse(fixture);
      final labels = c.unitLabelsForWord('book');
      expect(labels.length, 2);
      expect(labels, contains('甲出版社 · 小学三年级 · 上册 · Unit 1'));
      expect(labels, contains('甲出版社 · 小学三年级 · 上册 · Unit 2'));
      expect(c.unitLabelsForWord('apple').length, 2); // p1/u1 与 p2/u4
      expect(c.unitLabelsForWord('不存在'), isEmpty);
    });

    test('unitCount 统计所有单元', () {
      expect(TextbookCatalog.parse(fixture).unitCount, 4);
    });
  });

  group('真实教材库', () {
    test('生成的 textbooks.json 结构正确且可查询', () {
      final file = File('assets/textbooks.json');
      expect(file.existsSync(), isTrue, reason: '请先运行 tools/import_textbooks.py');
      final c = TextbookCatalog.parse(file.readAsStringSync());

      // 两套词库都在：kksy-s 的 20 个出版社 + PEP
      expect(c.publishers.any((p) => p.name == '人教版'), isTrue);
      expect(c.publishers.any((p) => p.name == '人教版PEP'), isTrue);
      expect(c.publishers.any((p) => p.name == '外研版'), isTrue);

      // PEP 小学三年级上册 Unit 1 含 ruler（数据在 repo 中固定）
      final pep = c.publishers.firstWhere((p) => p.name == '人教版PEP');
      final g3 = pep.grades.firstWhere((g) => g.label == '小学三年级');
      final up = g3.volumes.firstWhere((v) => v.label == '上册');
      final u1 = up.units.firstWhere((u) => u.label == 'Unit 1');
      expect(u1.words, contains('ruler'));

      // PEP 高中七册齐全（必修 3 + 选择性必修 4）
      final senior = pep.grades.firstWhere((g) => g.stage == 'senior');
      expect(senior.volumes.length, 7);
      expect(senior.volumes.map((v) => v.label), contains('选择性必修第四册'));

      // kksy-s 教材无单元信息，每册归为一个「全书」单元
      final pepX = c.publishers.firstWhere((p) => p.name == '人教版');
      for (final g in pepX.grades) {
        for (final v in g.volumes) {
          expect(v.units.length, 1);
          expect(v.units.first.label, '全书');
        }
      }
    });
  });
}
