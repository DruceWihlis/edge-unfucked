#!/bin/bash
# Build the throwaway course test app (android/coursetest). Tools and key as in build_apk.sh. Usage: tools/build_coursetest.sh [out.apk]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:-bin/CourseTest.apk}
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
mkdir -p "$W/classes" "$W/test" "$(dirname "$OUT")"
J="-nowarn -Xlint:-options -source 8 -target 8 -encoding UTF-8"
javac $J -bootclasspath "$SDK" -d "$W/classes" $(find android/coursetest/src -name '*.java')
javac $J -classpath "$W/classes" -d "$W/test" android/coursetest/test/*.java
java -cp "$W/classes:$W/test" io.github.drucewihlis.coursetest.DoorTest
java -cp "$W/classes:$W/test" io.github.drucewihlis.coursetest.FilesTest
if command -v d8 >/dev/null; then
  d8 --min-api 31 --lib "$SDK" --output "$W" $(find "$W/classes" -name '*.class')
else
  dalvik-exchange --dex --min-sdk-version=26 --output="$W/classes.dex" "$W/classes"
fi
aapt package -f -M android/coursetest/AndroidManifest.xml -I "$SDK" -F "$W/a.apk"
(cd "$W" && aapt add a.apk classes.dex >/dev/null)
zipalign -f 4 "$W/a.apk" "$W/b.apk"
if [ ! -f "$KEY" ]; then
  mkdir -p "$(dirname "$KEY")"
  keytool -genkeypair -keystore "$KEY" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 \
    -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi
apksigner sign --ks "$KEY" --ks-pass pass:android --min-sdk-version 31 --out "$OUT" "$W/b.apk"
apksigner verify --min-sdk-version 31 "$OUT"
ls -l "$OUT"
