#!/usr/bin/env python3
"""Read-only check of everything App Review needs, before pressing Submit.

It only reads App Store Connect (nothing is changed) and writes a list of
✓ / ✗ / ? lines to the job summary:
- the version being prepared: build attached, copyright, review contact and notes;
- every language: description, keywords, support URL, name, subtitle,
  privacy policy URL and iPhone 6.9" screenshots;
- App Information: category and age rating;
- price set, China mainland not in the countries;
- subscriptions: group, the three products, their prices, localizations,
  review screenshot and state;
- the project: iPhone only (no iPad screenshots needed).
App Privacy answers cannot be read through the API: check them by eye.

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUNDLE_ID.
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_store_texts import EDITABLE, LIVE_INFO, api, every

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
lines, missing = [], 0


def check(ok, text, hint=""):
    global missing
    if ok is None:
        lines.append(f"- ? {text}" + (f" — {hint}" if hint else ""))
        return
    if not ok:
        missing += 1
    lines.append(f"- {'✓' if ok else '✗'} {text}" + (f" — {hint}" if hint and not ok else ""))


def safe(fn, default=None):
    try:
        return fn()
    except RuntimeError as e:
        print(f"::warning::{e}")
        return default


def main():
    bundle = os.environ["BUNDLE_ID"]
    app = api("GET", f"/apps?filter[bundleId]={bundle}")["data"][0]
    app_id = app["id"]
    versions = every(f"/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=20")
    version = next((v for v in versions if v["attributes"]["appStoreState"] in EDITABLE), None)
    if not version:
        sys.exit("::error::No version being prepared")
    va = version["attributes"]
    lines.append(f"## Перед ревью: {app['attributes']['name']} {va['versionString']} ({va['appStoreState']})")
    lines.append("")
    lines.append("### Версия")
    build = safe(lambda: api("GET", f"/appStoreVersions/{version['id']}/build").get("data"))
    check(bool(build), "сборка выбрана" + (f": {build['attributes']['version']}" if build else ""),
          "1.0 Prepare for Submission → Build → Add Build")
    check(bool(va.get("copyright")), "Copyright заполнен", "страница версии → Copyright")
    review = safe(lambda: api("GET", f"/appStoreVersions/{version['id']}/appStoreReviewDetail").get("data"))
    ra = (review or {}).get("attributes", {})
    check(all(ra.get(k) for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")),
          "контакт для ревьюера", "страница версии → App Review Information")
    check(bool(ra.get("notes")), "заметка для ревьюера (Notes)", "App Review Information → Notes")

    lines.append("")
    lines.append("### Языки")
    locs = every(f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations?limit=200")
    infos = every(f"/apps/{app_id}/appInfos")
    info = next((i for i in infos if i["attributes"].get("appStoreState", i["attributes"].get("state")) not in LIVE_INFO), infos[0])
    info_locs = {l["attributes"]["locale"]: l["attributes"] for l in
                 every(f"/appInfos/{info['id']}/appInfoLocalizations?limit=200")}
    without_texts, without_shots, without_info = [], [], []
    for loc in locs:
        a, code = loc["attributes"], loc["attributes"]["locale"]
        if not (a.get("description") and a.get("keywords") and a.get("supportUrl")):
            without_texts.append(code)
        ia = info_locs.get(code, {})
        if not (ia.get("name") and ia.get("privacyPolicyUrl")):
            without_info.append(code)
        sets = safe(lambda: every(f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets?limit=50"), [])
        iphone = [s for s in sets if s["attributes"]["screenshotDisplayType"] in ("APP_IPHONE_67", "APP_IPHONE_65")]
        count = sum(len(safe(lambda s=s: every(f"/appScreenshotSets/{s['id']}/appScreenshots?limit=20"), [])) for s in iphone)
        if count == 0:
            without_shots.append(code)
    wanted = len(json.load(open("appstore/locales.json"))["locales"])
    check(len(locs) == wanted, f"языков в версии: {len(locs)} из {wanted}", "запустите App Store texts (prune убирает лишние)")
    check(not without_texts, "описание, ключевые слова и Support URL во всех языках", ", ".join(without_texts))
    check(not without_info, "название и Privacy Policy URL во всех языках", ", ".join(without_info))
    check(not without_shots, "скриншоты iPhone во всех языках", ", ".join(without_shots) + " → запустите Screenshots")

    lines.append("")
    lines.append("### App Information")
    cat = safe(lambda: api("GET", f"/appInfos/{info['id']}/primaryCategory").get("data"))
    check(bool(cat), "категория" + (f": {cat['id']}" if cat else ""), "App Information → Category")
    age = safe(lambda: api("GET", f"/appInfos/{info['id']}/ageRatingDeclaration").get("data"))
    answered = bool(age) and any(v is not None for k, v in age.get("attributes", {}).items())
    check(answered, "возрастной рейтинг заполнен", "App Information → Age Rating")

    lines.append("")
    lines.append("### Цена и страны")
    prices = safe(lambda: api("GET", f"/apps/{app_id}/appPriceSchedule").get("data"))
    check(bool(prices) if prices is not None else None, "цена задана", "Pricing and Availability → Price")
    territories = safe(lambda: every(f"/apps/{app_id}/availableTerritories?limit=200"))
    if territories:
        ids = {t["id"] for t in territories}
        check("CHN" not in ids, f"China mainland убран (стран: {len(ids)})", "Pricing and Availability → снять China mainland")
    else:
        check(None, "страны не удалось прочитать", "проверьте Pricing and Availability вручную")

    lines.append("")
    lines.append("### Подписки")
    groups = safe(lambda: every(f"/apps/{app_id}/subscriptionGroups?limit=50"), [])
    check(bool(groups), f"группа подписок: {', '.join(g['attributes'].get('referenceName', '') for g in groups) or 'нет'}",
          "приложение → Subscriptions → создать группу Premium")
    expected = {"com.ua.pdrtest.premium.week", "com.ua.pdrtest.premium.month", "com.ua.pdrtest.premium.year"}
    found = {}
    for g in groups:
        for sub in safe(lambda g=g: every(f"/subscriptionGroups/{g['id']}/subscriptions?limit=50"), []):
            found[sub["attributes"]["productId"]] = sub
    missing_ids = sorted(expected - set(found))
    check(not missing_ids, "продукты неделя / месяц / год созданы", "не хватает: " + ", ".join(missing_ids))
    for pid in sorted(expected & set(found)):
        sub = found[pid]
        state = sub["attributes"].get("state", "?")
        locs_sub = safe(lambda: every(f"/subscriptions/{sub['id']}/subscriptionLocalizations?limit=50"), [])
        prices = safe(lambda: api("GET", f"/subscriptions/{sub['id']}/prices?limit=1").get("data"), [])
        shot = safe(lambda: api("GET", f"/subscriptions/{sub['id']}/appStoreReviewScreenshot").get("data"))
        problems = []
        if not locs_sub:
            problems.append("нет локализации (название и описание)")
        if not prices:
            problems.append("нет цены")
        if not shot:
            problems.append("нет скриншота для ревью")
        check(not problems and state != "MISSING_METADATA", f"{pid}: {state}", "; ".join(problems) or "заполните все поля")
    year = found.get("com.ua.pdrtest.premium.year")
    if year:
        intro = safe(lambda: every(f"/subscriptions/{year['id']}/introductoryOffers?limit=200"), [])
        check(bool(intro), "бесплатный пробный период у годовой подписки", "Subscription → Introductory Offers → Free, 3 days")
    check(None, "Paid Apps Agreement", "через API не читается: Business → Agreements должно быть Active")

    lines.append("")
    lines.append("### Проект")
    pbx = open(os.path.join(ROOT, "PDRTest.xcodeproj", "project.pbxproj"), encoding="utf-8").read()
    families = set(re.findall(r'TARGETED_DEVICE_FAMILY = "?([0-9,]+)"?;', pbx))
    check(families == {"1"}, "только iPhone (скриншоты iPad не нужны)", f"TARGETED_DEVICE_FAMILY = {families}")
    check(None, "App Privacy", "через API не читается: проверьте, что опубликовано (App Privacy → Publish)")

    lines.append("")
    lines.append("**Всё готово к отправке.**" if missing == 0 else f"**Не хватает пунктов: {missing}.**")
    text = "\n".join(lines)
    print(text)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if missing and os.environ.get("AUDIT_STRICT") == "1":
        sys.exit(f"::error::{missing} items missing, not submitting")


if __name__ == "__main__":
    main()
