#!/usr/bin/env python3
"""Uploads appstore/locales.json to App Store Connect.

For each language it saves, on the version being prepared (1.0 until it is
released): Description, Keywords, Promotional Text, Support URL and Marketing
URL. On App Information it saves Name, Subtitle and Privacy Policy URL.
A language that is missing is added; one that exists is updated. With
PRUNE=1 the languages that are not in locales.json are deleted from the
version and from App Information (never the app's primary language).
Screenshots are not touched.

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (secrets), BUNDLE_ID,
ONLY (optional: comma-separated codes or language names),
SKIP_APP_INFO=1 to leave Name and Subtitle as they are,
PRUNE=1 to delete the languages that are not in locales.json.
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com/v1"
# Version states in which Apple still lets the texts be edited.
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED",
            "INVALID_BINARY", "WAITING_FOR_REVIEW"}
LIVE_INFO = {"READY_FOR_DISTRIBUTION", "READY_FOR_SALE", "ACCEPTED", "REPLACED_WITH_NEW_INFO"}

_token = {"value": "", "until": 0}


def auth():
    # A token lives 20 minutes at most; make a fresh one every 10.
    now = int(time.time())
    if now >= _token["until"]:
        _token["value"] = jwt.encode(
            {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
            os.environ["ASC_KEY_P8"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})
        _token["until"] = now + 600
    return _token["value"]


def api(method, path, body=None):
    url = path if path.startswith("https://") else API + path
    req = urllib.request.Request(url, method=method, data=None if body is None else json.dumps(body).encode(),
                                 headers={"Authorization": "Bearer " + auth(), "Content-Type": "application/json"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                raw = r.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace")
            if e.code in (429, 500, 502, 503) and attempt < 3:
                time.sleep(5 * (attempt + 1))
                continue
            try:
                text = "; ".join(f"{x.get('title')}: {x.get('detail')}" for x in json.loads(text)["errors"])
            except (ValueError, KeyError):
                pass
            raise RuntimeError(f"HTTP {e.code} {text}") from None


def every(path):
    out = []
    while path:
        page = api("GET", path)
        out += page.get("data", [])
        path = page.get("links", {}).get("next")
    return out


def save(kind, parent, codes, existing, attrs):
    """Updates the localization if one of the codes exists, otherwise adds it.
    Some languages are known to Apple under more than one code (ar-SA / ar),
    so each code is tried in turn."""
    for code in codes:
        if code in existing:
            api("PATCH", f"/{kind}/{existing[code]}", {"data": {"type": kind, "id": existing[code], "attributes": attrs}})
            return "updated"
    error = None
    for code in codes:
        try:
            made = api("POST", f"/{kind}", {"data": {"type": kind, "attributes": {**attrs, "locale": code},
                                                     "relationships": parent}})
            existing[code] = made["data"]["id"]
            return "added"
        except RuntimeError as e:
            error = e
    raise error


def project_version(root):
    """MARKETING_VERSION of the app in the Xcode project, e.g. 1.0.1."""
    pbx = open(os.path.join(root, "PDRTest.xcodeproj", "project.pbxproj"), encoding="utf-8").read()
    found = re.findall(r"MARKETING_VERSION = ([0-9.]+);", pbx)
    return found[0] if found else None


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    cfg = json.load(open(os.path.join(root, "appstore", "locales.json"), encoding="utf-8"))
    only = {x.strip().lower() for x in os.environ.get("ONLY", "").split(",") if x.strip()}
    chosen = [l for l in cfg["locales"]
              if not only or l["language"].lower() in only or only & {c.lower() for c in l["codes"]}]
    if not chosen:
        sys.exit("::error::No language matches ONLY=" + os.environ.get("ONLY", ""))

    bundle = os.environ["BUNDLE_ID"]
    apps = api("GET", f"/apps?filter[bundleId]={bundle}")["data"]
    if not apps:
        sys.exit(f"::error::No app with bundle ID {bundle} in App Store Connect")
    app = apps[0]["id"]

    versions = every(f"/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=20")
    version = next((v for v in versions if v["attributes"]["appStoreState"] in EDITABLE), None)
    wanted_version = project_version(root)
    if not version and wanted_version and wanted_version not in {v["attributes"]["versionString"] for v in versions}:
        # The previous version is live: open the next one, numbered as in the project.
        version = api("POST", "/appStoreVersions", {"data": {"type": "appStoreVersions",
            "attributes": {"platform": "IOS", "versionString": wanted_version, "releaseType": "MANUAL"},
            "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]
        print(f"Created version {wanted_version} in App Store Connect")
    if not version:
        sys.exit("::error::No version that can be edited. Raise MARKETING_VERSION in the project, then run again.")
    first = len(versions) <= 1 and version["attributes"]["versionString"] == (versions[0]["attributes"]["versionString"] if versions else None)
    print(f"Version {version['attributes']['versionString']} ({version['attributes']['appStoreState']})")
    have = {l["attributes"]["locale"]: l["id"] for l in
            every(f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations?limit=200")}
    ver_parent = {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}}}

    results, problems = {}, []
    if os.environ.get("PRUNE") == "1":
        wanted = {c for l in cfg["locales"] for c in l["codes"]}
        primary = apps[0]["attributes"].get("primaryLocale")
        for code, lid in list(have.items()):
            if code in wanted or code == primary:
                continue
            try:
                api("DELETE", f"/appStoreVersionLocalizations/{lid}")
                del have[code]
                print(f"- {code}: removed from the version")
            except RuntimeError as e:
                problems.append(f"{code} remove: {e}")
        infos = every(f"/apps/{app}/appInfos")
        info = next((i for i in infos if i["attributes"].get("appStoreState", i["attributes"].get("state")) not in LIVE_INFO), infos[0])
        for l in every(f"/appInfos/{info['id']}/appInfoLocalizations?limit=200"):
            code = l["attributes"]["locale"]
            if code in wanted or code == primary:
                continue
            try:
                api("DELETE", f"/appInfoLocalizations/{l['id']}")
                print(f"- {code}: removed from App Information")
            except RuntimeError as e:
                problems.append(f"{code} remove from App Information: {e}")
    for loc in chosen:
        code = loc["codes"][0]
        try:
            results[code] = ["texts " + save("appStoreVersionLocalizations", ver_parent, loc["codes"], have, {
                "description": loc["description"], "keywords": loc["keywords"],
                "promotionalText": loc["promotionalText"],
                "supportUrl": cfg["supportUrl"], "marketingUrl": cfg["marketingUrl"],
                # "What's New" is refused on an app's first version.
                **({"whatsNew": loc["whatsNew"]} if loc.get("whatsNew") and not first else {})})]
        except RuntimeError as e:
            problems.append(f"{code} texts: {e}")

    if os.environ.get("SKIP_APP_INFO") != "1":
        # Apple adds an App Information language when a version language is
        # added, so this list is read only after the step above.
        infos = every(f"/apps/{app}/appInfos")
        info = next((i for i in infos if i["attributes"].get("appStoreState", i["attributes"].get("state")) not in LIVE_INFO), infos[0])
        info_have = {l["attributes"]["locale"]: l["id"] for l in
                     every(f"/appInfos/{info['id']}/appInfoLocalizations?limit=200")}
        info_parent = {"appInfo": {"data": {"type": "appInfos", "id": info["id"]}}}
        for loc in chosen:
            code = loc["codes"][0]
            if code not in results:
                continue
            try:
                results[code].append("name/subtitle " + save("appInfoLocalizations", info_parent, loc["codes"], info_have, {
                    "name": loc.get("name", cfg["name"]), "subtitle": loc["subtitle"], "privacyPolicyUrl": cfg["privacyPolicyUrl"]}))
            except RuntimeError as e:
                problems.append(f"{code} name/subtitle: {e}")

    lines = [f"## Тексты App Store: сохранено {len(results)} из {len(chosen)}", ""]
    lines += [f"- ✓ {c}: {', '.join(r)}" for c, r in results.items()]
    if problems:
        lines += ["", "### Не сохранилось"] + [f"- ✗ {p}" for p in problems]
    print("\n".join(lines))
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    for p in problems:
        print("::warning::" + p)
    if not results:
        sys.exit(1)


if __name__ == "__main__":
    main()
