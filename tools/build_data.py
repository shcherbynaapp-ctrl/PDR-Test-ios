#!/usr/bin/env python3
"""Builds the offline data bundle of the app (PDRTest/PDRData.bundle).

Sources (cloned by the caller, paths given as arguments):
  --questions  checkout of github.com/Brut322/pdr-test (MIT): the official ГСЦ МВС
               exam base (order No. 225 of 29.10.2025) extracted from the PDFs,
               with answers and illustrations.
  --rules      checkout of a repository with content/pdr_uk.json (the text of the
               Rules of the Road, КМУ resolution No. 1306, an official document),
               content/sign_names_uk.json and app/img/signs/*.png (road sign
               pictures from Wikimedia Commons, public domain).

Writes:
  bank.json    sections and questions, each question linked to the ПДР point that
               best matches it (TF-IDF over the point's blocks, no AI)
  rules.json   ПДР text by section and point
  signs.json   road signs by group with name and the description from section 33
  q/*.jpg      question illustrations, recompressed
  s/*.png      road sign pictures, downscaled

    python3 tools/build_data.py --questions SRC1 --rules SRC2 --out PDRTest/PDRData.bundle
"""
import argparse
import json
import math
import os
import re
import shutil
from collections import Counter, defaultdict

from PIL import Image

SIGN_GROUPS = {
    "1": "Попереджувальні знаки", "2": "Знаки пріоритету", "3": "Заборонні знаки",
    "4": "Наказові знаки", "5": "Інформаційно-вказівні знаки", "6": "Знаки сервісу",
    "7": "Таблички до дорожніх знаків",
}
# Sections the app studies as “themes”: 1–39 are common to all categories,
# then four extra sections per category group.
HARD_SECTIONS = {"8.1": 1.0, "16.1": 1.0, "16.2": 1.6, "14": 1.0, "15": 0.8, "33.7": 0.6, "34": 0.8, "35": 0.4}

STOP = set("""і й та а але або чи що як це цей ця ці той та те ті не ні на в у з із зі до від по для при про під над за
між через після перед без його її їх він вона вони воно який яка яке які чий якщо коли де куди тільки лише також ще
вже бути є був була були буде мають має може можуть повинен повинна повинні слід якщо разом відповіді зазначені
пунктах пункті""".split())


def stem(word):
    return word[:6] if len(word) > 6 else word


def tokens(text):
    text = re.sub(r"\{\w+:([^}]*)\}", r" \1 ", text.lower()).replace("’", "'")
    return [stem(w) for w in re.findall(r"[a-zа-щьюяґєії'0-9.]+", text) if w not in STOP and len(w) > 2]


def clean(text):
    """ПДР markup → plain markdown: {s:1.1} and {m:1.1} become the bare number."""
    text = re.sub(r"\{s:([^}]*)\}", r"\1", text)
    text = re.sub(r"\{m:([^}]*)\}", r"\1", text)
    return text.replace("****", "")


def sign_refs(text):
    return re.findall(r"\{s:([^}]*)\}", text)


def nice_name(name):
    """«ОБГІН» → «Обгін»; «ДОДАТКОВІ ПИТАННЯ ЩОДО КАТЕГОРІЙ В1, В (ЗАГАЛЬНІ)» → «Категорії B1, B: загальні»."""
    name = re.sub(r"\s+", " ", name.replace("ЩОДОКАТЕГОРІЙ", "ЩОДО КАТЕГОРІЙ ")).strip()
    name = name.replace("БУДОВА И", "БУДОВА І").replace("ВІДПОВІЛЬНІСТЬ", "ВІДПОВІДАЛЬНІСТЬ")
    m = re.match(r"ДОДАТКОВІ ПИТАННЯ ЩОДО КАТЕГОРІ([ЙЇ])\s*(.+?)\s*\((.+)\)$", name)
    if m:
        cats = m.group(2).replace("В", "B").replace("А", "A").replace("С", "C").replace("Т", "T").replace("Е", "E")
        cats = re.sub(r",\s*", ", ", cats)
        word = "Категорія" if m.group(1) == "Ї" else "Категорії"
        return f"{word} {cats}: {m.group(3).lower()}"
    low = name.lower()
    low = low[0].upper() + low[1:]
    return low.replace("пдр", "ПДР")


def major(section_id):
    return int(section_id.split(".")[0])


def build_rules(src):
    raw = json.load(open(os.path.join(src, "content", "pdr_uk.json"), encoding="utf-8"))["sections"]
    meta_path = os.path.join(src, "content", "meta.json")
    meta = json.load(open(meta_path, encoding="utf-8")) if os.path.exists(meta_path) else {}
    sections = []
    for s in raw:
        points = []
        for p in s["points"]:
            blocks = []
            for b in p["blocks"]:
                block = {"t": b["t"], "x": clean(b["uk"])}
                if b.get("label"):
                    block["l"] = b["label"]
                refs = sign_refs(b["uk"])
                if refs:
                    block["s"] = sorted(set(refs), key=refs.index)
                blocks.append(block)
            points.append({"n": p["n"], "b": blocks})
        sections.append({"n": s["n"], "title": s["title"]["uk"], "points": points})
    edition = meta.get("edition", "")
    return {"edition": edition, "source": "Постанова КМУ № 1306 від 10.10.2001 «Про Правила дорожнього руху»",
            "sections": sections}, raw


def build_signs(src, raw_rules, out_dir):
    names = json.load(open(os.path.join(src, "content", "sign_names_uk.json"), encoding="utf-8"))["sign"]
    img_dir = os.path.join(src, "app", "img", "signs")
    files = {f[:-4] for f in os.listdir(img_dir) if f.endswith(".png")}
    s33 = next(s for s in raw_rules if s["n"] == 33)
    # Descriptions: the bold header block that names the sign, plus the blocks
    # after it until the next header.
    own, other = defaultdict(list), defaultdict(list)
    point_of = {}
    for p in s33["points"]:
        current = []
        for b in p["blocks"]:
            text = b["uk"]
            if text.startswith("**") and text.count("**") >= 2:
                header, rest = text[2:].split("**", 1)
                current = sign_refs(header)
                rest = clean(rest).lstrip(" .").strip()
                for n in current:
                    point_of.setdefault(n, p["n"])
                    if rest:
                        own[n].append(rest)
                continue
            for n in current:
                own[n].append(clean(text))
            for n in sign_refs(text):
                point_of.setdefault(n, p["n"])
                if n not in current and clean(text) not in other[n]:
                    other[n].append(clean(text))
    desc = {n: (own[n] + [t for t in other[n] if t not in own[n]])[:5] for n in set(own) | set(other)}
    os.makedirs(os.path.join(out_dir, "s"), exist_ok=True)

    def key(n):
        return [int(x) if x.isdigit() else 0 for x in re.split(r"[.\-]", n)]

    groups = defaultdict(list)
    for n in sorted(set(names) | {f for f in files if f in names or f.split("-")[0] in names}, key=key):
        if n not in files:
            continue
        base = n.split("-")[0]
        name = names.get(n) or names.get(base, "")
        variant = n.split("-")[1] if "-" in n else ""
        if variant:
            name = f"{name} ({variant.lstrip('0')})"
        im = Image.open(os.path.join(img_dir, n + ".png")).convert("RGBA")
        im.thumbnail((240, 240), Image.LANCZOS)
        im.save(os.path.join(out_dir, "s", n + ".png"), optimize=True)
        text = desc.get(n) or desc.get(base) or []
        groups[n.split(".")[0]].append({"n": n, "name": name, "d": text, "p": point_of.get(base, "")})
    return {"groups": [{"id": g, "name": SIGN_GROUPS[g], "signs": groups[g]} for g in sorted(groups, key=int)]}


def link_rules(questions, raw_rules):
    """For each question in sections 1–34, the ПДР point whose text best matches
    the question and its correct answer (TF-IDF cosine, restricted to the
    matching ПДР section; for road sign subsections to the matching point)."""
    docs = []  # (section, point, tokens)
    for s in raw_rules:
        for p in s["points"]:
            text = " ".join(b["uk"] for b in p["blocks"])
            docs.append((s["n"], p["n"], Counter(tokens(text))))
    df = Counter()
    for _, _, tf in docs:
        df.update(tf.keys())
    n_docs = len(docs)

    def vec(tf):
        v = {w: (1 + math.log(c)) * math.log(n_docs / (1 + df.get(w, 0)) + 1) for w, c in tf.items()}
        norm = math.sqrt(sum(x * x for x in v.values())) or 1
        return {w: x / norm for w, x in v.items()}

    doc_vecs = [(s, p, vec(tf)) for s, p, tf in docs]
    linked = 0
    for q in questions:
        m = major(q["section"])
        if m > 34:
            continue
        query = Counter(tokens(q["text"]))
        query.update({w: 2 for w in tokens(q["options"][q["correctIndex"]])})
        qv = vec(query)
        cands = [(s, p, v) for s, p, v in doc_vecs if s == m]
        if q["section"].startswith("33."):
            cands = [c for c in cands if c[1] == q["section"]] or cands
        best, score = None, 0.0
        for s, p, v in cands:
            sim = sum(x * v.get(w, 0) for w, x in qv.items())
            if sim > score:
                best, score = p, sim
        q["_rule"] = best if score >= 0.08 else None
        q["_section_rule"] = m
        linked += q["_rule"] is not None
    return linked


def hardness(q):
    score = HARD_SECTIONS.get(q["section"], 0.0)
    score += 0.35 * max(0, len(q["options"]) - 3)
    if any(re.search(r"[Вв]ідповіді.*\d.*\d", o) for o in q["options"]):
        score += 0.5
    if q.get("images"):
        score += 0.3
    score += min(len(q["text"]), 400) / 400 * 0.5
    score += min(sum(len(o) for o in q["options"]), 600) / 600 * 0.4
    return score


def build_bank(src, raw_rules, out_dir):
    data = json.load(open(os.path.join(src, "data", "questions.json"), encoding="utf-8"))
    questions = data["questions"]
    linked = link_rules(questions, raw_rules)
    # Top-100 hard questions among the B-category exam pool (sections 1–39, 44–47).
    pool = [q for q in questions if major(q["section"]) <= 39 or 44 <= major(q["section"]) <= 47]
    hard = {q["id"] for q in sorted(pool, key=hardness, reverse=True)[:100]}

    os.makedirs(os.path.join(out_dir, "q"), exist_ok=True)
    out_questions = []
    for q in questions:
        imgs = []
        for i, path in enumerate(q.get("images") or []):
            name = f"{q['id']}" + (f"_{i + 1}" if i else "") + ".jpg"
            im = Image.open(os.path.join(src, path))
            if im.mode in ("RGBA", "LA", "P"):
                im = im.convert("RGBA")
                bg = Image.new("RGB", im.size, (255, 255, 255))
                bg.paste(im, mask=im.split()[-1])
                im = bg
            else:
                im = im.convert("RGB")
            if im.width > 1000:
                im = im.resize((1000, round(im.height * 1000 / im.width)), Image.LANCZOS)
            im.save(os.path.join(out_dir, "q", name), "JPEG", quality=80, optimize=True, progressive=True)
            imgs.append(name)
        item = {"id": q["id"], "s": q["section"], "n": q["number"], "t": q["text"].strip(),
                "o": [o.strip() for o in q["options"]], "c": q["correctIndex"]}
        if imgs:
            item["i"] = imgs
        if q.get("_rule"):
            item["r"] = q["_rule"]
        if q["id"] in hard:
            item["h"] = 1
        out_questions.append(item)
    sections = [{"id": s["id"], "name": nice_name(s["name"])} for s in data["sections"]]
    return {"source": "Екзаменаційні питання ГСЦ МВС, наказ від 29.10.2025 № 225",
            "sections": sections, "questions": out_questions}, linked


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--questions", required=True)
    ap.add_argument("--rules", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    if os.path.isdir(a.out):
        shutil.rmtree(a.out)
    os.makedirs(a.out)
    rules, raw_rules = build_rules(a.rules)
    signs = build_signs(a.rules, raw_rules, a.out)
    bank, linked = build_bank(a.questions, raw_rules, a.out)
    for name, obj in (("rules.json", rules), ("signs.json", signs), ("bank.json", bank)):
        with open(os.path.join(a.out, name), "w", encoding="utf-8") as f:
            json.dump(obj, f, ensure_ascii=False, separators=(",", ":"))
    n_signs = sum(len(g["signs"]) for g in signs["groups"])
    print(f"questions: {len(bank['questions'])}, linked to a ПДР point: {linked}, signs: {n_signs}, "
          f"rules sections: {len(rules['sections'])}")


if __name__ == "__main__":
    main()
