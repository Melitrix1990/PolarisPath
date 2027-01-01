#!/bin/bash
# tools/package.sh VERSION: zips the addon, and puts this version's part of CHANGELOG.md in notes.md.
set -euo pipefail
cd "$(dirname "$0")/.."
zip -qr "PolarisPath-$1.zip" PolarisPath
awk -v v="## $1" '$0==v{on=1;next} /^## /{on=0} on' CHANGELOG.md > notes.md
