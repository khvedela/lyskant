#!/bin/zsh
# Wraps dist/Lyskant.app in dist/Lyskant.dmg: open it, drag Lyskant onto Applications.
set -euo pipefail
cd "${0:A:h}/.."

STAGE=$(mktemp -d)
cp -R dist/Lyskant.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f dist/Lyskant.dmg
hdiutil create -quiet -volname "Lyskant" -srcfolder "$STAGE" -fs HFS+ -format ULFO -ov dist/Lyskant.dmg
rm -rf "$STAGE"
echo "Built dist/Lyskant.dmg ($(du -h dist/Lyskant.dmg | cut -f1))"
