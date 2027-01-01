#!/usr/bin/env python3
"""Mockups: the heart rate screens, laid out like the device pages. Writes img/heart.png (headless Chrome).
Run from the repo root: python3 docs/mockups/0.10.0/heart.py"""
import subprocess
import tempfile
from pathlib import Path
from devices import CSS, OUT

EXTRA = """
.t{font-size:38px;margin:14px 0 4px} .line2{font-size:17px;margin-top:4px} .what{font-size:17px;color:#9a9a9a;margin-top:18px}
.head{font-size:19px;margin:30px 0 4px} .st{font-size:19px;border-bottom:1px solid #2a2c31;padding:14px 0;display:flex;gap:14px}
.st i{font-style:normal;color:#ff8f1f;width:14px} .chain{display:flex;align-items:center;gap:6px;margin-top:20px;color:#9a9a9a} .chain span{flex:1;text-align:center;background:#1b1d22;border:1.5px solid #1b1d22;border-radius:14px;padding:8px 0;color:#fff;font-size:18px} .chain small{display:block;font-size:14px;color:#9a9a9a} .chain .me{border-color:#ff8f1f} .chain .me small{color:#ff8f1f}
.btn.off{background:#1b1d22;color:#fff}
"""


def screen(state, cls, body, button, cap, off=False):
    return (f'<div><div class="ph"><div class="p"><div class="back">‹ Watch</div><div class="t">Heart rate</div>'
            f'<div class="line2 {cls}">● {state}</div><div class="chain"><span>Watch<small>no app</small></span>→<span class="me">Phone<small>Unf*cked</small></span>→<span>Edge<small>no app</small></span></div><div class="what">Your ride records it.</div>{body}</div>'
            f'<div class="btn{" off" if off else ""}">{button}</div></div><div class="cap">{cap}</div></div>')


steps = '<div class="head">Once, on your Edge</div>' + "".join(
    f'<div class="st"><i>{i}</i>{t}</div>' for i, t in enumerate(("Menu › Sensors", "Add Sensor › Heart Rate", "Pick Pixel 9 Pro XL"), 1))
screens = [
    screen("Off", "g", "", "Turn on", "Before: what it does, one button"),
    screen("No watch", "wait", '<div class="head">Pair your watch in Garmin Connect first.</div>', "Open Garmin Connect", "No watch paired"),
    screen("Waiting for Edge", "wait", steps, "Turn off", "On, the Edge has not found the phone yet", True),
    screen("Waiting for watch", "wait", "", "Turn off", "The Edge listens, no number from the watch", True),
    screen("72 bpm", "ok", '<div class="head">Nothing else to do. Next time it starts by itself.</div>', "Turn off", "Working", True),
]
with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False) as f:
    f.write(f'<!doctype html><meta charset=utf-8><style>{CSS}{EXTRA}</style><h1>Heart rate to Edge</h1><div class="row">{"".join(screens)}</div>')
subprocess.run(["google-chrome", "--headless", "--disable-gpu", "--hide-scrollbars", "--window-size=1520,1600",
                f"--screenshot={OUT}/heart.png", f"file://{f.name}"], check=True, capture_output=True)
Path(f.name).unlink()
