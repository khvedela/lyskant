#!/bin/zsh
# Signs dist/Lyskant.app with a Developer ID, notarizes it with Apple and re-zips it.
# Runs in CI when the signing secrets exist (see .github/workflows/release.yml).
set -euo pipefail
cd "${0:A:h}/.."

KEYCHAIN=build.keychain
security create-keychain -p ci "$KEYCHAIN"
security default-keychain -s "$KEYCHAIN"
security unlock-keychain -p ci "$KEYCHAIN"
echo "$CERT_P12" | base64 --decode > cert.p12
security import cert.p12 -k "$KEYCHAIN" -P "$CERT_PASSWORD" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k ci "$KEYCHAIN"
rm cert.p12

codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" dist/lyskant
codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" dist/Lyskant.app

echo "$NOTARY_KEY" > notary.p8
rm -f dist/Lyskant.zip
ditto -c -k --keepParent dist/Lyskant.app dist/Lyskant.zip
xcrun notarytool submit dist/Lyskant.zip --key notary.p8 --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER" --wait
rm notary.p8
xcrun stapler staple dist/Lyskant.app
rm dist/Lyskant.zip
ditto -c -k --keepParent dist/Lyskant.app dist/Lyskant.zip
