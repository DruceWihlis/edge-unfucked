#!/bin/bash
# Build and sign the Android companion app (android/) with the tools of the Ubuntu archive only, no Android Studio, no Gradle:
#   sudo apt install aapt apksigner zipalign dalvik-exchange android-sdk-platform-23 default-jdk-headless
# Usage: tools/build_apk.sh [out.apk]. Key: ~/.android/debug.keystore (made if missing). An APK signed with another key does not
# install over an older one: uninstall that first.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:-bin/EdgePhoneBattery.apk}
SDK=${ANDROID_JAR:-/usr/lib/android-sdk/platforms/android-23/android.jar}
KEY=${ANDROID_KEY:-$HOME/.android/debug.keystore}
W=$(mktemp -d)
trap 'rm -r "$W"' EXIT
mkdir -p "$W/stubs" "$W/classes" "$W/test" "$(dirname "$OUT")"
J="-nowarn -Xlint:-options -source 8 -target 8 -encoding UTF-8"
# stubs: the Android 8+ classes the app extends or calls, for the compiler only, never in the APK
javac $J -bootclasspath "$SDK" -d "$W/stubs" $(find android/stubs -name '*.java')
javac $J -bootclasspath "$SDK" -classpath "$W/stubs" -d "$W/classes" $(find android/src -name '*.java')
# the server is plain Java: test it right here
javac $J -classpath "$W/classes" -d "$W/test" android/test/BatteryServerTest.java
java -cp "$W/classes:$W/test" io.github.drucewihlis.edgephone.BatteryServerTest
dalvik-exchange --dex --min-sdk-version=26 --output="$W/classes.dex" "$W/classes"
aapt package -f -M android/AndroidManifest.xml -S android/res -I "$SDK" -F "$W/a.apk"
# android:maxRecents -> android:foregroundServiceType (see AndroidManifest.xml): swap the attribute id in the binary manifest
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
  mkdir -p "$(dirname "$KEY")"
  keytool -genkeypair -keystore "$KEY" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 \
    -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi
apksigner sign --ks "$KEY" --ks-pass pass:android --min-sdk-version 31 --out "$OUT" "$W/c.apk"
apksigner verify --min-sdk-version 31 "$OUT"
ls -l "$OUT"
