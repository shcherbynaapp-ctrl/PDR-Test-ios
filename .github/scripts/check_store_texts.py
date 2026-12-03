#!/usr/bin/env python3
"""Checks appstore/locales.json before it is uploaded.

- Apple's length limits: subtitle 30, keywords 100, promotional text 170,
  description 4000 characters.
- Name: the default one, or a language's own "name" (30 characters).
- Keywords: no repeats inside a language, none of the app name's words, none of
  the words already in that language's subtitle (Apple indexes those anyway).
- Languages that one storefront indexes together (storeGroups) share no keywords.
Exits with an error listing every problem, so nothing half-checked is uploaded.
"""
import json
import os
import re
import sys

LIMITS = {"subtitle": 30, "keywords": 100, "promotionalText": 170, "description": 4000}
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")


def words(text):
    return {w for w in re.split(r"[\s,&/\-·:]+", text.lower()) if w}


def main():
    cfg = json.load(open(os.path.join(ROOT, "appstore", "locales.json"), encoding="utf-8"))
    problems = []
    by_code, seen_codes = {}, set()
    for loc in cfg["locales"]:
        code = loc["codes"][0]
        if code in seen_codes:
            problems.append(f"{code}: listed twice")
        seen_codes.add(code)
        name = loc.get("name", cfg["name"])
        name_words = words(name) - {"for"}
        if len(name) > 30:
            problems.append(f"{code}: name is {len(name)} characters (max 30)")
        for field, limit in LIMITS.items():
            if len(loc[field]) > limit:
                problems.append(f"{code}: {field} is {len(loc[field])} characters (max {limit})")
        kws = [k.strip().lower() for k in loc["keywords"].split(",")]
        if any(k != k.strip() or not k for k in loc["keywords"].split(",")):
            problems.append(f"{code}: keywords have empty items or spaces after commas")
        dup = {k for k in kws if kws.count(k) > 1}
        if dup:
            problems.append(f"{code}: repeated keywords {sorted(dup)}")
        clash = {k for k in kws if words(k) & name_words}
        if clash:
            problems.append(f"{code}: keywords repeat the app name {sorted(clash)}")
        sub = {k for k in kws if words(k) & words(loc["subtitle"])}
        if sub:
            problems.append(f"{code}: keywords repeat the subtitle {sorted(sub)}")
        by_code[code] = set(kws)
    for store, codes in cfg.get("storeGroups", {}).items():
        for i, a in enumerate(codes):
            for b in codes[i + 1:]:
                common = by_code.get(a, set()) & by_code.get(b, set())
                if common:
                    problems.append(f"{store}: {a} and {b} share keywords {sorted(common)}")
    if problems:
        print("\n".join("::error::" + p for p in problems))
        sys.exit(1)
    print(f"OK: {len(cfg['locales'])} languages pass the checks")


if __name__ == "__main__":
    main()
