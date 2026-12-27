#!/usr/bin/env bash
# RC-T41 / T-047: Session Replay (spec 018) dışında üçüncü parti SDK yok, modül sınırları, ağ kullanımı, Privacy Manifest tutarlılığı.
# Kullanım: scripts/check-dependencies.sh  (repo kökünden veya herhangi bir yerden)
set -u
cd "$(dirname "$0")/.."
fail=0
bad() { echo "HATA: $*"; fail=1; }

SRC="Packages/VakitKit/Sources App Widgets"
KIT=Packages/VakitKit/Sources/VakitKit

# 1. Paket yöneticisi bağımlılığı yok
for f in $(git ls-files | grep -E '(^|/)(Package\.resolved|Podfile(\.lock)?|Cartfile(\.resolved)?)$'); do bad "bağımlılık dosyası: $f"; done
for f in $(git ls-files | grep -E '(^|/)Package\.swift$'); do
  grep -nE '\.package\(' "$f" && bad "$f uzak/yerel paket bağımlılığı içeriyor"
done
# project.yml: yalnızca yerel VakitKit ve SessionReplay paketleri
pk=$(awk '/^packages:/{f=1;next} /^[a-zA-Z]/{f=0} f && /^  [A-Za-z0-9_-]+:/{print $1}' project.yml | tr -d ':' | sort -u | tr '\n' ' ')
[ "$pk" = "SessionReplay VakitKit " ] || bad "project.yml packages beklenen: 'SessionReplay VakitKit', bulunan: '$pk'"
grep -nE '^\s+url:|github\.com' project.yml && bad "project.yml uzak paket adresi içeriyor"

# 2. Yalnızca Apple çerçeveleri import edilir
allowed='Foundation|Darwin|SwiftUI|VakitKit|CoreLocation|CoreImage|WidgetKit|UIKit|os|Observation|CryptoKit|AlarmKit|UserNotifications|ActivityKit|Network|AppIntents|Combine|CoreMotion|CoreHaptics|AVFoundation|StoreKit|Testing|XCTest|BackgroundTasks|MapKit|Security|SwiftData|CoreGraphics|LocalAuthentication|AudioToolbox|SafariServices|WatchKit|Charts|MessageUI|ImageIO|Photos|PhotosUI|AVKit|UniformTypeIdentifiers'
unknown=$(grep -rhoE '^\s*(@[A-Za-z_]+ )?import +[A-Za-z0-9_]+' $SRC --include=*.swift | awk '{print $NF}' | sort -u | grep -vE "^($allowed)$")
# Spec 018 NFR-001: SessionReplay yalnızca tek dosyadan import edilir.
unknown=$(echo "$unknown" | grep -vx 'SessionReplay')
sr=$(grep -rlE '^\s*(@[A-Za-z_]+ )?import +SessionReplay' $SRC --include=*.swift | grep -vx 'App/Sources/Services/SessionRecording.swift')
[ -z "$sr" ] || bad "SessionReplay izin verilmeyen dosyada: $(echo $sr)"
# Spec 018 FR-005: kimlik üreten SDK çağrıları kullanılmaz.
grep -rnE 'SessionReplay\.(identify|value|variant)\(' $SRC --include=*.swift && bad "SessionReplay kimlik üreten çağrı"
[ -z "$unknown" ] || bad "izin listesinde olmayan import: $(echo $unknown)"
grep -rniE 'import +(firebase|sentry|crashlytics|amplitude|mixpanel|appsflyer|adjust|googlemobileads|facebook|segment|posthog|datadog|bugsnag)' $SRC --include=*.swift -l && bad "reklam/analitik SDK adı bulundu"

# 3. RC-AC-7: PrayerTimes ve Notifications, Remote'u import/kullanmaz
grep -rnE '\bRemote[A-Za-z]*\b|import .*Remote' "$KIT/PrayerTimes" "$KIT/Notifications" && bad "PrayerTimes/Notifications → Remote bağımlılığı"

# 4. RC-AC-13: URLSession yalnızca Remote/ altındaki istemcilerde
extra=$(grep -rl 'URLSession' $SRC --include=*.swift | grep -vE "^$KIT/Remote/(RemoteSync|RemoteConfigClient|HatimGroupClient|Metrics/MetricsClient)\.swift$")
[ -z "$extra" ] || bad "URLSession izin verilmeyen dosyada: $(echo $extra)"
grep -rnE 'WKWebView|SFSafariViewController|CFNetwork' $SRC --include=*.swift && bad "beklenmeyen ağ yüzeyi"
# Sözleşme §11.10: WebSocket yalnızca hatim grubu istemcisinde.
ws=$(grep -rlE 'webSocketTask|URLSessionWebSocket' $SRC --include=*.swift | grep -vx "$KIT/Remote/HatimGroupClient.swift")
[ -z "$ws" ] || bad "WebSocket izin verilmeyen dosyada: $(echo $ws)"

# 5. Privacy Manifest tutarlılığı (App: ProductInteraction, OtherUsageData, PerformanceData, geri bildirim için CustomerSupport, hatim grubu için OtherUserContent ve UserID; Widgets: toplama yok)
python3 -I - <<'PY' || fail=1
import plistlib, sys
ok = True
def load(p):
    with open(p, 'rb') as f: return plistlib.load(f)
for name, expect in (("App", ["NSPrivacyCollectedDataTypeProductInteraction", "NSPrivacyCollectedDataTypeOtherUsageData", "NSPrivacyCollectedDataTypePerformanceData", "NSPrivacyCollectedDataTypeCustomerSupport", "NSPrivacyCollectedDataTypeOtherUserContent", "NSPrivacyCollectedDataTypeUserID"]), ("Widgets", [])):
    d = load(f"{name}/Resources/PrivacyInfo.xcprivacy")
    if d.get("NSPrivacyTracking") is not False: print(f"HATA: {name} NSPrivacyTracking false değil"); ok = False
    if d.get("NSPrivacyTrackingDomains"): print(f"HATA: {name} izleme alan adı var"); ok = False
    got = [c["NSPrivacyCollectedDataType"] for c in d.get("NSPrivacyCollectedDataTypes", [])]
    if got != expect: print(f"HATA: {name} toplanan veri {got} != {expect}"); ok = False
    for c in d.get("NSPrivacyCollectedDataTypes", []):
        # Hatim grubu (spec 022) kullanıcıya bağlıdır ve yalnızca işlev içindir.
        group = c["NSPrivacyCollectedDataType"] in ("NSPrivacyCollectedDataTypeOtherUserContent", "NSPrivacyCollectedDataTypeUserID")
        purpose = "NSPrivacyCollectedDataTypePurposeAppFunctionality" if group else "NSPrivacyCollectedDataTypePurposeAnalytics"
        if c.get("NSPrivacyCollectedDataTypeLinked") is not group or c.get("NSPrivacyCollectedDataTypeTracking") is not False \
           or c.get("NSPrivacyCollectedDataTypePurposes") != [purpose]:
            print(f"HATA: {name} veri girdisi beklenen bağ, izleme ya da amaçta değil"); ok = False
sys.exit(0 if ok else 1)
PY
grep -rn 'NSUserTrackingUsageDescription\|ATTrackingManager' project.yml App Widgets && bad "ATT/izleme kalıntısı"

[ $fail -eq 0 ] && echo "Bağımlılık taraması: TEMİZ" || { echo "Bağımlılık taraması: BAŞARISIZ"; exit 1; }
