#!/usr/bin/env python3
"""Mockups: the phone app with more than one device (Edge, watch). Three ways to show the devices, the same screens for each.
Writes img/devices-A.png, -B.png, -C.png (headless Chrome). Run from the repo root: python3 docs/mockups/0.10.0/devices.py"""
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent / "img"
CSS = f"""
@font-face{{font-family:B;src:url(file://{ROOT}/app/fonts-src/Barlow-Bold.ttf)}}
*{{box-sizing:border-box;margin:0}} body{{background:#3a3c42;color:#fff;font-family:B;padding:30px;width:1460px}}
h1{{font-size:28px;margin-bottom:22px}} .row{{display:flex;flex-wrap:wrap;gap:26px 40px}}
.cap{{font-size:17px;color:#cfd1d6;margin-top:10px;width:320px}}
.ph{{width:320px;height:660px;background:#000;border-radius:30px;border:3px solid #777;overflow:hidden;position:relative;padding-top:26px}}
.p{{padding:0 18px}} .g{{color:#9a9a9a}} .ok{{color:#28d17c}} .wait{{color:#ffb020}} .red{{color:#ff453a}}
.tiles{{display:flex;gap:10px;padding:0 14px}} .tile{{flex:1;background:#1b1d22;border-radius:14px;padding:12px 12px;position:relative}}
.tile b{{display:block;font-size:20px}} .tile span{{font-size:15px}} .chev{{position:absolute;right:12px;top:50%;margin-top:-16px;font-size:24px;color:#9a9a9a}}
.line{{display:flex;justify-content:space-between;align-items:center;border-bottom:1px solid #2a2c31;padding:13px 18px;font-size:19px}}
.line span{{font-size:16px}}
.pill{{margin:0 14px;background:#1b1d22;border-radius:22px;height:44px;display:flex;align-items:center;justify-content:center;gap:10px;font-size:18px}}
.prof{{height:64px;background:#22e06a;margin-top:18px;clip-path:polygon(0 85%,18% 78%,34% 60%,46% 55%,55% 5%,63% 40%,74% 62%,100% 80%,100% 100%,0 100%)}}
.name{{font-size:23px;margin-top:8px}} .num{{font-size:16px;color:#9a9a9a}}
.chips{{display:flex;gap:8px;margin-top:8px}} .chip{{border:1.5px solid #3a3d44;border-radius:8px;padding:3px 9px;font-size:15px}}
.btn{{position:absolute;left:18px;right:18px;bottom:24px;height:58px;border-radius:14px;background:#ff8f1f;color:#07090c;font-size:21px;display:flex;align-items:center;justify-content:center}}
.undo{{position:absolute;left:14px;right:14px;bottom:94px;background:#26282e;border-radius:12px;padding:14px 16px;display:flex;justify-content:space-between;font-size:17px}}
.back{{font-size:18px;color:#9a9a9a}} .title{{font-size:38px;margin:14px 0 4px}}
"""
ON, SEND, OPEN = ("ok", "✓"), ("wait", "sending…"), ("wait", "open app")


def dot(c):
    return f'<span class="{c}">●</span>'


def devices(v, edge, watch):
    """edge / watch: (colour class, status) or None when the rider has no such device."""
    ds = [(n, s) for n, s in (("Edge", edge), ("Watch", watch)) if s]
    if v == "A":
        return '<div class="tiles">' + "".join(
            f'<div class="tile"><b>{n}</b><span class="{c}">{dot(c)} {t}</span><i class="chev">›</i></div>' for n, (c, t) in ds) + "</div>"
    if v == "B":
        return "".join(f'<div class="line">{n}<span class="{c}">{dot(c)} {t} <b class="g">&nbsp;›</b></span></div>' for n, (c, t) in ds)
    return '<div class="pill">' + " &nbsp; ".join(f"{dot(c)} {n}" for n, (c, _) in ds) + ' <span class="g">›</span></div>'


def route(name, numbers, edge, watch):
    chips = "".join(f'<span class="chip">{n} <span class="{s[0]}">{s[1]}</span></span>' for n, s in (("Edge", edge), ("Watch", watch)) if s)
    return f'<div class="prof"></div><div class="p"><div class="name">{name}</div><div class="num">{numbers}</div><div class="chips">{chips}</div></div>'


def phone(inner, cap, add=True):
    b = '<div class="btn">Add GPX</div>' if add else ""
    return f'<div><div class="ph">{inner}{b}</div><div class="cap">{cap}</div></div>'


def sheet(v, title):
    here, away = ("ok", "Connected"), ("g", "Away")
    ready, behind = ("ok", "Up to date"), ("wait", "1 waiting")
    r1 = lambda e, w: route("Alto de la Mina", "61.2 km · 940 m up · 2 climbs", e, w)
    r2 = lambda e, w: route("26.12.2026", "53.6 km · 801 m up · 1 climb", e, w)
    back = '<div class="p"><div class="back">‹ Routes</div>'
    screens = [
        phone(devices(v, here, ready) + r1(ON, ON) + r2(ON, ON), "Everything is where it should be"),
        phone(devices(v, away, behind) + r1(SEND, OPEN) + r2(ON, ON), "A new route: Edge is away, watch has not taken it yet"),
        phone(devices(v, here, None) + r1(ON, None) + r2(ON, None), "A rider with an Edge only: no word about a watch"),
        phone(devices(v, here, ready) + '<div class="p" style="margin-top:60px;font-size:44px">No routes yet.</div><div class="p g" style="margin-top:12px">Open a GPX with Unf*cked or add it here.</div>', "No routes"),
        phone(devices(v, here, ready) + r2(ON, ON) + '<div class="undo">Alto de la Mina deleted<b style="color:#ff8f1f">Undo</b></div>', "Just deleted"),
        phone(back + f'<div class="title">Edge 1050</div><div class="ok">● Connected</div><div class="g">Asked 1 min ago</div></div><div style="margin-top:20px"><div class="line">Diary<span class="g">›</span></div><div class="line">Change Edge<span class="g">›</span></div></div>', "Tap on Edge", False),
        phone(back + '<div class="title">Epix</div><div class="ok">● Up to date</div><div class="g">Checked 2 min ago · 5 routes at most</div></div><div style="margin-top:20px"><div class="line">Heart rate to Edge<span class="g">Off ›</span></div><div class="line">Diary<span class="g">›</span></div></div>', "Tap on Watch", False),
        phone(back + '</div>' + r1(ON, OPEN) + '<div class="p g" style="margin-top:22px">Open Unf*cked on your watch to get this route.</div><div class="p red" style="margin-top:34px;font-size:19px">Delete route</div>', "Tap on a route: the long sentence lives here only", False),
    ]
    return f'<h1>{title}</h1><div class="row">' + "".join(screens) + "</div>"


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for v, title in (("A", "A · Device tiles (recommended)"), ("B", "B · Device rows"), ("C", "C · One Devices button")):
        with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False) as f:
            f.write(f"<!doctype html><meta charset=utf-8><style>{CSS}</style>{sheet(v, title)}")
        subprocess.run(["google-chrome", "--headless", "--disable-gpu", "--hide-scrollbars", "--window-size=1520,1600",
                        f"--screenshot={OUT}/devices-{v}.png", f"file://{f.name}"], check=True, capture_output=True)
        Path(f.name).unlink()
