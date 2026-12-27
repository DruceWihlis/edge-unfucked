#!/bin/bash
# Every screen state (tools/screens.txt: name, field, demo scenario, optional GPX) shot in the simulator and put on five
# sheets. Usage: tools/screens.sh <out dir>, about 20 minutes. Single shots stay in tmp/screens/.
set -u
cd "$(dirname "$0")/.."
OUT=${1:?usage: tools/screens.sh <out dir>}
mkdir -p tmp/screens "$OUT"
failed=0
while read -r name app scen gpx; do
  if make demo-$app DEMO=$scen ${gpx:+GPX=$gpx} >tmp/screens/$name.log 2>&1 </dev/null \
     && bash tools/sim_shot.sh bin/EdgeUnfuckedDemo-${app^}.prg tmp/screens/$name.png 14 </dev/null >>tmp/screens/$name.log 2>&1; then
    echo "done $name"
  else
    echo "FAIL $name (tmp/screens/$name.log)"; failed=1
  fi
done < tools/screens.txt
python3 tools/screen_sheets.py tmp/screens "$OUT" || failed=1
exit $failed
