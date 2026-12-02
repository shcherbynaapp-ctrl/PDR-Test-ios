#!/usr/bin/env bash
# Pushes a folder of preview images as the only commit of the screenshots-preview branch.
set -euo pipefail
cd "$1"
git init -q -b screenshots-preview
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add -A
git commit -q -m "Screenshot previews (run $GITHUB_RUN_NUMBER)"
git push -f -q "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" screenshots-preview
