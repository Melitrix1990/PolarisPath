#!/bin/bash
# tools/release.sh VERSION: zips the addon and makes the GitHub release, with this version's part of CHANGELOG.md.
set -euo pipefail
cd "$(dirname "$0")/.."
zip -qr "PolarisPath-$1.zip" PolarisPath
awk -v v="## $1" '$0==v{on=1;next} /^## /{on=0} on' CHANGELOG.md > notes.md
[ "${DRY_RUN:-}" ] && exit 0
gh release create "v$1" "PolarisPath-$1.zip" --title "PolarisPath $1" --notes-file notes.md
