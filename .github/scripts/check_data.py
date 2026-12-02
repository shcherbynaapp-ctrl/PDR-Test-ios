#!/usr/bin/env python3
"""Checks the offline data bundle: every question has a valid answer and its
pictures exist, every ПДР link points to a real point, every sign has a picture."""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
B = os.path.join(ROOT, "PDRTest", "PDRData.bundle")

bank = json.load(open(os.path.join(B, "bank.json"), encoding="utf-8"))
rules = json.load(open(os.path.join(B, "rules.json"), encoding="utf-8"))
signs = json.load(open(os.path.join(B, "signs.json"), encoding="utf-8"))
points = {p["n"] for s in rules["sections"] for p in s["points"]}
sections = {s["id"] for s in bank["sections"]}
problems = []
ids = set()
for q in bank["questions"]:
    if q["id"] in ids:
        problems.append(f"{q['id']}: duplicate id")
    ids.add(q["id"])
    if q["s"] not in sections:
        problems.append(f"{q['id']}: unknown section {q['s']}")
    if not 0 <= q["c"] < len(q["o"]) or len(q["o"]) < 2:
        problems.append(f"{q['id']}: bad answer index")
    for img in q.get("i", []):
        if not os.path.exists(os.path.join(B, "q", img)):
            problems.append(f"{q['id']}: missing picture {img}")
    if q.get("r") and q["r"] not in points:
        problems.append(f"{q['id']}: unknown ПДР point {q['r']}")
for g in signs["groups"]:
    for s in g["signs"]:
        if not os.path.exists(os.path.join(B, "s", s["n"] + ".png")):
            problems.append(f"sign {s['n']}: missing picture")
if problems:
    print("\n".join("::error::" + p for p in problems[:50]))
    sys.exit(1)
print(f"data OK: {len(bank['questions'])} questions, {len(points)} ПДР points, "
      f"{sum(len(g['signs']) for g in signs['groups'])} signs")
