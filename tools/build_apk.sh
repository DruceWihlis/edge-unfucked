#!/bin/bash
# Build and sign the Android companion app (android/), no Android Studio, no Gradle. Tools, whichever is there:
#   - an Android SDK in $ANDROID_HOME or ../../03_Tools/android-sdk (and the JDK in ../../03_Tools/jdk-17), or
#   - the Ubuntu archive: sudo apt install aapt apksigner zipalign dalvik-exchange android-sdk-platform-23 default-jdk-headless
# Usage: tools/build_apk.sh [out.apk]. Key: $ANDROID_KEY or ~/.android/debug.keystore (made if missing). An APK signed with another
# key does not install over an older one: uninstall that first.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:-bin/Unfucked.apk}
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
mkdir -p "$W/stubs" "$W/classes" "$W/test" "$W/gen" "$W/assets" "$(dirname "$OUT")"
J="-nowarn -Xlint:-options -source 8 -target 8 -encoding UTF-8"
# stubs: the Android 8+ classes the app extends or calls, for the compiler only, never in the APK
javac $J -bootclasspath "$SDK" -d "$W/stubs" $(find android/stubs -name '*.java')
aapt package -f -m -M android/AndroidManifest.xml -S android/res -I "$SDK" -J "$W/gen"     # R.java
javac $J -bootclasspath "$SDK" -classpath "$W/stubs" -d "$W/classes" $(find android/src "$W/gen" -name '*.java')
# everything without a screen is plain Java: test them right here
javac $J -classpath "$W/classes" -d "$W/test" android/test/*.java
for t in BatteryServerTest ScreensTest HeartRateTest MultiLinkTest; do java -cp "$W/classes:$W/test" io.github.drucewihlis.edgephone.$t; done
# the route maths must give the same strings as server/: the expected ones come from the Python code itself
python3 android/test/golden.py "$W/golden.json"
for t in ProfileTest SurfaceTest; do java -cp "$W/classes:$W/test" io.github.drucewihlis.edgephone.$t "$W/golden.json"; done
java -cp "$W/classes:$W/test" io.github.drucewihlis.edgephone.RouteStoreTest "$W"
java -cp "$W/classes:$W/test" io.github.drucewihlis.edgephone.WatchCoursesTest "$W"
[ -z "${KEEP_FIT:-}" ] || cp "$W/course.fit" "$KEEP_FIT"
if command -v d8 >/dev/null; then
  d8 --min-api 31 --lib "$SDK" --output "$W" $(find "$W/classes" -name '*.class')
else
  dalvik-exchange --dex --min-sdk-version=26 --output="$W/classes.dex" "$W/classes"
fi
# the fonts, with their licence (OFL)
cp app/fonts-src/BarlowCondensed-Bold.ttf app/fonts-src/Barlow-Bold.ttf app/fonts-src/OFL.txt "$W/assets/"
aapt package -f -M android/AndroidManifest.xml -S android/res -A "$W/assets" -I "$SDK" -F "$W/a.apk"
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
  echo "NOTE: no signing key at $KEY, making a new one: an installed app signed with another key must be uninstalled first"
  mkdir -p "$(dirname "$KEY")"
  keytool -genkeypair -keystore "$KEY" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 \
    -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi
apksigner sign --ks "$KEY" --ks-pass pass:android --min-sdk-version 31 --out "$OUT" "$W/c.apk"
apksigner verify --min-sdk-version 31 "$OUT"
ls -l "$OUT"
