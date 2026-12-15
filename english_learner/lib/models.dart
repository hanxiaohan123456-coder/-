class Level {
  final String key, label;
  const Level(this.key, this.label);
}

const levels = [
  Level('primary', '小学'),
  Level('zk', '初中'),
  Level('gk', '高中'),
  Level('cet4', '大学四级'),
  Level('cet6', '大学六级'),
  Level('ky', '考研'),
  Level('toefl', '托福'),
  Level('ielts', '雅思'),
];

const tagLabels = {
  'primary': '小学', 'zk': '初中', 'gk': '高中', 'cet4': '四级',
  'cet6': '六级', 'ky': '考研', 'toefl': '托福', 'ielts': '雅思', 'gre': 'GRE',
};

class Word {
  final String word, phonetic, translation, definition, tags, exchange;
  Word({
    required this.word,
    this.phonetic = '',
    this.translation = '',
    this.definition = '',
    this.tags = '',
    this.exchange = '',
  });

  factory Word.fromMap(Map<String, Object?> m) => Word(
        word: m['word'] as String,
        phonetic: (m['phonetic'] ?? '') as String,
        translation: (m['translation'] ?? '') as String,
        definition: (m['definition'] ?? '') as String,
        tags: (m['tags'] ?? '') as String,
        exchange: (m['exchange'] ?? '') as String,
      );

  String get firstMeaning => translation.split('\n').first;
}

class Phrase {
  final String phrase, translation, tags;
  Phrase({required this.phrase, this.translation = '', this.tags = ''});
  factory Phrase.fromMap(Map<String, Object?> m) => Phrase(
        phrase: m['phrase'] as String,
        translation: (m['translation'] ?? '') as String,
        tags: (m['tags'] ?? '') as String,
      );
}

class Note {
  final String text;
  final int color; // 0 = 无高亮, 否则 ARGB
  final int mastery; // 0 陌生 1 模糊 2 已掌握
  Note({this.text = '', this.color = 0, this.mastery = 0});
}

String formatExchange(String ex) {
  const m = {
    'p': '过去式', 'd': '过去分词', 'i': '现在分词', '3': '第三人称单数',
    'r': '比较级', 't': '最高级', 's': '复数', '0': '原形',
  };
  final out = <String>[];
  for (final part in ex.split('/')) {
    final kv = part.split(':');
    if (kv.length == 2 && m.containsKey(kv[0])) out.add('${m[kv[0]]}: ${kv[1]}');
  }
  return out.join('   ');
}
