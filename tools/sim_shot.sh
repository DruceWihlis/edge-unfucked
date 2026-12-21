#!/bin/bash
# Screenshot a demo build in the Connect IQ simulator under Xvfb (own display). Stops only the processes it started.
# Usage: sim_shot.sh <prg> <out.png> [wait_seconds] [depth]
# The PNG is the 480x800 device screen cut out of the simulator window (shown 1:1 at CROP offset).
# -pixdepths 24 32 is needed: with the default Xvfb pixmap formats the simulator shows saturated colours as RGB stripes.
set -u
PRG=$1
OUT=$2
WAIT=${3:-20}
DEPTH=${4:-24}
SDK=${SDK_HOME:-$(cat "$HOME/.Garmin/ConnectIQ/current-sdk.cfg")}
HERE=$(cd "$(dirname "$0")" && pwd)
if pgrep -x simulator >/dev/null; then
  echo "A Connect IQ simulator is already running (not started by this script); close it first." >&2
  exit 1
fi
N=96
while [ -e "/tmp/.X$N-lock" ] || [ -e "/tmp/.X11-unix/X$N" ]; do N=$((N + 1)); done
D=:$N
export DISPLAY=$D
TMP=$(mktemp -d)
PIDS=()   # every process is started in its own session (setsid), so killing -PID stops it and its children only
cleanup() {
  for p in "${PIDS[@]:-}"; do
    if [ -n "$p" ]; then kill -- "-$p" 2>/dev/null; fi
  done
  rm -r "$TMP"
}
trap cleanup EXIT
setsid Xvfb $D -screen 0 1280x1024x$DEPTH ${XVFB_ARGS:--pixdepths 24 32} >/dev/null 2>&1 &
PIDS+=($!)
sleep 1
setsid "$SDK/bin/connectiq" >/dev/null 2>&1 &
PIDS+=($!)
sleep 6
setsid timeout $((WAIT + 20)) "$SDK/bin/monkeydo" "$PRG" edge1050 >"$TMP/md.log" 2>&1 &
PIDS+=($!)
sleep "$WAIT"
xwd -root -out "$TMP/s.xwd"
CROP=${CROP:-"137 34 480 800"}   # y 34: the first device row (35 lost row 0 and added a black row at the bottom)
python3 "$HERE/xwd2png.py" "$TMP/s.xwd" "$OUT" $CROP
