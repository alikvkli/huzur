#!/usr/bin/env bash
# #27: bildirim planı testleri (simülatör). İzni UI testiyle verir, yalnızca NotificationDeviceFreeTests'i çalıştırır.
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE="${1:-iPhone 17 Pro}"
DEST="platform=iOS Simulator,name=$DEVICE"
xcodegen generate >/dev/null
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcodebuild build-for-testing -project Vakit.xcodeproj -scheme Vakit -destination "$DEST" CODE_SIGNING_ALLOWED=NO -quiet 2>&1 | tail -20
APP=$(find ~/Library/Developer/Xcode/DerivedData -path '*Build/Products/Debug-iphonesimulator/Vakit.app' -maxdepth 6 -print0 | xargs -0 ls -td | head -1)
xcrun simctl install "$DEVICE" "$APP"
# simctl privacy bildirimi desteklemez: izin UI testiyle bir kez onaylanır.
xcodebuild test-without-building -project Vakit.xcodeproj -scheme Vakit -destination "$DEST" \
  -only-testing:VakitUITests/NotificationPermissionGrantTests CODE_SIGNING_ALLOWED=NO 2>&1 | grep -E "Test Case|TEST|error:" | tail -5
xcodebuild test-without-building -project Vakit.xcodeproj -scheme Vakit -destination "$DEST" \
  -only-testing:VakitTests/NotificationDeviceFreeTests CODE_SIGNING_ALLOWED=NO 2>&1 | tail -40
