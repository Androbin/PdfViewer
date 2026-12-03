#!/usr/bin/env bash
# Install the agent-test PdfViewer build on a plugged-in GrapheneOS device and
# capture exemplary screenshots for search / loading / continuous scroll.
set -euo pipefail

PKG="${PKG:-app.grapheneos.pdfviewer.agenttest}"
ACTIVITY="${ACTIVITY:-app.grapheneos.pdfviewer/.PdfViewer}"
APK="${APK:-/opt/cursor/artifacts/device-demo/PdfViewer-agenttest-debug.apk}"
OUT="${OUT:-/opt/cursor/artifacts/device-demo}"
ASSET_DIR="${ASSET_DIR:-app/src/androidTest/assets}"
DEVICE_PDF="/sdcard/Download/pdfviewer-agenttest-multipage.pdf"

mkdir -p "$OUT"

if ! command -v adb >/dev/null; then
  echo "adb not on PATH" >&2
  exit 1
fi

mapfile -t DEVICES < <(adb devices | awk 'NR>1 && $2=="device" {print $1}')
if ((${#DEVICES[@]} == 0)); then
  echo "No authorized adb device. Unlock the phone and allow USB debugging." >&2
  adb devices -l >&2
  exit 1
fi
SERIAL="${DEVICES[0]}"
echo "Using device $SERIAL"

if [[ ! -f "$APK" ]]; then
  echo "APK missing at $APK — building assembleDebug" >&2
  ./gradlew :app:assembleDebug
  APK="app/build/outputs/apk/debug/app-debug.apk"
fi

adb -s "$SERIAL" install -r -t "$APK"
adb -s "$SERIAL" push "$ASSET_DIR/test-multipage.pdf" "$DEVICE_PDF"

# Launch via VIEW intent so the multipage fixture opens immediately.
adb -s "$SERIAL" shell am force-stop "$PKG" || true
adb -s "$SERIAL" shell am start -a android.intent.action.VIEW \
  -d "file://$DEVICE_PDF" -t application/pdf -n "$ACTIVITY" || \
adb -s "$SERIAL" shell am start -a android.intent.action.VIEW \
  -d "content://com.android.externalstorage.documents/document/primary%3ADownload%2Fpdfviewer-agenttest-multipage.pdf" \
  -t application/pdf "$PKG"

sleep 3
adb -s "$SERIAL" exec-out screencap -p > "$OUT/01-document-open.png"

# Continuous scroll: toggle agenda/continuous if the overflow menu exposes it,
# then swipe the WebView and capture mid-scroll + settled pages.
adb -s "$SERIAL" shell input swipe 540 1600 540 400 400
sleep 1
adb -s "$SERIAL" exec-out screencap -p > "$OUT/02-continuous-scroll.png"

# Search: open find (Ctrl-F equivalent via overflow is device-specific); use
# the app bar search affordance when present, otherwise deep-link via UI dump.
UI_XML="$OUT/ui.xml"
adb -s "$SERIAL" shell uiautomator dump /sdcard/ui.xml >/dev/null
adb -s "$SERIAL" pull /sdcard/ui.xml "$UI_XML" >/dev/null
if grep -q 'Search\|Find\|search' "$UI_XML"; then
  # Tap the first node whose content-desc/text mentions Search/Find.
  COORDS=$(python3 - <<'PY' "$UI_XML"
import re, sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="[^"]*(?:Search|Find)[^"]*".*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"|content-desc="[^"]*(?:Search|Find)[^"]*".*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    g=[int(x) for x in m.groups() if x is not None]
    if len(g)==4:
        print((g[0]+g[2])//2, (g[1]+g[3])//2)
        break
PY
)
  if [[ -n "${COORDS:-}" ]]; then
    # shellcheck disable=SC2086
    adb -s "$SERIAL" shell input tap $COORDS
    sleep 1
    adb -s "$SERIAL" shell input text "page"
    sleep 2
    adb -s "$SERIAL" exec-out screencap -p > "$OUT/03-search-highlights.png"
  fi
fi

# Loading spinner: jump far ahead so a cold page paints with the overlay.
adb -s "$SERIAL" shell input keyevent 61 || true
sleep 1
adb -s "$SERIAL" exec-out screencap -p > "$OUT/04-after-navigation.png"

echo "Artifacts written under $OUT"
ls -la "$OUT"
