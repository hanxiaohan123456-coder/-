#!/usr/bin/env python3
"""生成 assets/words.db（词典库）。

用法：
  python3 tools/build_db.py                       # 用内置示例数据（先跑通App）
  python3 tools/build_db.py --ecdict ecdict.csv   # 导入完整 ECDICT 词库
        [--primary primary.txt]                   # 小学词表，每行一个单词
        [--phrases phrases.csv]                   # 短语表，列：phrase,translation,tags

ECDICT 下载：https://github.com/skywind3000/ECDICT （使用其 ecdict.csv）
"""
import argparse, csv, os, sqlite3, sys

SAMPLE_WORDS = [
 # word, phonetic, translation, definition, tags, exchange, frq
 ("apple","ˈæpl","n. 苹果","a round fruit with red, green or yellow skin","primary","s:apples",1500),
 ("book","bʊk","n. 书\nv. 预订","a set of printed pages bound together","primary zk","s:books/p:booked/d:booked/i:booking/3:books",300),
 ("cat","kæt","n. 猫","a small furry animal kept as a pet","primary","s:cats",2500),
 ("dog","dɔːɡ","n. 狗","a common animal kept as a pet","primary","s:dogs",1800),
 ("school","skuːl","n. 学校","a place where children go to learn","primary zk","s:schools",400),
 ("teacher","ˈtiːtʃər","n. 教师","a person who teaches","primary zk","s:teachers",900),
 ("family","ˈfæməli","n. 家庭","a group of parents and children","primary zk","s:families",350),
 ("friend","frend","n. 朋友","a person you know well and like","primary zk","s:friends",500),
 ("happy","ˈhæpi","adj. 快乐的","feeling pleased","primary zk","r:happier/t:happiest",700),
 ("water","ˈwɔːtər","n. 水","the clear liquid in rivers and rain","primary zk","s:waters",250),
 ("important","ɪmˈpɔːrtnt","adj. 重要的","having great value or influence","zk gk","",450),
 ("environment","ɪnˈvaɪrənmənt","n. 环境","the natural world around us","zk gk","s:environments",1100),
 ("decide","dɪˈsaɪd","v. 决定","to choose after thinking","zk gk","p:decided/d:decided/i:deciding/3:decides",800),
 ("develop","dɪˈveləp","v. 发展；开发","to grow or make something grow","zk gk cet4","p:developed/d:developed/i:developing/3:develops",600),
 ("achieve","əˈtʃiːv","v. 达到；完成","to succeed in doing something","gk cet4","p:achieved/d:achieved/i:achieving/3:achieves",1700),
 ("opportunity","ˌɑːpərˈtuːnəti","n. 机会","a chance to do something","gk cet4","s:opportunities",1300),
 ("abandon","əˈbændən","v. 放弃；遗弃","to leave and never return","gk cet4 ky","p:abandoned/d:abandoned/i:abandoning/3:abandons",5200),
 ("consequence","ˈkɑːnsəkwens","n. 后果；结果","a result of an action","cet4","s:consequences",3000),
 ("negotiate","nɪˈɡoʊʃieɪt","v. 谈判；协商","to discuss to reach an agreement","cet6","p:negotiated/d:negotiated/i:negotiating/3:negotiates",4200),
 ("phenomenon","fəˈnɑːmɪnɑːn","n. 现象","a fact or event that can be observed","cet6 ky","s:phenomena",3900),
 ("ambiguous","æmˈbɪɡjuəs","adj. 模棱两可的","having more than one meaning","cet6 ky","",9000),
 ("inevitable","ɪnˈevɪtəbl","adj. 不可避免的","impossible to avoid","cet6 ky","",5600),
 ("ubiquitous","juːˈbɪkwɪtəs","adj. 无处不在的","present everywhere","toefl ky","",0),
 ("meticulous","məˈtɪkjələs","adj. 一丝不苟的","very careful about details","toefl","",0),
 ("ephemeral","ɪˈfemərəl","adj. 短暂的","lasting a very short time","toefl ielts","",0),
]

SAMPLE_PHRASES = [
 ("look forward to","期待","gk cet4"),
 ("take care of","照顾；处理","zk gk"),
 ("be good at","擅长","primary zk"),
 ("give up","放弃","zk gk"),
 ("get along with","与…相处","gk"),
 ("in terms of","就…而言","cet4"),
 ("as a result of","由于…的结果","cet4"),
 ("make up one's mind","下定决心","gk"),
 ("come up with","想出；提出","cet4"),
 ("on the other hand","另一方面","gk cet4"),
]

def build(out, ecdict, primary, phrases_csv):
    if os.path.exists(out): os.remove(out)
    db = sqlite3.connect(out)
    db.executescript("""
      CREATE TABLE words(word TEXT PRIMARY KEY COLLATE NOCASE, phonetic TEXT, translation TEXT,
                         definition TEXT, tags TEXT, exchange TEXT, frq INTEGER);
      CREATE TABLE phrases(phrase TEXT PRIMARY KEY COLLATE NOCASE, translation TEXT, tags TEXT);
    """)
    primary_set = set()
    if primary:
        with open(primary, encoding="utf-8") as f:
            primary_set = {l.strip().lower() for l in f if l.strip()}

    words, phrases = [], []
    if ecdict:
        csv.field_size_limit(sys.maxsize)
        with open(ecdict, encoding="utf-8", newline="") as f:
            for r in csv.DictReader(f):
                w = r["word"].strip()
                tag = (r.get("tag") or "").strip()
                frq = int(r["frq"]) if (r.get("frq") or "").isdigit() else 0
                if " " in w:  # 短语
                    if tag or 0 < frq <= 50000:
                        phrases.append((w, (r.get("translation") or "").split("\n")[0], tag))
                    continue
                keep = tag or r.get("oxford") == "1" or 0 < frq <= 30000
                if not keep: continue
                if w.lower() in primary_set: tag = ("primary " + tag).strip()
                words.append((w, r.get("phonetic") or "", r.get("translation") or "",
                              r.get("definition") or "", tag, r.get("exchange") or "", frq))
    else:
        for t in SAMPLE_WORDS:
            words.append(t)
        phrases = list(SAMPLE_PHRASES)

    if phrases_csv:
        with open(phrases_csv, encoding="utf-8", newline="") as f:
            for r in csv.DictReader(f):
                phrases.append((r["phrase"], r.get("translation", ""), r.get("tags", "")))

    db.executemany("INSERT OR REPLACE INTO words VALUES (?,?,?,?,?,?,?)", words)
    db.executemany("INSERT OR REPLACE INTO phrases VALUES (?,?,?)", phrases)
    db.commit(); db.execute("VACUUM"); db.close()
    print(f"words={len(words)} phrases={len(phrases)} -> {out} ({os.path.getsize(out)//1024} KB)")

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--ecdict"); ap.add_argument("--primary"); ap.add_argument("--phrases")
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "assets", "words.db"))
    a = ap.parse_args()
    build(a.out, a.ecdict, a.primary, a.phrases)
