#!/bin/zsh
# Builds an unsigned DOOP.ipa for AltStore / SideStore and publishes it as a GitHub Release.
# The app and widget carry their entitlements in an ad-hoc signature, so AltStore/SideStore can
# re-sign them with the installer's own Apple ID and still grant Apple Health and the App Group.
#   scripts/release.sh            build only (build/DOOP-v<version>.ipa)
#   scripts/release.sh --publish  build, then create the GitHub Release and update altstore-source.json
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$(grep -m1 'MARKETING_VERSION' project.yml | sed -E 's/.*"([^"]+)".*/\1/')
OUT=build/release
IPA=build/DOOP-v$VERSION.ipa

xcodegen generate >/dev/null
xcodebuild -project DOOP.xcodeproj -scheme DOOP -configuration Release -destination generic/platform=iOS \
  -derivedDataPath $OUT CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO -quiet build

APP=$OUT/Build/Products/Release-iphoneos/DOOP.app
codesign -f -s - --entitlements Widget/DOOPWidget.entitlements "$APP/PlugIns/DOOPWidget.appex"
codesign -f -s - --entitlements App/DOOP.entitlements "$APP"

rm -rf build/Payload "$IPA" && mkdir -p build/Payload && cp -R "$APP" build/Payload/
(cd build && zip -qry "DOOP-v$VERSION.ipa" Payload) && rm -rf build/Payload
echo "Built $IPA ($(du -h "$IPA" | cut -f1))"

[[ "${1:-}" == "--publish" ]] || exit 0
SIZE=$(stat -f %z "$IPA")
python3 - "$VERSION" "$SIZE" <<'PY'
import json, sys, datetime
v, size = sys.argv[1], int(sys.argv[2])
p = "altstore-source.json"; src = json.load(open(p))
app = src["apps"][0]
entry = {"version": v, "date": datetime.date.today().isoformat(), "size": size,
         "downloadURL": f"https://github.com/deveshagarwal/doop/releases/download/v{v}/DOOP-v{v}.ipa",
         "minOSVersion": "26.0", "localizedDescription": f"DOOP {v}. See the release notes on GitHub."}
app["versions"] = [entry] + [x for x in app["versions"] if x["version"] != v]
json.dump(src, open(p, "w"), indent=2, ensure_ascii=False); open(p, "a").write("\n")
PY
gh release create "v$VERSION" "$IPA" --title "DOOP $VERSION" --notes-file - <<NOTES
Install with AltStore or SideStore: add this source, then tap DOOP.

    https://raw.githubusercontent.com/deveshagarwal/doop/main/altstore-source.json

Or download DOOP-v$VERSION.ipa below and open it in AltStore/SideStore. It signs with your own free Apple ID and renews every 7 days on its own. Requires iOS 26.
NOTES
git add altstore-source.json && git commit -qm "AltStore source: v$VERSION" && git push -q
