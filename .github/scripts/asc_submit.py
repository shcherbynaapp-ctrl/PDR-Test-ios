#!/usr/bin/env python3
"""Attaches the newest processed build to the version being prepared and,
with SUBMIT=1, sends that version for App Review.

- The build must be for the version's number (e.g. 1.0.1) and processed
  (state VALID). The newest such build is taken; tester builds can't be told
  apart here, so run TestFlight without tester_premium before this.
- Submitting creates (or reuses) a review submission with the version and
  marks it submitted. Subscriptions are not added: after the first release
  they are reviewed on their own when changed.

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUNDLE_ID, SUBMIT (1 to send).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_store_texts import EDITABLE, api, every


def main():
    bundle = os.environ["BUNDLE_ID"]
    app_id = api("GET", f"/apps?filter[bundleId]={bundle}")["data"][0]["id"]
    version = next((v for v in every(f"/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=20")
                    if v["attributes"]["appStoreState"] in EDITABLE), None)
    if not version:
        sys.exit("::error::No version being prepared (run App Store texts first)")
    number = version["attributes"]["versionString"]
    print(f"Version {number} ({version['attributes']['appStoreState']})")

    builds = api("GET", f"/builds?filter[app]={app_id}&filter[preReleaseVersion.version]={number}"
                        f"&filter[processingState]=VALID&sort=-uploadedDate&limit=1")["data"]
    if not builds:
        sys.exit(f"::error::No processed build for {number} yet. Wait for the e-mail from Apple and run again.")
    build = builds[0]
    if build["attributes"].get("usesNonExemptEncryption") is None:
        api("PATCH", f"/builds/{build['id']}", {"data": {"type": "builds", "id": build["id"],
                                                         "attributes": {"usesNonExemptEncryption": False}}})
    api("PATCH", f"/appStoreVersions/{version['id']}/relationships/build",
        {"data": {"type": "builds", "id": build["id"]}})
    print(f"Build {build['attributes']['version']} attached to {number}")

    if os.environ.get("SUBMIT") != "1":
        print("Not submitted (submit is off).")
        return
    subs = every(f"/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW&limit=20")
    sub = subs[0] if subs else api("POST", "/reviewSubmissions", {"data": {"type": "reviewSubmissions",
        "attributes": {"platform": "IOS"},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
    items = every(f"/reviewSubmissions/{sub['id']}/items?limit=50")
    if not any((i.get("relationships", {}).get("appStoreVersion", {}).get("data") or {}).get("id") == version["id"]
               for i in items):
        api("POST", "/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                              "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}}}}})
    api("PATCH", f"/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions", "id": sub["id"],
                                                             "attributes": {"submitted": True}}})
    print(f"Version {number} with build {build['attributes']['version']} sent to App Review.")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(f"## Отправлено на ревью: {number} (сборка {build['attributes']['version']})\n")


if __name__ == "__main__":
    main()
