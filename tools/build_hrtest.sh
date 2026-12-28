#!/bin/bash
# Build the throwaway heart rate test app (android/hrtest). Tools and key as in build_apk.sh. Usage: tools/build_hrtest.sh [out.apk]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:-bin/HRtest.apk}
SDK=/usr/lib/android-sdk/platforms/android-23/android.jar
HOME_SDK=${ANDROID_HOME:-$PWD/../../03_Tools/android-sdk}
if [ -d "$HOME_SDK/build-tools" ]; then
  PATH="$(ls -d "$HOME_SDK"/build-tools/* | sort -V | tail -1):$PATH"
  SDK=$(ls "$HOME_SDK"/platforms/*/android.jar | sort -V | tail -1)
  if [ -x "$PWD/../../03_Tools/jdk-17/bin/javac" ]; then PATH="$(cd ../../03_Tools/jdk-17/bin && pwd):$PATH"; fi
fi
SDK=${ANDROID_JAR:-$SDK}
KEY=${ANDROID_KEY:-$HOME/.android/debug.keystore}
W=$(mktemp -d)
trap 'rm -r "$W"' EXIT
mkdir -p "$W/classes" "$(dirname "$OUT")"
A=android/src/io/github/drucewihlis/edgephone
javac -nowarn -Xlint:-options -source 8 -target 8 -encoding UTF-8 -bootclasspath "$SDK" -d "$W/classes" \
  $A/HeartStrap.java $A/HeartRate.java $A/WatchHeart.java $A/MultiLink.java $A/Api.java $A/Store.java $(find android/hrtest/src -name '*.java')
if command -v d8 >/dev/null; then
  d8 --min-api 31 --lib "$SDK" --output "$W" $(find "$W/classes" -name '*.class')
else
  dalvik-exchange --dex --min-sdk-version=26 --output="$W/classes.dex" "$W/classes"
fi
aapt package -f -M android/hrtest/AndroidManifest.xml -I "$SDK" -F "$W/a.apk"
# android:maxRecents -> android:foregroundServiceType, see build_apk.sh
(cd "$W" && python3 -I - a.apk <<'PY'
import struct, sys, zipfile
OLD, NEW = 0x01010446, 0x01010599   # both sort after android:exported, so the attributes stay in order
src = zipfile.ZipFile(sys.argv[1])
with zipfile.ZipFile("b.apk", "w", zipfile.ZIP_DEFLATED) as out:
    for i in src.infolist():
        data = src.read(i)
        if i.filename == "AndroidManifest.xml":
            assert data.count(struct.pack("<I", OLD)) == 1, "attribute not found"
            data = data.replace(struct.pack("<I", OLD), struct.pack("<I", NEW))
        out.writestr(i.filename, data, zipfile.ZIP_STORED if i.filename == "resources.arsc" else zipfile.ZIP_DEFLATED)
    out.write("classes.dex")
PY
)
zipalign -f 4 "$W/b.apk" "$W/c.apk"
if [ ! -f "$KEY" ]; then
  echo "NOTE: no signing key at $KEY, making a new one: an installed app signed with another key must be uninstalled first"
  mkdir -p "$(dirname "$KEY")"
  keytool -genkeypair -keystore "$KEY" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 \
    -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi
apksigner sign --ks "$KEY" --ks-pass pass:android --min-sdk-version 31 --out "$OUT" "$W/c.apk"
apksigner verify --min-sdk-version 31 "$OUT"
ls -l "$OUT"
