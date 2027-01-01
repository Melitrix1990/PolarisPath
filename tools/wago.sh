#!/bin/bash
# tools/wago.sh VERSION: uploads the zip that release.sh made to Wago Addons (docs.wago.io/upload-api).
# Needs WAGO_API_TOKEN and WAGO_PROJECT_ID.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -z "${WAGO_API_TOKEN:-}" ] || [ -z "${WAGO_PROJECT_ID:-}" ]; then
    echo "Wago isn't set up yet, so this version is only on GitHub."
    exit 0
fi
python3 - "$1" > metadata.json <<'PY'
import json, sys
print(json.dumps({'label': sys.argv[1], 'stability': 'stable', 'changelog': open('notes.md').read(),
                  'supported_forever_patches': ['1.60.1']}))
PY
[ "${DRY_RUN:-}" ] && exit 0
curl -sS --fail-with-body -X POST -H "Authorization: Bearer $WAGO_API_TOKEN" -H 'Accept: application/json' \
    -F 'metadata=<metadata.json' -F "file=@PolarisPath-$1.zip" \
    "https://addons.wago.io/api/projects/$WAGO_PROJECT_ID/version"
