#!/bin/bash
# Stores the credentials for signing and notarization as GitHub Actions secrets. Values
# are passed through standard input, so they do not appear in the process list.
#   scripts/setup-release-secrets.sh DeveloperID.p12 AuthKey_XXXXXXXXXX.p8
set -euo pipefail

repository=hwajin-me/Fanny-MacOs-FanControl
[[ $# -eq 2 && -f $1 && -f $2 ]] || { echo "Usage: $0 DeveloperID.p12 AuthKey_KEYID.p8" >&2; exit 2; }

read -r -s -p 'Password of the .p12 file: ' p12_password; echo
read -r -p 'Notary key ID (10 characters): ' key_id
read -r -p 'Notary issuer ID (UUID): ' issuer_id

# Find mistakes now instead of in the middle of a release.
xcrun notarytool history --key "$2" --key-id "$key_id" --issuer "$issuer_id" > /dev/null

set_secret() { gh secret set "$1" --repo "$repository"; }
base64 -i "$1" | set_secret DEVELOPER_ID_P12_BASE64
printf %s "$p12_password" | set_secret DEVELOPER_ID_P12_PASSWORD
base64 -i "$2" | set_secret NOTARY_KEY_BASE64
printf %s "$key_id" | set_secret NOTARY_KEY_ID
printf %s "$issuer_id" | set_secret NOTARY_ISSUER_ID
echo 'Done. Start a release with scripts/release.sh VERSION.'
