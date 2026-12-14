#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted ]] || exit 1
app="$RUNNER_TEMP/build/Build/Products/Debug-iphonesimulator/Giorno.app"
test -x "$app/Giorno"
test "$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")" = app.giorno.prototype
test "$(/usr/libexec/PlistBuddy -c "Print :DTPlatformName" "$app/Info.plist")" = iphonesimulator
if /usr/libexec/PlistBuddy -c "Print :NSHealthUpdateUsageDescription" "$app/Info.plist" >/dev/null 2>&1; then exit 1; fi
plutil -lint "$app/Info.plist" "$app/PrivacyInfo.xcprivacy" App/Giorno.entitlements
test "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.developer.healthkit' App/Giorno.entitlements)" = true
plutil -extract NSHealthShareUsageDescription raw "$app/Info.plist"
xcrun simctl list devices available -j > "$RUNNER_TEMP/phones.json"
device=$(python3 - "$RUNNER_TEMP/phones.json" <<'PY'
import json,sys
devices=json.load(open(sys.argv[1]))['devices']
print(max((tuple(map(int,k.split('iOS-')[1].split('-'))),d['name'],d['udid'])
          for k,v in devices.items() if 'iOS-' in k for d in v if d['name'].startswith('iPhone'))[2])
PY
)
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
for screen in Today History Editor; do
  xcrun simctl launch --terminate-running-process "$device" app.giorno.prototype -GiornoPreview "$screen"
  sleep 5
  xcrun simctl io "$device" screenshot "$RUNNER_TEMP/$screen.png"
  xcrun simctl terminate "$device" app.giorno.prototype
  # Keep synthetic captures in ordinary CI logs only. No billed artifact storage.
  sips -Z 1200 -s format jpeg -s formatOptions 85 "$RUNNER_TEMP/$screen.png" --out "$RUNNER_TEMP/$screen.jpg"
  python3 - "$RUNNER_TEMP/$screen.jpg" "$screen" <<'PY'
import base64,sys
s=base64.b64encode(open(sys.argv[1],'rb').read()).decode()
for n in range(0,len(s),960):
    print(f"GIORNO_{sys.argv[2]}_{n}={s[n:n+960]}")
PY
done
