#!/bin/bash
# 새로 설치한 상태에서 앱을 켜 ATT(추적 허용) 팝업이 뜨는지 시뮬레이터 화면을 녹화한다.
# 사용: scripts/att_recording.sh <derivedDataPath>   (screenshots.py 가 부팅해 둔 시뮬레이터를 쓴다)
set -u
BUNDLE=com.slotdefense.game
OUT=build/att
mkdir -p "$OUT"
APP=$(ls -d "$1"/Build/Products/Debug-iphonesimulator/*.app | head -1)
UDID=$(xcrun simctl list devices booted -j | python3 -c "import json,sys;d=json.load(sys.stdin)['devices'];print([x['udid'] for v in d.values() for x in v][0])")
echo "시뮬레이터 $UDID"
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null
xcrun simctl uninstall "$UDID" "$BUNDLE"
xcrun simctl install "$UDID" "$APP"
xcrun simctl privacy "$UDID" reset all "$BUNDLE" 2>/dev/null
xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/att_fresh_install.mp4" &
REC=$!
sleep 2
xcrun simctl launch "$UDID" "$BUNDLE" -AppleLanguages "(ko)" -AppleLocale ko_KR
for t in 3 6 10; do
  sleep 3
  xcrun simctl io "$UDID" screenshot "$OUT/att_${t}s.png"
done
sleep 2
kill -INT $REC
wait $REC
ls -la "$OUT"
