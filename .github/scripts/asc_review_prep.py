#!/usr/bin/env python3
"""Fills what App Review needs and the API can set, then says what is left.

- App Review notes of the version being prepared, from appstore/review/notes.txt
  (and "sign-in required" off). The contact is left as it is.
- Every subscription (week / month / year):
  * localizations: missing languages from appstore/review/subscriptions.json
    are added; existing ones are kept;
  * review screenshot: appstore/review/paywall.png is uploaded if there is none
    or the previous upload failed;
  * availability (countries): copied from another subscription that has it,
    if this one has none;
  * prices: only counted and compared, they are set by hand.
It never submits anything for review and never touches the build or texts.

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUNDLE_ID.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_store_texts import EDITABLE, api, every
from asc_screenshots import put_file

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
REVIEW = os.path.join(ROOT, "appstore", "review")
out = []


def say(text):
    print(text)
    out.append(text)


def get(path):
    try:
        return api("GET", path)
    except RuntimeError as e:
        print(f"::warning::{path}: {e}")
        return {}


def review_notes(version_id):
    notes = open(os.path.join(REVIEW, "notes.txt"), encoding="utf-8").read().strip()
    attrs = {"notes": notes, "demoAccountRequired": False}
    detail = get(f"/appStoreVersions/{version_id}/appStoreReviewDetail").get("data")
    if detail:
        api("PATCH", f"/appStoreReviewDetails/{detail['id']}",
            {"data": {"type": "appStoreReviewDetails", "id": detail["id"], "attributes": attrs}})
    else:
        # A new version: take the contact from the latest version that has one.
        app_id = api("GET", f"/appStoreVersions/{version_id}/app")["data"]["id"]
        for v in every(f"/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=20"):
            prev = get(f"/appStoreVersions/{v['id']}/appStoreReviewDetail").get("data")
            if v["id"] != version_id and prev and prev["attributes"].get("contactEmail"):
                attrs.update({k: prev["attributes"][k] for k in
                              ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")})
                break
        api("POST", "/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": attrs,
            "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}}}})
    say(f"- ✓ Notes для ревьюера записаны ({len(notes)} символов), Sign-in required выключен")


def localizations(sub, texts):
    have = {l["attributes"]["locale"]: l for l in every(f"/subscriptions/{sub['id']}/subscriptionLocalizations?limit=50")}
    added = []
    for code, t in texts.items():
        if code in have:
            a = have[code]["attributes"]
            if not a.get("description"):
                api("PATCH", f"/subscriptionLocalizations/{have[code]['id']}", {"data": {
                    "type": "subscriptionLocalizations", "id": have[code]["id"],
                    "attributes": {"description": t["description"]}}})
                added.append(f"{code} (описание)")
            continue
        api("POST", "/subscriptionLocalizations", {"data": {"type": "subscriptionLocalizations",
            "attributes": {"locale": code, "name": t["name"], "description": t["description"]},
            "relationships": {"subscription": {"data": {"type": "subscriptions", "id": sub["id"]}}}}})
        added.append(code)
    final = sorted(set(have) | set(texts))
    return f"языки {', '.join(final)}" + (f" (добавлено: {', '.join(added)})" if added else "")


def screenshot(sub):
    shot = get(f"/subscriptions/{sub['id']}/appStoreReviewScreenshot").get("data")
    state = ((shot or {}).get("attributes", {}).get("assetDeliveryState") or {}).get("state")
    if shot and state not in ("FAILED", None):
        return f"скриншот есть ({state})"
    if shot:
        api("DELETE", f"/subscriptionAppStoreReviewScreenshots/{shot['id']}")
    path = os.path.join(REVIEW, "paywall.png")
    made = api("POST", "/subscriptionAppStoreReviewScreenshots", {"data": {
        "type": "subscriptionAppStoreReviewScreenshots",
        "attributes": {"fileName": "paywall.png", "fileSize": os.path.getsize(path)},
        "relationships": {"subscription": {"data": {"type": "subscriptions", "id": sub["id"]}}}}})["data"]
    md5 = put_file(path, made["attributes"]["uploadOperations"])
    api("PATCH", f"/subscriptionAppStoreReviewScreenshots/{made['id']}", {"data": {
        "type": "subscriptionAppStoreReviewScreenshots", "id": made["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": md5}}})
    return "скриншот загружен"


def availability(sub):
    data = get(f"/subscriptions/{sub['id']}/subscriptionAvailability").get("data")
    if not data:
        return None, []
    terr = every(f"/subscriptionAvailabilities/{data['id']}/availableTerritories?limit=200")
    return data, [t["id"] for t in terr]


def main():
    bundle = os.environ["BUNDLE_ID"]
    app_id = api("GET", f"/apps?filter[bundleId]={bundle}")["data"][0]["id"]
    version = next((v for v in every(f"/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=20")
                    if v["attributes"]["appStoreState"] in EDITABLE), None)
    if not version:
        sys.exit("::error::No version being prepared")
    say("## Подготовка к ревью")
    say("")
    say("### Версия")
    review_notes(version["id"])

    say("")
    say("### Подписки")
    texts = json.load(open(os.path.join(REVIEW, "subscriptions.json"), encoding="utf-8"))
    subs = []
    for g in every(f"/apps/{app_id}/subscriptionGroups?limit=50"):
        glocs = every(f"/subscriptionGroups/{g['id']}/subscriptionGroupLocalizations?limit=50")
        say(f"- группа {g['attributes'].get('referenceName')}: локализации группы "
            f"{', '.join(l['attributes']['locale'] for l in glocs) or 'НЕТ — заполните App Store Localization группы'}")
        subs += every(f"/subscriptionGroups/{g['id']}/subscriptions?limit=50")

    avail = {s["id"]: availability(s) for s in subs}
    donor = next((a for a in avail.values() if a[1]), (None, []))
    prices = {s["id"]: len(every(f"/subscriptions/{s['id']}/prices?limit=200")) for s in subs}
    most = max(prices.values() or [0])

    for s in sorted(subs, key=lambda s: s["attributes"]["productId"]):
        pid = s["attributes"]["productId"]
        parts = []
        try:
            parts.append(localizations(s, texts.get(pid, {})))
        except RuntimeError as e:
            parts.append(f"локализации: ошибка {e}")
        try:
            parts.append(screenshot(s))
        except RuntimeError as e:
            parts.append(f"скриншот: ошибка {e}")
        data, terr = avail[s["id"]]
        if not terr and donor[1]:
            try:
                api("POST", "/subscriptionAvailabilities", {"data": {"type": "subscriptionAvailabilities",
                    "attributes": {"availableInNewTerritories": donor[0]["attributes"].get("availableInNewTerritories", True)},
                    "relationships": {
                        "subscription": {"data": {"type": "subscriptions", "id": s["id"]}},
                        "availableTerritories": {"data": [{"type": "territories", "id": t} for t in donor[1]]}}}})
                parts.append(f"страны скопированы ({len(donor[1])})")
            except RuntimeError as e:
                parts.append(f"страны: ошибка {e}")
        else:
            parts.append(f"стран: {len(terr)}" if terr else "СТРАН НЕТ — Availability → выбрать страны")
        n = prices[s["id"]]
        parts.append(f"цен: {n}" + ("" if n and n >= most else " — МЕНЬШЕ, чем у других: Subscription Prices → проверить все страны"))
        if prices[s["id"]] == 0:
            parts.append("ЦЕНЫ НЕТ — Subscription Prices → Add")
        state = api("GET", f"/subscriptions/{s['id']}")["data"]["attributes"].get("state")
        say(f"- {'✓' if state == 'READY_TO_SUBMIT' else '•'} {pid}: {state}; " + "; ".join(parts))

    say("")
    say("Статус MISSING_METADATA может обновиться через пару минут. Потом запустите Release audit.")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
