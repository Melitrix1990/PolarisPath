#!/bin/bash
# tools/wago.sh VERSION: uploads the zip that package.sh made to Wago Addons (docs.wago.io/upload-api).
# Needs WAGO_API_TOKEN, an API key from addons.wago.io kept as a secret of this repository.
set -euo pipefail
cd "$(dirname "$0")/.."
PROJECT=RNLx2pNo
STABILITY=beta # "stable" once it has been played with
if [ -z "${WAGO_API_TOKEN:-}" ]; then
    echo "There's no WAGO_API_TOKEN yet, so this version isn't on Wago."
    exit 1
fi
python3 - "$1" "$STABILITY" > metadata.json <<'PY'
import json, sys
print(json.dumps({'label': sys.argv[1], 'stability': sys.argv[2], 'changelog': open('notes.md').read(),
                  'supported_forever_patches': ['1.60.1']}))
PY
[ "${DRY_RUN:-}" ] && exit 0
curl -sS --fail-with-body -X POST -H "Authorization: Bearer $WAGO_API_TOKEN" -H 'Accept: application/json' \
    -F 'metadata=<metadata.json' -F "file=@PolarisPath-$1.zip" \
    "https://addons.wago.io/api/projects/$PROJECT/version"
