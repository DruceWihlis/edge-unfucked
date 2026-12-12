#!/bin/bash
# Run Connect IQ unit tests (monkeyc -t build) on the simulator. Starts Xvfb + the simulator if needed and stops
# only the processes it started. Usage: run_mc_tests.sh <test.prg> <device>
set -u
PRG=$1
DEV=$2
SDK=${SDK_HOME:-$(cat "$HOME/.Garmin/ConnectIQ/current-sdk.cfg")}
STARTED=()   # started in their own session (setsid): killing -PID stops each of them and its children, nothing else
cleanup() {
  for p in "${STARTED[@]:-}"; do
    if [ -n "$p" ]; then kill -- "-$p" 2>/dev/null; fi
  done
}
trap cleanup EXIT
if [ -z "${DISPLAY:-}" ]; then
  export DISPLAY=:97
  setsid Xvfb :97 -screen 0 1280x1024x24 >/dev/null 2>&1 &
  STARTED+=($!)
  sleep 1
fi
if ! pgrep -x simulator >/dev/null; then
  setsid "$SDK/bin/connectiq" >/dev/null 2>&1 &
  STARTED+=($!)
  sleep 6
fi
OUT=$("$SDK/bin/monkeydo" "$PRG" "$DEV" -t 2>&1)
echo "$OUT"
if echo "$OUT" | grep -q "FAILED\|ERROR\|Exception"; then exit 1; fi
echo "$OUT" | grep -q "PASSED" || exit 1
exit 0
