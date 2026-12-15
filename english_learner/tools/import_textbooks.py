#!/usr/bin/env python3
"""Import two open-source textbook word lists into the 晓寒词典 assets.

Sources
-------
1. kksy-s/English  (https://github.com/kksy-s/English)
   328 xlsx under ``1.全国各大教材版本中小学同步/``.  Columns:
   ``单词 / 英音 / 美音 / 释义`` (299 files) or a 2-column, header-less
   ``word / translation`` format (29 files).  The xlsx files carry NO unit
   information, so each book is represented as one synthetic unit "全书".
   The repository has NO LICENSE file -- see README for the usage note.

2. cyforkk/pep-english-words  (https://github.com/cyforkk/pep-english-words)
   20 JSON textbooks (PEP primary 8 + junior 5 + senior 2019 7) with real
   units.  MIT licensed.

Outputs
-------
* assets/words.db       words/phrases tables (words deduplicated, tags merged)
* assets/textbooks.json publisher -> grade -> volume -> unit -> [word]

Usage
-----
    python tools/import_textbooks.py \
        --english-root D:/build/wordlists/English \
        --pep-root     D:/build/wordlists/pep-english-words
"""
import argparse
import glob
import json
import os
import re
import sqlite3
import sys

try:
    import openpyxl
except ImportError:
    sys.exit("openpyxl is required: pip install openpyxl")

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.normpath(os.path.join(HERE, "..", "assets"))

CN_NUM = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6,
          '七': 7, '八': 8, '九': 9, '十': 10, '十一': 11}
NUM_CN = {v: k for k, v in CN_NUM.items()}

STAGE_LEVEL_TAG = {'primary': 'primary', 'junior': 'zk', 'senior': 'gk'}
STAGE_LABEL = {'primary': '小学', 'junior': '初中', 'senior': '高中'}

# --------------------------------------------------------------------------
# filename -> (publisher, stage, grade label, volume label)
# --------------------------------------------------------------------------

def _grade_from_num(n):
    """Return (stage, grade_label) for a grade number used in filename."""
    if n <= 6:
        return 'primary', '小学' + NUM_CN.get(n, str(n)) + '年级'
    return 'junior', '初中' + NUM_CN.get(n, str(n)) + '年级'


def parse_filename(name):
    """Best-effort parse of a kksy-s/English xlsx filename.

    Returns (stage, grade_label, volume_label).  stage is one of
    primary/junior/senior; grade_label/volume_label are Chinese display names.
    """
    s = name.strip()

    # stage by explicit keyword
    stage = None
    if '高中' in s:
        stage = 'senior'
    elif '初中' in s:
        stage = 'junior'
    elif '小学' in s:
        stage = 'primary'

    # 五四学制: 6-9年级 are junior, 3-5年级 are primary
    wusi = '五四学制' in s
    if stage == 'senior' or '高一' in s or '高二' in s or '高三' in s:
        stage = 'senior'

    grade_label = None
    volume_label = None

    # 高中教材编号/模块/必修/选修 -> a single 高中 grade
    if stage == 'senior':
        grade_label = '高中'
        # \"英语1 - 必修\" style: number before the 必修/选修 word
        m = re.search(r'英语\s*(\d+)\s*-\s*(必修|选修)', s)
        if m:
            volume_label = m.group(2) + NUM_CN.get(int(m.group(1)), m.group(1))
        else:
            m = re.search(r'选择性必修第?([一二三四五六七八九十]+)册', s)
            if m:
                volume_label = '选择性必修第' + m.group(1) + '册'
            else:
                m = re.search(r'必修第?([一二三四五六七八九十]+)册', s)
                if m:
                    volume_label = '必修第' + m.group(1) + '册'
                else:
                    m = re.search(r'(必修|选修)\s*模块\s*(\d+|[一二三四五六七八九十]+)', s)
                    if m:
                        vol = m.group(2)
                        vol = NUM_CN.get(int(vol), vol) if vol.isdigit() else vol
                        volume_label = m.group(1) + '模块' + vol
                    else:
                        m = re.search(r'(必修|选修)\s*(\d+|[一二三四五六七八九十]+)', s)
                        if m:
                            vol = m.group(2)
                            vol = NUM_CN.get(int(vol), vol) if vol.isdigit() else vol
                            volume_label = m.group(1) + vol
                        else:
                            m = re.search(r'模块\s*([一二三四五六七八九十]+|\d+)', s)
                            if m:
                                vol = m.group(1)
                                vol = NUM_CN.get(int(vol), vol) if vol.isdigit() else vol
                                volume_label = '模块' + vol
        if not volume_label:
            m = re.search(r'高([一二三])(上|下)', s)
            if m:
                grade_label = '高' + m.group(1)
                volume_label = '上册' if m.group(2) == '上' else '下册'
        if not volume_label:
            # e.g. PASS/星火 高中英语同步词汇，无册序号
            volume_label = s.replace('高中英语同步词汇', '').replace('同步词汇', '').strip() or '同步词汇'

    else:
        # extract a grade number written in Chinese.  When a starting point
        # (一年级起点/三年级起点) is present, the real grade comes AFTER it --
        # otherwise "一年级起点二年级上" would be misread as grade 1.
        m = re.search(r'(?:一年级起点|三年级起点)([一二三四五六七八九])年级', s)
        if not m:
            m = re.search(r'([一二三四五六七八九])年级', s)
        n = CN_NUM[m.group(1)] if m else None
        if wusi and n is not None:
            stage, grade_label = _grade_from_num(n) if n <= 6 else ('junior', '初中' + NUM_CN[n] + '年级')
        elif n is not None:
            # 起点 files are primary; 初中/七年级 files are junior
            if stage == 'junior' or n >= 7:
                stage, grade_label = 'junior', '初中' + NUM_CN[n] + '年级'
            else:
                stage, grade_label = 'primary', '小学' + NUM_CN[n] + '年级'
        elif stage is None:
            # 译林版牛津小学英语1A etc.
            m = re.search(r'英语(\d)[AB]', s)
            if m:
                n = int(m.group(1))
                stage, grade_label = 'primary', '小学' + NUM_CN.get(n, str(n)) + '年级'

        # keep the two primary starting points apart (一年级起点 / 三年级起点)
        if stage == 'primary' and n is not None and n >= 3:
            if '一年级起点' in s:
                grade_label += '（一年级起点）'
            elif '三年级起点' in s:
                grade_label += '（三年级起点）'

        # volume from 上/下/全册
        if '全一册' in s or '全册' in s:
            volume_label = '全册'
        elif re.search(r'(上|下)册$', s) or s.endswith('上') or s.endswith('下'):
            volume_label = '上册' if (s.endswith('上') or '上册' in s) else '下册'
        elif re.search(r'英语\dA$', s):
            volume_label = '上册'
        elif re.search(r'英语\dB$', s):
            volume_label = '下册'
        elif stage == 'primary' and '起点' not in s:
            # e.g. 译林版一年级上 (handled above)
            volume_label = '上册' if s.endswith('上') else ('下册' if s.endswith('下') else '全册')
        else:
            volume_label = '全书'

    if stage is None:
        stage = 'primary'
    if not grade_label:
        grade_label = STAGE_LABEL[stage]
    if not volume_label:
        volume_label = '全书'
    return stage, grade_label, volume_label


def normalize_publisher(folder):
    """Fold obvious aliases in the kksy-s/English folder names."""
    if folder in ('外研版', '外研社'):
        return '外研版'
    return folder


# --------------------------------------------------------------------------
# catalog helpers
# --------------------------------------------------------------------------

class Catalog:
    def __init__(self):
        self.publishers = {}

    def publisher(self, name):
        return self.publishers.setdefault(name, {'name': name, 'grades': {}})

    def add_words(self, publisher, stage, grade, volume, unit, words):
        p = self.publisher(publisher)
        g = p['grades'].setdefault(grade, {'label': grade, 'stage': stage, 'volumes': {}})
        v = g['volumes'].setdefault(volume, {'label': volume, 'units': {}})
        u = v['units'].setdefault(unit, {'label': unit, 'words': []})
        for w in words:
            if w and w not in u['words']:
                u['words'].append(w)

    def to_json(self):
        out = {'version': 1, 'publishers': []}
        for pname, p in self.publishers.items():
            pj = {'id': '', 'name': pname, 'grades': []}
            for gname, g in p['grades'].items():
                gj = {'id': '', 'label': gname, 'stage': g['stage'], 'volumes': []}
                for vname, v in g['volumes'].items():
                    vj = {'id': '', 'label': vname, 'units': []}
                    for uname, u in v['units'].items():
                        vj['units'].append({'id': '', 'label': uname, 'words': u['words']})
                    gj['volumes'].append(vj)
                pj['grades'].append(gj)
            out['publishers'].append(pj)
        # stable ids
        pi = gi = vi = ui = 0
        for p in out['publishers']:
            pi += 1
            p['id'] = 'p%d' % pi
            for g in p['grades']:
                gi += 1
                g['id'] = 'g%d' % gi
                for v in g['volumes']:
                    vi += 1
                    v['id'] = 'v%d' % vi
                    for u in v['units']:
                        ui += 1
                        u['id'] = 'u%d' % ui
        return out


# --------------------------------------------------------------------------
# word extraction
# --------------------------------------------------------------------------

def clean_cell(v):
    if v is None:
        return ''
    return str(v).strip()


def clean_phonetic(v):
    s = clean_cell(v)
    return s.strip('[]/ \t')


def add_word(words, en, phonetic, translation, stage, tag=None):
    en = clean_cell(en).strip()
    if not en or len(en) > 120:
        return
    tag = tag if tag is not None else STAGE_LEVEL_TAG.get(stage, '')
    # skip obvious junk rows
    if en.lower() in ('单词', 'word', 'english'):
        return
    key = en.lower()
    rec = words.get(key)
    if rec is None:
        words[key] = {
            'word': en,
            'phonetic': clean_phonetic(phonetic),
            'translation': clean_cell(translation),
            'definition': '',
            'tags': tag,
            'exchange': '',
            'frq': 0,
        }
    else:
        # merge tags so a word seen at multiple stages keeps all memberships
        cur = set(rec['tags'].split())
        if tag:
            cur.add(tag)
        rec['tags'] = ' '.join(sorted(cur))
        if not rec['phonetic'] and phonetic:
            rec['phonetic'] = clean_phonetic(phonetic)
        if not rec['translation'] and translation:
            rec['translation'] = clean_cell(translation)


def read_xlsx(path, stage, words, tag=None):
    wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
    ws = wb.worksheets[0]
    out = []
    first = None
    for row in ws.iter_rows(values_only=True):
        if first is None:
            first = row
            head = tuple(clean_cell(c) for c in row)
            has_header = head[:1] == ('单词',)
            if has_header:
                continue
        cells = [clean_cell(c) for c in row]
        if not cells or not cells[0]:
            continue
        if has_header:
            en = cells[0] if len(cells) > 0 else ''
            uk = cells[1] if len(cells) > 1 else ''
            us = cells[2] if len(cells) > 2 else ''
            zh = cells[3] if len(cells) > 3 else ''
            phonetic = us or uk
        else:
            en = cells[0]
            zh = cells[1] if len(cells) > 1 else ''
            phonetic = ''
        add_word(words, en, phonetic, zh, stage, tag)
        out.append(en.strip())
    wb.close()
    return out


def read_pep(root, words, catalog):
    data_dir = os.path.join(root, 'public', 'data', 'textbooks')
    idx = json.load(open(os.path.join(data_dir, 'index.json'), encoding='utf-8'))
    publisher = '人教版PEP'
    total_books = 0
    for item in idx['books']:
        book = json.load(open(os.path.join(data_dir, item['id'] + '.json'), encoding='utf-8'))
        stage = book.get('stage') or item.get('stage') or 'primary'
        title = book['title']
        # grade label from title, e.g. 人教版小学英语 · 三年级上
        m = re.search(r'([一二三四五六七八九])年级', title)
        if m:
            grade = STAGE_LABEL[stage] + m.group(1) + '年级'
        elif stage == 'senior':
            grade = '高中'
        else:
            grade = STAGE_LABEL[stage]
        if '选择性必修第' in title:
            mm = re.search(r'选择性必修第([一二三四五六七八九十]+)册', title)
            volume = '选择性必修第' + mm.group(1) + '册' if mm else '选择性必修'
        elif '必修第' in title:
            mm = re.search(r'必修第([一二三四五六七八九十]+)册', title)
            volume = '必修第' + mm.group(1) + '册' if mm else '必修'
        elif '全册' in title:
            volume = '全册'
        elif re.search(r'年级上$', title) or title.endswith('上'):
            volume = '上册'
        elif re.search(r'年级下$', title) or title.endswith('下'):
            volume = '下册'
        else:
            volume = title.split('·')[-1].strip() or '全册'
        for unit in book['units']:
            unit_label = unit.get('title') or unit.get('id')
            names = []
            for w in unit.get('words', []):
                en = w.get('en', '')
                add_word(words, en, w.get('phonetic', ''), w.get('zh', ''), stage)
                if en.strip():
                    names.append(en.strip())
            catalog.add_words(publisher, stage, grade, volume, unit_label, names)
        total_books += 1
    return total_books


# --------------------------------------------------------------------------
# words.db writing
# --------------------------------------------------------------------------

def write_db(path, words, phrases):
    if os.path.exists(path):
        os.remove(path)
    db = sqlite3.connect(path)
    db.executescript('''
      CREATE TABLE words(word TEXT PRIMARY KEY COLLATE NOCASE, phonetic TEXT,
                         translation TEXT, definition TEXT, tags TEXT,
                         exchange TEXT, frq INTEGER);
      CREATE TABLE phrases(phrase TEXT PRIMARY KEY COLLATE NOCASE, translation TEXT, tags TEXT);
    ''')
    rows = []
    for w in words.values():
        rows.append((w['word'], w['phonetic'], w['translation'],
                     w.get('definition', ''), w['tags'],
                     w.get('exchange', ''), w.get('frq', 0)))
    db.executemany('INSERT OR REPLACE INTO words VALUES (?,?,?,?,?,?,?)', rows)
    db.executemany('INSERT OR REPLACE INTO phrases VALUES (?,?,?)', phrases)
    db.commit()
    # indexes to keep level-filter queries fast as the db grows
    db.execute('CREATE INDEX IF NOT EXISTS idx_words_tags ON words(tags)')
    db.commit()
    db.execute('VACUUM')
    db.close()
    return len(rows)


# --------------------------------------------------------------------------
# 其余词书（中考/高考/四六级/考研/雅思...）：按分类 → 词书 → 全书 组织。
# 2,000,000+ 条「词书归属」若按单词名存 JSON 会到几十 MB，因此把全部词条
# 收进一个去重词表 vocab，每本书只存「按 id 排序后的 delta-varint + base64」。
# --------------------------------------------------------------------------

CATEGORY_TAG = {
    '中考': 'zk', '高考': 'gk', '四级': 'cet4', '六级': 'cet6',
    '考研': 'ky', '托福': 'toefl', '雅思': 'ielts',
}


def encode_ids(ids):
    """升序 id 列表 -> delta varint -> base64（App 端按同样规则解码）。"""
    import base64
    out = bytearray()
    prev = 0
    for i in sorted(set(ids)):
        d = i - prev
        prev = i
        while True:
            b = d & 0x7F
            d >>= 7
            if d:
                out.append(b | 0x80)
            else:
                out.append(b)
                break
    return base64.b64encode(bytes(out)).decode('ascii')


def read_xls(path, words, tag=None):
    """旧版 .xls：用 xlrd（若不可用则抛异常让调用方跳过并记录）。"""
    import xlrd
    stage = 'gk'
    book = xlrd.open_workbook(path)
    ws = book.sheet_by_index(0)
    out = []
    has_header = ws.nrows > 0 and str(ws.cell_value(0, 0)).strip() == '单词'
    for r in range(1 if has_header else 0, ws.nrows):
        en = str(ws.cell_value(r, 0)).strip()
        if not en:
            continue
        if has_header:
            uk = str(ws.cell_value(r, 1)).strip() if ws.ncols > 1 else ''
            us = str(ws.cell_value(r, 2)).strip() if ws.ncols > 2 else ''
            zh = str(ws.cell_value(r, 3)).strip() if ws.ncols > 3 else ''
        else:
            uk = us = ''
            zh = str(ws.cell_value(r, 1)).strip() if ws.ncols > 1 else ''
        add_word(words, en, us or uk, zh, stage, tag)
        out.append(en)
    return out


class BookCatalog:
    def __init__(self):
        self.categories = {}

    def add(self, category, title, names):
        self.categories.setdefault(category, {})[title] = names

    def to_json(self, id_of):
        out = []
        for ci, (category, books) in enumerate(sorted(self.categories.items()), 1):
            bj = []
            for bi, (title, names) in enumerate(sorted(books.items()), 1):
                ids = sorted({id_of[n.lower()] for n in names if n.lower() in id_of})
                bj.append({
                    'id': 'b%d_%d' % (ci, bi),
                    'title': title,
                    'count': len(ids),
                    'words': encode_ids(ids),
                })
            out.append({'id': 'c%d' % ci, 'name': category, 'books': bj})
        return out


def scan_other_books(root, words):
    """扫描除教材外的全部词书；单个文件失败只记录并跳过。"""
    cat = BookCatalog()
    stats = {'books': 0, 'skipped': 0, 'rows': 0, 'categories': {}}
    files = []
    for dirpath, dirs, fs in os.walk(root):
        if '.git' in dirpath.split(os.sep):
            continue
        for f in fs:
            if not f.lower().endswith(('.xlsx', '.xls')):
                continue
            full = os.path.join(dirpath, f)
            rel = os.path.relpath(full, root)
            if rel.startswith('1.全国各大教材版本中小学同步' + os.sep):
                continue
            files.append((rel, full))
    for rel, full in sorted(files):
        top = rel.split(os.sep)[0]
        category = re.sub(r'^\d+\.', '', top).strip()
        # 子目录里的书：标题带上子目录名以免同名冲突
        parts = rel.split(os.sep)
        title = os.path.splitext(parts[-1])[0]
        if len(parts) > 2:
            title = ' / '.join(parts[1:-1]) + ' / ' + title
        try:
            tag = next((t for c, t in CATEGORY_TAG.items() if c in category), '')
            if full.lower().endswith('.xls'):
                names = read_xls(full, words, tag)
            else:
                names = read_xlsx(full, 'primary', words, tag)
            # 覆盖该书的学段标签（read_xlsx 只用 stage，不影响去重）
            cat.add(category, title, names)
            stats['books'] += 1
            stats['rows'] += len(names)
            stats['categories'][category] = stats['categories'].get(category, 0) + 1
        except Exception as e:
            stats['skipped'] += 1
            print('  SKIP %s: %s' % (rel, repr(e)[:100]), flush=True)
    return cat, stats


# --------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--english-root', required=True, help='kksy-s/English checkout')
    ap.add_argument('--pep-root', required=True, help='cyforkk/pep-english-words checkout')
    ap.add_argument('--all-books-root', default=None,
                    help='optional: full kksy-s/English checkout to import all remaining books')
    ap.add_argument('--out-db', default=os.path.join(ASSETS, 'words.db'))
    ap.add_argument('--out-catalog', default=os.path.join(ASSETS, 'textbooks.json'))
    a = ap.parse_args()

    # seed the original sample word list so the eight level views stay populated
    try:
        import build_db
        words = {}
        for (en, ph, zh, df, tg, ex, frq) in build_db.SAMPLE_WORDS:
            # keep the original tags/metadata so all eight level views survive
            words[en.lower()] = {
                'word': en, 'phonetic': ph, 'translation': zh,
                'definition': df, 'tags': tg, 'exchange': ex, 'frq': frq,
            }
        phrases = list(build_db.SAMPLE_PHRASES)
    except ImportError:
        words, phrases = {}, []

    catalog = Catalog()
    xlsx_dir = os.path.join(a.english_root, '1.全国各大教材版本中小学同步')
    files = sorted(glob.glob(os.path.join(xlsx_dir, '**', '*.xlsx'), recursive=True))
    if not files:
        sys.exit(f'no xlsx found under {xlsx_dir}')

    stage_counts = {}
    for f in files:
        folder = os.path.basename(os.path.dirname(f))
        publisher = normalize_publisher(folder)
        name = os.path.splitext(os.path.basename(f))[0]
        stage, grade, volume = parse_filename(name)
        names = read_xlsx(f, stage, words)
        catalog.add_words(publisher, stage, grade, volume, '全书', names)
        stage_counts[stage] = stage_counts.get(stage, 0) + 1

    pep_books = read_pep(a.pep_root, words, catalog)

    extra_stats = None
    if a.all_books_root:
        book_cat, extra_stats = scan_other_books(a.all_books_root, words)
    else:
        book_cat = BookCatalog()

    nwords = write_db(a.out_db, words, phrases)
    cat = catalog.to_json()
    cat['version'] = 2
    # 去重词表：键为小写，值为首次出现的原始拼写；每本书只存 id 序列
    vocab_keys = sorted(words.keys())
    id_of = {w: i for i, w in enumerate(vocab_keys)}
    cat['vocab'] = [words[w]['word'] for w in vocab_keys]
    cat['categories'] = book_cat.to_json(id_of)
    with open(a.out_catalog, 'w', encoding='utf-8') as fh:
        json.dump(cat, fh, ensure_ascii=False, separators=(',', ':'))

    npub = len(cat['publishers'])
    ngrade = sum(len(p['grades']) for p in cat['publishers'])
    nvol = sum(len(g['volumes']) for p in cat['publishers'] for g in p['grades'])
    nunit = sum(len(v['units']) for p in cat['publishers'] for g in p['grades'] for v in g['volumes'])
    print(f'xlsx books   = {len(files)}  (by stage: {stage_counts})')
    print(f'pep books    = {pep_books}')
    print(f'words        = {nwords}  phrases = {len(phrases)}')
    print(f'catalog      = {npub} publishers / {ngrade} grades / {nvol} volumes / {nunit} units')
    print(f'words.db     = {os.path.getsize(a.out_db)//1024} KB')
    print(f'textbooks.json = {os.path.getsize(a.out_catalog)//1024} KB')
    if extra_stats:
        print(f'other books  = {extra_stats["books"]}  skipped = {extra_stats["skipped"]}')
        print(f'other rows   = {extra_stats["rows"]}  categories = {extra_stats["categories"]}')


if __name__ == '__main__':
    main()
