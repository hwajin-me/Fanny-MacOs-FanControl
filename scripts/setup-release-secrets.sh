#!/bin/bash
# Sets up signing and notarization for GitHub Actions in one go: exports the Developer ID
# certificate, checks the notary key with Apple, and stores both as repository secrets.
# Secret values are passed through standard input, never as arguments.
#   scripts/setup-release-secrets.sh [AuthKey_KEYID.p8]
set -euo pipefail
cd "$(dirname "$0")/.."

repository=hwajin-me/Fanny-MacOs-FanControl
key_page=https://appstoreconnect.apple.com/access/integrations/api

fail() { echo "Error: $*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }

umask 077
work="$(mktemp -d)"
check_keychain="$work/check.keychain-db"
cleanup() {
    security delete-keychain "$check_keychain" 2> /dev/null || true
    rm -rf "$work"
}
trap cleanup EXIT

step 'Checking GitHub access and the certificate'
gh secret list --repo "$repository" > /dev/null || fail 'Sign in first: gh auth login'
identity="$(security find-identity -v -p codesigning | grep '"Developer ID Application:' | head -1 || true)"
[[ -n $identity ]] || fail 'No Developer ID Application certificate in the keychain.'
fingerprint="$(awk '{ print $2 }' <<< "$identity")"
echo "Certificate: $(cut -d '"' -f 2 <<< "$identity")"

step 'Notary key'
find_key() { find "$HOME/Downloads" -maxdepth 1 -name 'AuthKey_*.p8' -print0 2> /dev/null | xargs -0 ls -t 2> /dev/null | head -1; }
key="${1:-$(find_key || true)}"
if [[ -z $key ]]; then
    echo 'Create a team key with the Developer role on the page that opens now, then download it.'
    open "$key_page"
    read -r -p 'Press Return when AuthKey_….p8 is in your Downloads folder. '
    key="$(find_key || true)"
fi
[[ -f $key ]] || fail 'No AuthKey_….p8 file found.'
echo "Key file: $key"
key_id="$(basename "$key" .p8)"
key_id="${key_id#AuthKey_}"
[[ $key_id =~ ^[A-Z0-9]{10}$ ]] || read -r -p 'Key ID (10 characters): ' key_id
echo "The issuer ID is shown above the list of team keys: $key_page"
read -r -p 'Issuer ID (UUID): ' issuer_id
[[ $issuer_id =~ ^[0-9a-fA-F-]{36}$ ]] || fail 'That is not a UUID.'

step 'Checking the key with Apple'
xcrun notarytool history --key "$key" --key-id "$key_id" --issuer "$issuer_id" > /dev/null \
    || fail 'Apple rejected the key. Check the issuer ID and that it is a team key.'
echo 'Accepted.'

step 'Exporting the certificate (macOS asks for your login password; choose Allow)'
password="$(openssl rand -hex 24)"
swift scripts/export-identity.swift "$fingerprint" "$work/certificate.p12" <<< "$password"
# The workflow has to be able to import the file, so try exactly that.
security create-keychain -p check "$check_keychain"
security import "$work/certificate.p12" -k "$check_keychain" -P "$password" -T /usr/bin/codesign > /dev/null
grep -q "$fingerprint" <<< "$(security find-identity -p codesigning "$check_keychain")" || fail 'The exported certificate is incomplete.'
echo 'Exported and checked.'

step 'Storing the GitHub secrets'
set_secret() { gh secret set "$1" --repo "$repository"; }
base64 -i "$work/certificate.p12" | set_secret DEVELOPER_ID_P12_BASE64
printf %s "$password" | set_secret DEVELOPER_ID_P12_PASSWORD
base64 -i "$key" | set_secret NOTARY_KEY_BASE64
printf %s "$key_id" | set_secret NOTARY_KEY_ID
printf %s "$issuer_id" | set_secret NOTARY_ISSUER_ID

step 'Done'
echo "Keep $key in a safe place; Apple does not let you download it again."
echo 'Start a release with: scripts/release.sh VERSION'
