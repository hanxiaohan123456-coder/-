import 'dart:convert';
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
      expect(c.unitsOf('p1', 'g1', 'v1').map((u) => u.label),
          ['Unit 1', 'Unit 2']);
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

  group('词书去重与分类组织', () {
    // 与 tools/import_textbooks.py 的 encode_ids 完全对应
    String encode(ids) {
      final out = <int>[];
      var prev = 0;
      for (final i in ids) {
        var d = i - prev;
        prev = i;
        while (true) {
          final b = d & 0x7F;
          d >>= 7;
          if (d != 0) {
            out.add(b | 0x80);
          } else {
            out.add(b);
            break;
          }
        }
      }
      return base64.encode(out);
    }

    test('delta-varint 编解码往返', () {
      for (final ids in [
        [0, 1, 2, 3],
        [5, 130, 4000, 4001],
        [0, 127, 128, 16384],
      ]) {
        expect(TextbookCatalog.decodeIds(encode(ids), ids.length), ids);
      }
      expect(TextbookCatalog.decodeIds('', 5), isEmpty);
    });

    test('分类 → 词书 → 全书，按 id 映射回词表', () {
      final fixture = jsonEncode({
        'version': 2,
        'vocab': ['apple', 'book', 'cat', 'dog'],
        'categories': [
          {
            'id': 'c1',
            'name': '中考',
            'books': [
              {
                'id': 'b1_1',
                'title': '中考词汇',
                'count': 3,
                'words': encode([0, 1, 3])
              },
              {
                'id': 'b1_2',
                'title': '中考短语',
                'count': 2,
                'words': encode([1, 2])
              },
            ],
          },
        ],
      });
      final c = TextbookCatalog.parse(fixture);
      expect(c.categories.map((x) => x.name), ['中考']);
      expect(c.categories.first.books.length, 2);
      expect(c.bookWords(c.bookById('b1_1')!), ['apple', 'book', 'dog']);
      // book 在两本书出现：各自保留归属，词表本身不重复
      expect(c.bookWords(c.bookById('b1_2')!), ['book', 'cat']);
      expect(c.vocab.toSet().length, c.vocab.length);
    });
  });

  group('真实教材库', () {
    test('生成的 textbooks.json 结构正确且可查询', () {
      final file = File('assets/textbooks.json');
      expect(file.existsSync(), isTrue,
          reason: '请先运行 tools/import_textbooks.py');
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

      // 分类词书：18 个分类、至少 600 本；去重词表无重复（忽略大小写）
      expect(c.categories.length, greaterThanOrEqualTo(18));
      final books = c.categories.expand((x) => x.books).toList();
      expect(books.length, greaterThanOrEqualTo(600));
      expect(c.vocab.length, greaterThan(80000));
      expect(c.vocab.map((w) => w.toLowerCase()).toSet().length, c.vocab.length,
          reason: '词表必须按单词去重');
      final first = books.first;
      final names = c.bookWords(first);
      expect(names.length, first.count);
      expect(names.every((w) => c.vocab.contains(w)), isTrue);
    });
  });
}
