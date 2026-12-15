#!/usr/bin/env python3
"""Build the offline junior-high English materials bundle.

The source project is a static site: reading pages are HTML, while the
vocabulary, writing, grammar-practice and essay collections are JavaScript
data files containing plain JSON objects.  This importer extracts only the
content needed by the app and writes a deterministic JSON file.

Usage:
    python tools/import_materials.py \
        --source D:/build/english-materials-src \
        --out assets/materials.json

Requirements: Python 3.10+, lxml and json5.
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any

from lxml import html
import json5


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUT = ROOT / "assets" / "materials.json"
SOURCE_URL = "https://github.com/1901151458-prog/english-materials"
SITE_URL = "https://1901151458-prog.github.io/english-materials/"

# id, grade, display label, reading folder, grammar folder, essay asset,
# practice folders.  g9b is the unofficial online edition in the source.
VOLUMES = [
    ("g7a", "七年级", "七年级上册", "g7a", "g7a-grammar", "essays-g7a",
     ["g7a-nouns", "g7a-articles", "g7a-numbers", "g7a-present"]),
    ("g7b", "七年级", "七年级下册", "g7b", "g7b-grammar", "essays-g7b",
     ["g7b-nouns", "g7b-adjadv", "g7b-pronouns-modals", "g7b-tenses"]),
    ("g8a", "八年级", "八年级上册", "g8a", "g8a-grammar", "essays-g8a",
     ["g8a-pronouns", "g8a-comparatives", "g8a-future", "g8a-sentences"]),
    ("g8b", "八年级", "八年级下册", "g8b", "g8b-grammar", "essays-g8b",
     ["g8b-tenses", "g8b-infinitives", "g8b-clauses", "g8b-pronouns"]),
    ("g9", "九年级", "九年级上册", "g9", "g9-grammar", "essays",
     ["passive-voice-g9", "object-clauses-g9", "relative-clauses-g9",
      "it-pattern-g9"]),
    ("g9b", "九年级", "九年级下册（网传版）", "g9b", "g9x-grammar", "essays-g9x",
     ["g9x-tenses", "g9x-modals", "g9x-sentences", "g9x-wordform"]),
]


def clean(value: str) -> str:
    return re.sub(r"[ \t\r\f\v]+", " ", value.replace("\xa0", " ")).strip()


def text_of(node: Any) -> str:
    return clean(" ".join(node.itertext()))


BLOCK_TAGS = {
    "p", "li", "tr", "h1", "h2", "h3", "h4", "h5", "h6",
    "pre", "blockquote", "dt", "dd",
}


def block_lines(node: Any) -> list[str]:
    """Turn nested HTML into readable lines without losing list/table rows."""
    out: list[str] = []

    def walk(el: Any) -> None:
        tag = el.tag if isinstance(el.tag, str) else ""
        if tag in BLOCK_TAGS:
            value = text_of(el)
            if value:
                out.append(value)
            return
        if el.text and clean(el.text):
            out.append(clean(el.text))
        for child in el:
            walk(child)
            if child.tail and clean(child.tail):
                out.append(clean(child.tail))

    walk(node)
    # Adjacent descendants can occasionally emit the same fragments; preserve
    # order while dropping only exact consecutive duplicates.
    result: list[str] = []
    for line in out:
        if not result or result[-1] != line:
            result.append(line)
    return result


def node_text_blocks(node: Any) -> str:
    return "\n".join(block_lines(node))


def read_js_object(path: Path) -> dict[str, Any]:
    source = path.read_text(encoding="utf-8")
    match = re.search(r"window\.[A-Za-z0-9_]+\s*=\s*", source)
    if not match:
        raise ValueError(f"cannot find JS data object in {path}")
    start = source.find("{", match.end())
    if start < 0:
        raise ValueError(f"cannot find JS data object in {path}")
    depth = 0
    in_string = False
    escaped = False
    for index in range(start, len(source)):
        char = source[index]
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            continue
        if char == '"':
            in_string = True
        elif char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                try:
                    return json.loads(source[start:index + 1])
                except json.JSONDecodeError as error:
                    try:
                        # The practice banks use JavaScript object literals
                        # (unquoted keys), which json5 parses without executing
                        # any source code.
                        return json5.loads(source[start:index + 1])
                    except Exception as json5_error:
                        raise ValueError(
                            f"invalid data object in {path}: {error}; {json5_error}"
                        ) from json5_error
    raise ValueError(f"unterminated JS data object in {path}")


def natural_key(value: str) -> list[Any]:
    return [int(x) if x.isdigit() else x.lower() for x in re.split(r"(\d+)", value)]


def unit_number(folder: str) -> int | None:
    match = re.search(r"unit[-_]?(\d+)", folder, re.I)
    return int(match.group(1)) if match else None


def parse_reading_page(path: Path, page_id: str, folder: str) -> dict[str, Any]:
    doc = html.parse(str(path))
    h1s = doc.xpath('//h1[@id="page-title"]')
    title = text_of(h1s[0]) if h1s else folder
    articles: list[dict[str, Any]] = []
    for passage_index, section in enumerate(
        doc.xpath(
            '//section[contains(concat(" ", normalize-space(@class), " "), " passage-section ")]'
        ),
        1,
    ):
        article_node = section.xpath('.//article[contains(@class,"passage-card")]')
        if not article_node:
            continue
        article_node = article_node[0]
        h2s = section.xpath("./div[contains(@class,'passage-head')]/h2")
        heading = text_of(h2s[0]) if h2s else f"Article {passage_index}"
        tag_nodes = section.xpath("./div[contains(@class,'passage-head')]//span[@class='ptag']")
        note_nodes = section.xpath("./div[contains(@class,'passage-head')]//span[@class='pnote']")
        sentences: list[dict[str, str]] = []
        for item in article_node.xpath('.//div[contains(@class,"sentence-item")]'):
            en = item.xpath('./p[contains(@class,"s-en")]')
            cn = item.xpath('./p[contains(@class,"s-cn")]')
            note = item.xpath('./p[contains(@class,"s-note")]')
            if en:
                sentences.append({
                    "en": text_of(en[0]),
                    "cn": text_of(cn[0]) if cn else "",
                    "note": text_of(note[0]) if note else "",
                })
        blocks: list[dict[str, str]] = []
        for block in article_node.xpath('./div[contains(@class,"passage-block")]'):
            h3s = block.xpath("./h3")
            if not h3s:
                continue
            heading_text = text_of(h3s[0])
            tag_nodes = h3s[0].xpath("./span[@class='tag']")
            if tag_nodes:
                suffix = text_of(tag_nodes[0])
                if heading_text.endswith(suffix):
                    heading_text = heading_text[: -len(suffix)].strip()
            # Keep source order: a set here made the selected suffix depend on
            # Python's randomized hash seed and produced two different files.
            classes = (block.get("class") or "").split()
            kind = next(
                (
                    name[:-6]
                    for name in classes
                    if name.endswith("-block") and name != "passage-block"
                ),
                "note",
            )
            # Content is everything except the heading.
            clone = block
            texts: list[str] = []
            for child in clone:
                if child.tag == "h3":
                    continue
                texts.extend(block_lines(child))
            content = "\n".join(dict.fromkeys(texts))
            blocks.append({"kind": kind, "title": heading_text, "text": content})
        articles.append({
            "id": f"{page_id}-a{passage_index}",
            "title": heading,
            "tag": text_of(tag_nodes[0]) if tag_nodes else "",
            "theme": text_of(note_nodes[0]) if note_nodes else "",
            "sentences": sentences,
            "blocks": blocks,
        })

    questions: list[dict[str, Any]] = []
    for q_index, q in enumerate(
        doc.xpath('//section[contains(@class,"exam-section")]//div[contains(@class,"exam-q")]'),
        1,
    ):
        stem_nodes = q.xpath('./p[contains(@class,"eq-stem")]')
        stem = text_of(stem_nodes[0]) if stem_nodes else ""
        stem = re.sub(r"^\d+[.、]\s*", "", stem)
        options = [text_of(li) for li in q.xpath("./ol/li")]
        ans_nodes = q.xpath('.//p[contains(@class,"eq-ans")]')
        answer_letter = ""
        explanation = ""
        if ans_nodes:
            bold = ans_nodes[0].xpath("./b")
            if bold:
                answer_letter = text_of(bold[0]).strip().upper()
            explanation = text_of(ans_nodes[0])
            if answer_letter and explanation.upper().startswith(answer_letter):
                explanation = explanation[len(answer_letter):].strip()
        answer = ord(answer_letter[0]) - ord("A") if answer_letter else -1
        questions.append({
            "id": f"{page_id}-q{q_index}",
            "type": "choice",
            "stem": stem,
            "options": options,
            "answer": answer,
            "answerText": answer_letter,
            "explanation": explanation,
        })
    return {
        "id": page_id,
        "folder": folder,
        "unitNo": unit_number(folder),
        "title": title,
        "label": _lesson_label(folder, title),
        "articles": articles,
        "questions": questions,
    }


def _lesson_label(folder: str, title: str) -> str:
    starter = re.match(r"starter[-_]?(\d+)", folder, re.I)
    if starter:
        return f"Starter {starter.group(1)} · {title}"
    number = unit_number(folder)
    if number is not None:
        return f"Unit {number} · {title}"
    return title


def parse_grammar(path: Path, volume_id: str) -> dict[str, Any]:
    doc = html.parse(str(path))
    h1s = doc.xpath('//h1[@id="page-title"]')
    sections: list[dict[str, str]] = []
    for section in doc.xpath(
        '//section[contains(concat(" ", normalize-space(@class), " "), " lesson-section ")]'
    ):
        section_id = section.get("id") or ""
        if not section_id.startswith("lesson"):
            continue
        headings = section.xpath("./h2")
        title = text_of(headings[0]) if headings else "语法讲解"
        lines: list[str] = []
        for child in section:
            if child.tag == "h2":
                continue
            lines.extend(block_lines(child))
        sections.append({"title": title, "text": "\n".join(dict.fromkeys(lines))})

    cells: list[dict[str, str]] = []
    quick = path.parent / "cheatsheet" / "index.html"
    if quick.exists():
        qdoc = html.parse(str(quick))
        for cell in qdoc.xpath('//article[@id="sheet"]//section[contains(@class,"cell")]'):
            h2s = cell.xpath("./h2")
            title = text_of(h2s[0]) if h2s else "速查"
            cells.append({"title": title, "text": "\n".join(block_lines(cell))})
    return {
        "id": volume_id,
        "title": text_of(h1s[0]) if h1s else "语法解释",
        "sections": sections,
        "cheatsheet": cells,
    }


def normalize_answer(raw: Any, options: list[str]) -> tuple[int, str]:
    if isinstance(raw, int):
        return raw, options[raw] if 0 <= raw < len(options) else ""
    if isinstance(raw, list):
        if all(isinstance(x, int) for x in raw):
            picks = sorted(set(raw))
            if len(picks) == 1 and 0 <= picks[0] < len(options):
                return picks[0], options[picks[0]]
            return -1, "、".join(str(x) for x in raw)
        raw = "、".join(str(x) for x in raw)
    answer = str(raw if raw is not None else "").strip()
    if answer.isdigit() and 0 <= int(answer) < len(options):
        index = int(answer)
        return index, options[index]
    for index, option in enumerate(options):
        if option.strip().casefold() == answer.casefold():
            return index, option
    if len(answer) == 1 and "A" <= answer.upper() <= "Z":
        index = ord(answer.upper()) - ord("A")
        if 0 <= index < len(options):
            return index, options[index]
    return -1, answer


def parse_practice_set(folder: Path, set_id: str) -> dict[str, Any]:
    data = read_js_object(folder / "data.js")
    doc = html.parse(str(folder / "index.html"))
    h1s = doc.xpath("//h1")
    title = text_of(h1s[0]) if h1s else folder.name
    levels = [
        {"id": level.get("id"), "name": level.get("name", ""),
         "description": level.get("desc", "")}
        for level in data.get("levels", [])
    ]
    questions: list[dict[str, Any]] = []
    for index, raw in enumerate(data.get("questions", []), 1):
        options = [clean(str(option)) for option in (raw.get("options") or [])]
        answer, answer_text = normalize_answer(raw.get("answer"), options)
        questions.append({
            "id": f"{set_id}-q{index}",
            "level": raw.get("level"),
            "type": "choice" if options else "self-check",
            "stem": clean(str(raw.get("stem") or raw.get("question") or "")),
            "options": options,
            "answer": answer,
            "answerText": answer_text,
            "explanation": clean(str(raw.get("explain") or raw.get("explanation") or "")),
        })
    return {
        "id": set_id,
        "title": title,
        "levels": levels,
        "questions": questions,
    }


def parse_essays(path: Path, volume_id: str) -> dict[int, dict[str, Any]]:
    data = read_js_object(path)
    out: dict[int, dict[str, Any]] = {}
    for unit in data.get("units", []):
        patterns = [
            {
                "en": clean(str(pattern.get("en") or "")),
                "cn": clean(str(pattern.get("cn") or "")),
                "usage": clean(str(pattern.get("usage") or "")),
            }
            for pattern in unit.get("patterns", [])
        ]
        essays = []
        for essay in unit.get("essays", []):
            analysis = essay.get("analysis")
            analysis_text = ""
            highlight = ""
            highlight_cn = ""
            if isinstance(analysis, dict):
                analysis_text = clean(str(analysis.get("text") or ""))
                highlight = clean(str(analysis.get("highlight") or ""))
                highlight_cn = clean(str(analysis.get("highlightCn") or ""))
            essays.append({
                "id": f"{volume_id}-{essay.get('id', len(essays) + 1)}",
                "label": clean(str(essay.get("label") or "")),
                "group": clean(str(essay.get("group") or "")),
                "titleEn": clean(str(essay.get("enTitle") or "")),
                "titleCn": clean(str(essay.get("cnTitle") or "")),
                "words": clean(str(essay.get("words") or "")),
                "paragraphs": [clean(str(p)) for p in essay.get("paragraphs", [])],
                "translation": clean(str(essay.get("translation") or "")),
                "analysis": analysis_text,
                "highlight": highlight,
                "highlightCn": highlight_cn,
            })
        number = int(unit.get("no") or len(out) + 1)
        out[number] = {
            "titleEn": clean(str(unit.get("enName") or "")),
            "titleCn": clean(str(unit.get("cnName") or "")),
            "task": clean(str(unit.get("task") or "")),
            "patterns": patterns,
            "essays": essays,
        }
    return out


def parse_vocabulary(path: Path) -> list[dict[int, list[dict[str, Any]]]]:
    data = read_js_object(path)
    result: list[dict[int, list[dict[str, Any]]]] = []
    for volume in data.get("volumes", []):
        by_unit: dict[int, list[dict[str, Any]]] = {}
        for unit in volume.get("units", []):
            label = " ".join(
                str(unit.get(key) or "") for key in ("id", "label", "titleEn", "heading")
            )
            match = re.search(r"(?:^|[-_ ])u(?:nit)?[-_ ]?(\d+)", label, re.I)
            if not match:
                match = re.search(r"\bUnit\s*(\d+)", label, re.I)
            number = int(match.group(1)) if match else int(unit.get("order") or len(by_unit) + 1)
            notes = []
            for word in unit.get("words", []):
                notes.append({
                    "word": clean(str(word.get("word") or word.get("phrase") or "")),
                    "variant": clean(str(word.get("variant") or "")),
                    "phonetic": clean(str(word.get("ipa") or "")),
                    "pos": clean(str(word.get("pos") or "")),
                    "meaning": clean(str(word.get("meaning") or "")),
                    "notes": [
                        {"tag": clean(str(note.get("tag") or "")),
                         "text": clean(str(note.get("text") or ""))}
                        for note in word.get("mnemonic", [])
                    ],
                })
            by_unit[number] = notes
        result.append(by_unit)
    return result


def build(source: Path) -> dict[str, Any]:
    if not source.is_dir():
        raise SystemExit(f"source directory does not exist: {source}")
    vocab_path = source / "assets" / "vocab-5-books" / "data.js"
    vocab_by_volume = parse_vocabulary(vocab_path)
    if len(vocab_by_volume) != len(VOLUMES):
        raise SystemExit("vocabulary volume count does not match curriculum volumes")

    volumes: list[dict[str, Any]] = []
    grammar_guides: list[dict[str, Any]] = []
    practice_sets: list[dict[str, Any]] = []
    total_articles = total_reading_questions = total_grammar_sections = 0

    for volume_index, config in enumerate(VOLUMES):
        volume_id, grade, label, reading_name, grammar_name, essay_name, quiz_names = config
        reading_root = source / reading_name
        lesson_paths = sorted(
            (p.parent for p in reading_root.glob("*/index.html")),
            key=lambda p: natural_key(p.name),
        )
        essays = parse_essays(source / "assets" / essay_name / "data.js", volume_id)
        guide = parse_grammar(source / grammar_name / "index.html", volume_id)
        grammar_guides.append(guide)

        volume_sets: list[dict[str, Any]] = []
        for quiz_name in quiz_names:
            quiz = parse_practice_set(source / quiz_name, f"{volume_id}-{quiz_name}")
            practice_sets.append(quiz)
            volume_sets.append(quiz)
        set_ids = [quiz["id"] for quiz in volume_sets]

        lessons: list[dict[str, Any]] = []
        for page_dir in lesson_paths:
            page_id = f"{volume_id}-{page_dir.name}"
            page = parse_reading_page(page_dir / "index.html", page_id, page_dir.name)
            number = page["unitNo"]
            key_points: list[dict[str, str]] = []
            for article in page["articles"]:
                for block in article["blocks"]:
                    # Some older Starter pages omit the descriptive class on
                    # vocabulary/phrase blocks.  Their headings are still the
                    # teaching points, so keep every block except the whole
                    # text summary and the reading guide.
                    if block["kind"] not in {"summary", "guide"} and block["text"]:
                        key_points.append({
                            "title": f"{article['title']} · {block['title']}",
                            "text": block["text"],
                        })
            lessons.append({
                "id": page_id,
                "label": page["label"],
                "unitNo": number,
                "articles": page["articles"],
                "keyPoints": key_points,
                "vocabulary": vocab_by_volume[volume_index].get(number, []) if number else [],
                "questions": page["questions"],
                "practiceSetIds": set_ids,
                "grammarGuideId": volume_id,
                "writing": essays.get(number, {"patterns": [], "essays": []}),
            })
            total_articles += len(page["articles"])
            total_reading_questions += len(page["questions"])
        total_grammar_sections += len(guide["sections"])
        volumes.append({
            "id": volume_id,
            "grade": grade,
            "label": label,
            "lessons": lessons,
        })

    practice_questions = sum(len(item["questions"]) for item in practice_sets)
    # Count directly from source data so starter pages do not affect the total.
    essay_count = 0
    pattern_count = 0
    for config in VOLUMES:
        for data in parse_essays(
            source / "assets" / config[5] / "data.js", config[0]
        ).values():
            essay_count += len(data["essays"])
            pattern_count += len(data["patterns"])
    vocabulary_count = sum(len(words) for volume in vocab_by_volume for words in volume.values())

    stats = {
        "grades": len({volume["grade"] for volume in volumes}),
        "volumes": len(volumes),
        "lessons": sum(len(volume["lessons"]) for volume in volumes),
        "articles": total_articles,
        "readingQuestions": total_reading_questions,
        "grammarLessons": total_grammar_sections,
        "practiceSets": len(practice_sets),
        "practiceQuestions": practice_questions,
        "essays": essay_count,
        "writingPatterns": pattern_count,
        "vocabulary": vocabulary_count,
        "questions": total_reading_questions + practice_questions,
    }
    all_questions = [
        question
        for volume in volumes
        for lesson in volume["lessons"]
        for question in lesson["questions"]
    ] + [
        question
        for practice_set in practice_sets
        for question in practice_set["questions"]
    ]
    malformed = [
        question["id"]
        for question in all_questions
        if not question["stem"]
        or not question["options"]
        or not 0 <= question["answer"] < len(question["options"])
    ]
    if malformed:
        raise SystemExit(f"malformed choice questions: {', '.join(malformed[:10])}")
    if any(not lesson["articles"] for volume in volumes for lesson in volume["lessons"]):
        raise SystemExit("a lesson has no reading articles")
    if any(not practice_set["questions"] for practice_set in practice_sets):
        raise SystemExit("a practice set has no questions")
    return {
        "version": 1,
        "source": {
            "name": "初中英语资料站（english-materials）",
            "url": SOURCE_URL,
            "site": SITE_URL,
            "codeLicense": "MIT",
            "contentLicense": "CC BY-NC-SA 4.0；教材转录内容版权归人民教育出版社",
            "usage": "仅限个人学习、教学与教研参考，不得商业使用；教材转录内容不得单独抽取或再分发。",
            "note": "九年级下册来自网传电子版，仅供教师参考。",
        },
        "stats": stats,
        "grammarGuides": grammar_guides,
        "practiceSets": practice_sets,
        "volumes": volumes,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    bundle = build(args.source.resolve())
    args.out.parent.mkdir(parents=True, exist_ok=True)
    encoded = json.dumps(bundle, ensure_ascii=False, separators=(",", ":"))
    args.out.write_text(encoded + "\n", encoding="utf-8", newline="\n")
    stats = bundle["stats"]
    print(f"materials = {args.out} ({args.out.stat().st_size // 1024} KB)")
    print(" ".join(f"{key}={value}" for key, value in stats.items()))


if __name__ == "__main__":
    main()
