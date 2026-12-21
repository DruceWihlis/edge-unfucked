"""Core of the route profile builder (GPX -> compact ascent profile + elevation shape).

Shared by the CLI (tools/gpx2profile.py) and the server (server/main.py). See tools/gpx2profile.py for the format.
"""
import math
import xml.etree.ElementTree as ET

try:  # server: hardened parser (no entity expansion / external entities); CLI works without it
    from defusedxml.ElementTree import parse as _xml_parse
except ImportError:  # pragma: no cover
    _xml_parse = ET.parse

ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
ESC = "_"
RESAMPLE_M = 20.0
SMOOTH_M = 100.0
HYSTERESIS_M = 3.0
# Empirical calibration: DEM-based GPX ascent after smoothing/hysteresis is ~8% below Komoot's figure on the real
# route (803 m vs 900 m after filtering). Applied to the cumulative ascent.
ASCENT_SCALE = 1.09
ELEV_POINTS = 120       # elevation shape for the profile graphic: ELEV_POINTS intervals -> +1 samples
TRACK_POINTS = 49       # coarse route polyline for course matching on the device: TRACK_POINTS points by distance
ELEV_OFFSET = 200       # stored value = round(elevation) + offset (so -200..3895 m fit in 12 bits)
DEFAULT_STEP = 200
CLIMB_MIN_GAIN = 80     # m: a climb must gain at least this much ...
CLIMB_MIN_LEN = 500     # m: ... be at least this long ...
CLIMB_MIN_AVG = 3.0     # %: ... and have at least this average grade
CLIMB_DIP_M = 10        # m: a dip this deep (or CLIMB_DIP_FRAC of the climb so far, if larger) ends a climb
CLIMB_DIP_FRAC = 0.10
CLIMB_TRIM_M = 200      # m: window for trimming a flat lead-in / summit plateau off a climb
CLIMB_TRIM_PCT = 2.0    # %: the start moves forward / the top back while this window rises less than this
CLIMB_MAX_CHARS = 500   # size cap of the `c` string
DEFAULT_MAX_LEN = 2000  # conservative; the real settings limit is undocumented (see docs/findings.md)


def haversine(lat1, lon1, lat2, lon2):
    r = 6371008.8
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def parse_gpx(path):
    """Return list of (lat, lon, ele-or-None). `path` is a file path or a binary file object.
    trkpt preferred, rtept as fallback."""
    root = _xml_parse(path).getroot()

    def local(tag):
        return tag.rsplit("}", 1)[-1]

    for want in ("trkpt", "rtept"):
        pts = []
        for el in root.iter():
            if local(el.tag) != want:
                continue
            ele = None
            for ch in el:
                if local(ch.tag) == "ele" and ch.text and ch.text.strip():
                    ele = float(ch.text)
            lat, lon = float(el.get("lat")), float(el.get("lon"))
            if not (-90 <= lat <= 90 and -180 <= lon <= 180) or (ele is not None and not -1000 <= ele <= 9000):
                raise ValueError("coordinate or elevation out of range")
            pts.append((lat, lon, ele))
        if len(pts) >= 2:
            return pts
    raise ValueError("no usable trkpt/rtept (need at least 2) in GPX")


def distances_and_elevations(pts):
    """Cumulative distance (m) and elevation per point; duplicates dropped, missing ele filled."""
    if all(p[2] is None for p in pts):
        raise ValueError("GPX has no elevation data")
    dist, ele = [0.0], []
    last = pts[0]
    first_ele = next(p[2] for p in pts if p[2] is not None)
    ele.append(pts[0][2] if pts[0][2] is not None else first_ele)
    for p in pts[1:]:
        d = haversine(last[0], last[1], p[0], p[1])
        if d < 0.5:
            continue
        dist.append(dist[-1] + d)
        ele.append(p[2] if p[2] is not None else ele[-1])
        last = p
    if len(dist) < 2:
        raise ValueError("route has no length")
    return dist, ele


def resample(dist, ele, step=RESAMPLE_M):
    total = dist[-1]
    n = int(total // step)
    xs = [i * step for i in range(n + 1)]
    if total - xs[-1] > 1e-6:
        xs.append(total)
    ys, j = [], 0
    for x in xs:
        while j < len(dist) - 2 and dist[j + 1] < x:
            j += 1
        span = dist[j + 1] - dist[j]
        t = 0.0 if span <= 0 else min(1.0, max(0.0, (x - dist[j]) / span))
        ys.append(ele[j] + t * (ele[j + 1] - ele[j]))
    return xs, ys


def smooth(ys, spacing=RESAMPLE_M, window=SMOOTH_M):
    half = max(1, int(round(window / spacing / 2)))
    out = []
    for i in range(len(ys)):
        lo, hi = max(0, i - half), min(len(ys), i + half + 1)
        out.append(sum(ys[lo:hi]) / (hi - lo))
    return out


def cumulative_ascent(ys, threshold=HYSTERESIS_M):
    """Cumulative ascent per sample, counted with a hysteresis threshold."""
    ref, mode, asc = ys[0], 0, 0.0  # mode: 0 undecided, 1 up, -1 down
    out = [0.0]
    for e in ys[1:]:
        if mode == 1:
            if e > ref:
                asc += e - ref
                ref = e
            elif e <= ref - threshold:
                ref, mode = e, -1
        elif mode == -1:
            if e < ref:
                ref = e
            elif e >= ref + threshold:
                asc += e - ref
                ref, mode = e, 1
        elif e >= ref + threshold:
            asc += e - ref
            ref, mode = e, 1
        elif e <= ref - threshold:
            ref, mode = e, -1
        out.append(asc)
    return out


def sample_cumulative(xs, cum, total, step):
    """Cumulative ascent at 0, step, 2*step, ..., total (linear interpolation)."""
    n = int(math.ceil(total / step - 1e-9))
    pts, j = [], 0
    for k in range(n + 1):
        x = min(k * step, total)
        while j < len(xs) - 2 and xs[j + 1] < x:
            j += 1
        span = xs[j + 1] - xs[j]
        t = 0.0 if span <= 0 else min(1.0, max(0.0, (x - xs[j]) / span))
        pts.append(cum[j] + t * (cum[j + 1] - cum[j]))
    return pts


def encode_deltas(deltas):
    out = []
    for v in deltas:
        if v < 0 or v > 4095:
            raise ValueError("per-step ascent out of range: %r" % v)
        if v < 63:
            out.append(ALPHABET[v])
        else:
            out.append(ESC + ALPHABET[v >> 6] + ALPHABET[v & 63])
    return "".join(out)


def decode_deltas(data):
    out, i = [], 0
    while i < len(data):
        v = ALPHABET.index(data[i])
        if data[i] == ESC:
            v = ALPHABET.index(data[i + 1]) * 64 + ALPHABET.index(data[i + 2])
            i += 2
        out.append(v)
        i += 1
    return out


def encode_elevation(values):
    """Elevation shape "e1;<count>;<data>": count samples, each 2 chars (hi*64+lo) of round(ele)+ELEV_OFFSET."""
    out = []
    for v in values:
        q = int(round(v)) + ELEV_OFFSET
        if q < 0 or q > 4095:
            raise ValueError("elevation out of range: %r" % v)
        out.append(ALPHABET[q >> 6] + ALPHABET[q & 63])
    return "e1;%d;%s" % (len(values), "".join(out))


def decode_elevation(s):
    ver, count, data = s.split(";", 2)
    if ver != "e1" or len(data) != 2 * int(count):
        raise ValueError("bad elevation string")
    return [ALPHABET.index(data[2 * i]) * 64 + ALPHABET.index(data[2 * i + 1]) - ELEV_OFFSET for i in range(int(count))]


def elevation_shape(xs, ys, total, n=ELEV_POINTS):
    """n+1 elevations (m) at evenly spaced distances 0..total from the smoothed resampled profile."""
    out, j = [], 0
    for k in range(n + 1):
        x = total * k / n
        while j < len(xs) - 2 and xs[j + 1] < x:
            j += 1
        span = xs[j + 1] - xs[j]
        t = 0.0 if span <= 0 else min(1.0, max(0.0, (x - xs[j]) / span))
        out.append(ys[j] + t * (ys[j + 1] - ys[j]))
    return out


def make_profile(length_m, step, cum_samples):
    rounded = [int(round(c)) for c in cum_samples]
    deltas = [rounded[i + 1] - rounded[i] for i in range(len(rounded) - 1)]
    return "v1;%d;%d;%s" % (int(round(length_m)), step, encode_deltas(deltas))


def decode_profile(s):
    """Return (L, step, cumulative list with N+1 entries)."""
    ver, length, step, data = s.split(";", 3)
    if ver != "v1":
        raise ValueError("unsupported version " + ver)
    cum = [0]
    for d in decode_deltas(data):
        cum.append(cum[-1] + d)
    return int(length), int(step), cum


def ascent_at(profile_tuple, s):
    """Cumulative ascent at distance s (reference of the Monkey C interpolation)."""
    length, step, cum = profile_tuple
    s = min(max(s, 0), length)
    n = len(cum) - 1
    i = min(int(s // step), n - 1)
    seg_start = i * step
    seg_len = min(step, length - seg_start)
    t = 0.0 if seg_len <= 0 else (s - seg_start) / seg_len
    return cum[i] + (cum[i + 1] - cum[i]) * t


def build(pts, step=DEFAULT_STEP, max_len=DEFAULT_MAX_LEN, scale=ASCENT_SCALE):
    dist, ele = distances_and_elevations(pts)
    total = dist[-1]
    xs, ys = resample(dist, ele)
    ys = smooth(ys)
    cum = [c * scale for c in cumulative_ascent(ys)]
    while True:
        samples = sample_cumulative(xs, cum, total, step)
        profile = make_profile(total, step, samples)
        if len(profile) <= max_len:
            break
        step += 100
    elevation = encode_elevation(elevation_shape(xs, ys, total))
    tdist, tpts = [0.0], [pts[0]]
    for p in pts[1:]:  # same de-duplication as distances_and_elevations
        d = haversine(tpts[-1][0], tpts[-1][1], p[0], p[1])
        if d >= 0.5:
            tdist.append(tdist[-1] + d)
            tpts.append(p)
    track = encode_track(track_shape(tpts, tdist))
    climbs = encode_climbs(find_climbs(xs, ys), total)
    return profile, {"climbs": climbs, "track": track, "length_m": total, "ascent_m": cum[-1], "step": step, "string_len": len(profile),
                     "elevation": elevation, "hi": int(round(max(ele))), "lo": int(round(min(ele)))}


def track_shape(pts, dist, n=TRACK_POINTS):
    """n (lat, lon) points evenly spaced by distance along the route (first = start, last = end).
    `dist` is the cumulative distance per point of `pts` (same length), linear interpolation in between."""
    total = dist[-1]
    out, j = [], 0
    for k in range(n):
        x = total * k / (n - 1)
        while j < len(dist) - 2 and dist[j + 1] < x:
            j += 1
        span = dist[j + 1] - dist[j]
        t = 0.0 if span <= 0 else min(1.0, max(0.0, (x - dist[j]) / span))
        out.append((pts[j][0] + t * (pts[j + 1][0] - pts[j][0]), pts[j][1] + t * (pts[j + 1][1] - pts[j][1])))
    return out


def encode_track(points):
    """Track "t1;<n>;<lat0>,<lon0>;<data>": coordinates in 1e-4 degree; first point as plain integers, then per point
    dlat, dlon, each 2 chars (delta + 2048 as hi/lo base-64 digits)."""
    q = [(int(round(lat * 10000)), int(round(lon * 10000))) for lat, lon in points]
    out = []
    for i in range(1, len(q)):
        for d in (q[i][0] - q[i - 1][0], q[i][1] - q[i - 1][1]):
            v = d + 2048
            if v < 0 or v > 4095:
                raise ValueError("track delta out of range: %r" % d)
            out.append(ALPHABET[v >> 6] + ALPHABET[v & 63])
    return "t1;%d;%d,%d;%s" % (len(q), q[0][0], q[0][1], "".join(out))


def decode_track(s):
    ver, count, first, data = s.split(";", 3)
    n = int(count)
    if ver != "t1" or len(data) != 4 * (n - 1):
        raise ValueError("bad track string")
    lat, lon = (int(x) for x in first.split(","))
    out = [(lat / 10000.0, lon / 10000.0)]
    for i in range(n - 1):
        c = data[4 * i:4 * i + 4]
        lat += ALPHABET.index(c[0]) * 64 + ALPHABET.index(c[1]) - 2048
        lon += ALPHABET.index(c[2]) * 64 + ALPHABET.index(c[3]) - 2048
        out.append((lat / 10000.0, lon / 10000.0))
    return out


def _interp(xs, ys, x, j=0):
    """Linear interpolation of ys at distance x (xs ascending); `j` is a start hint."""
    while j < len(xs) - 2 and xs[j + 1] < x:
        j += 1
    span = xs[j + 1] - xs[j]
    t = 0.0 if span <= 0 else min(1.0, max(0.0, (x - xs[j]) / span))
    return ys[j] + t * (ys[j + 1] - ys[j])


def find_climbs(xs, ys):
    """Climbs of a (smoothed, resampled) profile: list of dicts start_m, len_m, gain_m, max_pct, bins (grades in %).
    A climb starts at a local minimum and runs to its top; it survives a dip of max(CLIMB_DIP_M, CLIMB_DIP_FRAC * gain
    so far) below the running top. Kept when gain >= CLIMB_MIN_GAIN, length >= CLIMB_MIN_LEN, avg >= CLIMB_MIN_AVG."""
    n = len(ys)
    out, pos = [], 0
    while pos < n - 1:
        start = pos
        while start < n - 1 and ys[start + 1] <= ys[start]:   # down to the local minimum
            start += 1
        top, i = start, start + 1
        while i < n:
            if ys[i] <= ys[start]:                 # a lower point than the start: the climb has not really begun
                start = top = i
            elif ys[i] > ys[top]:
                top = i
            elif ys[i] < ys[top] - max(CLIMB_DIP_M, CLIMB_DIP_FRAC * (ys[top] - ys[start])):
                break
            i += 1
        pos = max(top, pos + 1)
        start, top = _trim(xs, ys, start, top)
        gain, length = ys[top] - ys[start], xs[top] - xs[start]
        if gain >= CLIMB_MIN_GAIN and length >= CLIMB_MIN_LEN and gain / length * 100 >= CLIMB_MIN_AVG:
            out.append(_climb(xs, ys, start, top))
    return out


def _trim(xs, ys, a, b):
    """Cut a gentle lead-in and a flat summit plateau off a climb: move the start forward while the next CLIMB_TRIM_M
    rises less than CLIMB_TRIM_PCT, and the top back while the last CLIMB_TRIM_M before it does (shorter windows near
    the other end are scaled)."""
    while a < b:
        x2 = min(xs[a] + CLIMB_TRIM_M, xs[b])
        if _interp(xs, ys, x2) - ys[a] >= CLIMB_TRIM_PCT / 100 * (x2 - xs[a]):
            break
        a += 1
    while b > a:
        x1 = max(xs[b] - CLIMB_TRIM_M, xs[a])
        if ys[b] - _interp(xs, ys, x1) >= CLIMB_TRIM_PCT / 100 * (xs[b] - x1):
            break
        b -= 1
    return a, b


def _climb(xs, ys, a, b):
    length = xs[b] - xs[a]
    best, j = 0.0, a
    for i in range(a, b):
        j = max(j, i + 1)
        while j < b and xs[j] - xs[i] < 100:
            j += 1
        if xs[j] > xs[i]:
            best = max(best, (ys[j] - ys[i]) / (xs[j] - xs[i]) * 100)
    nb = min(40, max(6, int(round(length / 250))))
    edges = [_interp(xs, ys, xs[a] + length * k / nb) for k in range(nb + 1)]
    run = length / nb
    return {"start_m": xs[a], "len_m": length, "gain_m": ys[b] - ys[a], "max_pct": min(63, max(0, int(round(best)))),
            "bins": [int(round((edges[k + 1] - edges[k]) / run * 100)) for k in range(nb)]}


def _c1(v):
    return ALPHABET[min(63, max(0, v))]


def _c2(v):
    v = min(4095, max(0, v))
    return ALPHABET[v >> 6] + ALPHABET[v & 63]


def _climb_unit(route_len_m):
    return 50 if route_len_m <= 204000 else 100 if route_len_m <= 409000 else 200


def encode_climbs(climbs, route_len_m):
    """Climbs string "c1;<U>;<climb>;..." (see server/README.md, Climbs): climb = start(2, units of U) len(2) gain(2, m) max(1, %)
    bins (grade % + 8, 1 char each). At most CLIMB_MAX_CHARS: the climbs with the smallest gain are dropped first."""
    unit = _climb_unit(route_len_m)
    items = [(c, "%s%s%s%s%s" % (_c2(int(round(c["start_m"] / unit))), _c2(int(round(c["len_m"] / unit))),
                                 _c2(int(round(c["gain_m"]))), _c1(c["max_pct"]), "".join(_c1(g + 8) for g in c["bins"])))
             for c in climbs]
    while True:
        s = "c1;%d;%s" % (unit, ";".join(e for _, e in items))
        if len(s) <= CLIMB_MAX_CHARS or not items:
            return s
        items.pop(min(range(len(items)), key=lambda k: items[k][0]["gain_m"]))


def decode_climbs(s):
    """Inverse of encode_climbs (reference for the Monkey C parser): list of dicts like find_climbs, in metres."""
    parts = s.split(";")
    if parts[0] != "c1":
        raise ValueError("unsupported version " + parts[0])
    unit, out = int(parts[1]), []
    for c in (p for p in parts[2:] if p):
        v = [ALPHABET.index(ch) for ch in c]
        out.append({"start_m": (v[0] * 64 + v[1]) * unit, "len_m": (v[2] * 64 + v[3]) * unit, "gain_m": v[4] * 64 + v[5],
                    "max_pct": v[6], "bins": [x - 8 for x in v[7:]]})
    return out
