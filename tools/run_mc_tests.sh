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
  # wait until the simulator listens for monkeydo (TCP 1234) instead of a fixed sleep
  for _ in $(seq 1 60); do
    (exec 3<>/dev/tcp/127.0.0.1/1234) 2>/dev/null && break
    sleep 0.25
  done
fi
OUT=$("$SDK/bin/monkeydo" "$PRG" "$DEV" -t 2>&1)
echo "$OUT"
if echo "$OUT" | grep -q "FAILED\|ERROR\|Exception"; then exit 1; fi
echo "$OUT" | grep -q "PASSED" || exit 1
exit 0
