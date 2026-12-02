#!/usr/bin/env python3
"""Puts the composed screenshots into App Store Connect.

For every language folder in SHOTS_DIR (named by App Store locale, e.g. de-DE)
it replaces the iPhone 6.9" screenshots (display type APP_IPHONE_67) of that
language on the version being prepared: old ones are deleted, the new 1.png,
2.png, ... are uploaded in order. Languages the version does not have yet are
skipped (run the App Store texts workflow first). Other device sizes and the
texts are not touched.

Usage: asc_screenshots.py SHOTS_DIR
Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUNDLE_ID, ONLY (optional codes).
"""
import hashlib
import os
import sys
import time
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_store_texts import EDITABLE, api, every  # same login and request helpers

DISPLAY = "APP_IPHONE_67"


def put_file(path, operations):
    data = open(path, "rb").read()
    for op in operations:
        chunk = data[op["offset"]:op["offset"] + op["length"]]
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        req = urllib.request.Request(op["url"], data=chunk, method=op["method"], headers=headers)
        for attempt in range(4):
            try:
                urllib.request.urlopen(req, timeout=120).read()
                break
            except Exception:
                if attempt == 3:
                    raise
                time.sleep(5 * (attempt + 1))
    return hashlib.md5(data).hexdigest()


def replace_set(loc_id, files):
    sets = every(f"/appStoreVersionLocalizations/{loc_id}/appScreenshotSets?limit=50")
    target = next((s for s in sets if s["attributes"]["screenshotDisplayType"] == DISPLAY), None)
    if target:
        for shot in every(f"/appScreenshotSets/{target['id']}/appScreenshots?limit=50"):
            api("DELETE", f"/appScreenshots/{shot['id']}")
    else:
        target = api("POST", "/appScreenshotSets", {"data": {
            "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": DISPLAY},
            "relationships": {"appStoreVersionLocalization": {
                "data": {"type": "appStoreVersionLocalizations", "id": loc_id}}}}})["data"]
    for path in files:
        made = api("POST", "/appScreenshots", {"data": {
            "type": "appScreenshots",
            "attributes": {"fileName": os.path.basename(path), "fileSize": os.path.getsize(path)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": target["id"]}}}}})["data"]
        md5 = put_file(path, made["attributes"]["uploadOperations"])
        api("PATCH", f"/appScreenshots/{made['id']}", {"data": {
            "type": "appScreenshots", "id": made["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": md5}}})


def main():
    shots = sys.argv[1]
    only = {x.strip() for x in os.environ.get("ONLY", "").split(",") if x.strip()}
    bundle = os.environ["BUNDLE_ID"]
    app = api("GET", f"/apps?filter[bundleId]={bundle}")["data"][0]["id"]
    version = next(v for v in every(f"/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=20")
                   if v["attributes"]["appStoreState"] in EDITABLE)
    locs = {l["attributes"]["locale"]: l["id"] for l in
            every(f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations?limit=200")}

    done, problems = [], []
    for code in sorted(os.listdir(shots)):
        if only and code not in only:
            continue
        files = sorted((os.path.join(shots, code, f) for f in os.listdir(os.path.join(shots, code)) if f.endswith(".png")),
                       key=lambda p: int(os.path.basename(p).split(".")[0]))
        loc_id = locs.get(code)
        if not loc_id:
            problems.append(f"{code}: the version has no such language yet")
            continue
        try:
            replace_set(loc_id, files)
            done.append(code)
            print(f"✓ {code}: {len(files)} screenshots")
        except RuntimeError as e:
            problems.append(f"{code}: {e}")
            print(f"✗ {code}: {e}")

    lines = [f"## Скриншоты: загружено {len(done)} языков", ""] + [f"- ✓ {c}" for c in done]
    if problems:
        lines += ["", "### Не загрузилось"] + [f"- ✗ {p}" for p in problems]
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    print("\n".join(lines))
    if not done:
        sys.exit(1)


if __name__ == "__main__":
    main()
