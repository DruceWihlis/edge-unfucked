#!/usr/bin/env python3
"""The three screens of the Android app in the field guide (docs/images/phone-app.png), drawn with headless Chrome from the
strings of android/.../Screens.java and invented routes (real ones would give a rider's roads away).
Run from the repo root: python3 docs/mockups/0.9.0/phone_app.py"""
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
FONT = ROOT / "app/fonts-src/BarlowCondensed-Bold.ttf"
FONT2 = ROOT / "app/fonts-src/Barlow-Bold.ttf"
OUT = ROOT / "docs/images/phone-app.png"
ORANGE, INK, GREEN, YELLOW = "#ff8f1f", "#07090c", "#22e06a", "#ffdd00"

CSS = f"""
@font-face{{font-family:BC;src:url(file://{FONT})}} @font-face{{font-family:B;src:url(file://{FONT2})}}
*{{box-sizing:border-box;margin:0}} body{{background:#000;color:#fff;font-family:B}} .row{{display:flex}}
.ph{{width:300px;height:640px;position:relative;overflow:hidden}} .ph+.ph{{border-left:2px solid #333}}
.in{{position:absolute;left:24px;right:24px}} .sub{{font-size:17px;color:#9a9a9a;line-height:1.4}}
.btn{{background:{ORANGE};color:{INK};font-size:21px;height:60px;border-radius:14px;display:flex;align-items:center;justify-content:center}}
.name{{font-size:20px;margin:8px 24px 0}} .num{{font-size:14px;color:#9a9a9a;margin:2px 24px 0}}
.state{{font-size:14px;margin:6px 24px 0;display:flex;align-items:center;gap:8px}}
.dot{{width:9px;height:9px;border-radius:50%;background:{GREEN};display:inline-block}}
svg{{display:block}}
"""


def plain(title, line, button, size):
    return (f'<div class="ph"><div class="in" style="top:120px"><div style="font:{size}px/1.02 BC">{title}</div>'
            f'<div class="sub" style="margin-top:18px">{line}</div></div><div class="in btn" style="bottom:36px">{button}</div></div>')


def route(name, numbers, heights):
    pts = " ".join(f"{i * 300 / (len(heights) - 1):.0f},{70 - h}" for i, h in enumerate(heights))
    return (f'<div style="margin-top:22px"><svg width="300" height="70"><polygon points="0,70 {pts} 300,70" fill="{GREEN}"/></svg>'
            f'<div class="name">{name}</div><div class="num">{numbers}</div>'
            f'<div class="state"><span class="dot"></span>On your Unf*cked screen</div></div>')


def routes():
    return ('<div class="ph"><div style="display:flex;align-items:center;gap:10px;margin:22px 24px 0;font-size:14px;color:#9a9a9a">'
            '<span class="dot"></span>Edge 1050 is connected</div>'
            + route("Sunday hills", "47.0 km&nbsp;&nbsp;&nbsp;900 m up&nbsp;&nbsp;&nbsp;10 climbs", [8, 10, 30, 22, 26, 62, 50, 18, 34, 20])
            + route("Coast and back", "70.1 km&nbsp;&nbsp;&nbsp;420 m up&nbsp;&nbsp;&nbsp;2 climbs", [6, 12, 9, 28, 14, 10, 30, 12, 8, 7])
            + '<div class="in btn" style="bottom:36px">Add GPX</div></div>')


body = ('<div class="row">' + plain("Unf*cked", "Routes and phone battery, on your Edge.", "Connect Edge", 60) + routes()
        + plain("Android may stop me mid ride.", "", "Let me run", 35) + "</div>")
(ROOT / "tmp").mkdir(exist_ok=True)
with tempfile.NamedTemporaryFile("w", suffix=".html", dir=ROOT / "tmp", delete=False) as f:
    f.write(f"<!doctype html><meta charset=utf-8><style>{CSS}</style>{body}")
try:
    subprocess.run(["google-chrome", "--headless=new", "--allow-file-access-from-files", "--hide-scrollbars", "--virtual-time-budget=2000",
                    "--window-size=900,640", f"--screenshot={OUT}", f"file://{f.name}"], check=True, capture_output=True, timeout=50)
finally:
    Path(f.name).unlink()
