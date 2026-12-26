"""Road surface along a route: Valhalla map matching (Overpass as fallback), compact run-length string for the Edge.

Categories: A asphalt, R cobbles (rough paved), G gravel, T trail, U unknown. The GPX itself is never kept: `prepare` reduces the
parsed track to a few hundred points in memory, a single background worker turns them into the string, and nothing here
logs coordinates. All HTTP goes through `_send`, so tests can replace it (they never call the public services).
"""
import json
import math
import queue
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

import gpxprofile

VERSION = "0.8.0"
USER_AGENT = "edge-unfucked-route-server/%s (+https://github.com/DruceWihlis/edge-unfucked)" % VERSION
VALHALLA_URL = "https://valhalla1.openstreetmap.de/trace_attributes"
OVERPASS_URL = "https://overpass-api.de/api/interpreter"

MIN_INTERVAL = 1.1          # s between two requests to the public instances (FOSSGIS: 1 request/s)
TIMEOUT = 30                # s per request
RETRIES = 2                 # extra attempts on 5xx / 429 / network errors
BACKOFF = 2.0               # s, doubled per retry
STEP_M = 120.0              # about one point per 100-150 m
CORNER_TOL_M = 5.0          # Douglas-Peucker tolerance: keeps turns
MAX_GAP_M = 150.0
CHUNK = 800                 # points per Valhalla request
CHUNK_OVERLAP = 3
OVERPASS_CHUNK = 150        # points per Overpass query (keeps the answer small)
MATCH_M = 25.0              # Overpass matcher: a way counts when it is closer than this
MIN_RUN_M = 50.0
MAX_STRING = 400
QUEUE_MAX = 50

CATS = "ARGTU"
PATH_USES = {"path", "mountain_bike", "footway", "bridleway", "pedestrian", "sidewalk", "steps", "elevator"}


# ---- mapping (docs/research/surface.md, section F)
def valhalla_category(surface, use=None):
    s, u = (surface or "").lower(), (use or "").lower()
    if s in ("paved_smooth", "paved"):
        return "A"
    if s == "paved_rough":
        return "R"
    if s in ("compacted", "gravel"):
        return "T" if u in PATH_USES else "G"
    if s in ("dirt", "path"):
        return "T"
    return "U"


ASPHALT = {"asphalt", "paved", "concrete:lanes", "chipseal", "metal"}
ROUGH = {"paving_stones", "sett", "cobblestone", "unhewn_cobblestone", "concrete:plates", "bricks", "brick", "metal_grid",
         "wood"}
GRAVEL = {"gravel", "fine_gravel", "compacted", "pebblestone", "unpaved", "rock"}
TRAIL = {"dirt", "ground", "earth", "mud", "sand", "grass", "grass_paver", "woodchips", "snow", "ice"}
BAD = {"intermediate", "bad", "very_bad", "horrible", "very_horrible", "impassable"}
ROADS = {"motorway", "trunk", "primary", "secondary", "tertiary", "unclassified", "residential", "living_street",
         "service", "road", "cycleway", "motorway_link", "trunk_link", "primary_link", "secondary_link", "tertiary_link"}


def osm_category(tags):
    """OSM tags of a way -> category (first match wins, see the table in the research doc)."""
    surface, hw = tags.get("surface", ""), tags.get("highway", "")
    bad = tags.get("smoothness", "") in BAD
    tt = tags.get("tracktype", "")
    if surface in ASPHALT:
        return "R" if bad else "A"
    if surface == "concrete":
        return "R" if bad else "A"
    if surface in ROUGH:
        return "R"
    if surface in GRAVEL:
        return "G"
    if surface in TRAIL:
        return "T"
    if tt in ("grade1", "grade2"):
        return "G"
    if tt in ("grade3", "grade4", "grade5"):
        return "T"
    if hw == "track":
        if tags.get("mtb:scale") or tags.get("bicycle") == "no":
            return "T"
        return "G"
    if hw in ("path", "bridleway"):
        return "T"
    if hw == "footway":
        return "A" if tags.get("footway") in ("sidewalk", "crossing") else "T"
    if hw in ROADS or hw == "pedestrian":
        return "R" if bad else "A"
    return "U"


# ---- downsampling and chunking
def prepare(pts):
    """Parsed GPX points -> (shape, cum): about one (lat, lon) per 100-150 m, turns kept, and the cumulative distance (m)
    of each along the same axis as the elevation profile (duplicates dropped like gpxprofile.distances_and_elevations)."""
    last, kept, dist = pts[0], [pts[0]], [0.0]
    for p in pts[1:]:
        d = gpxprofile.haversine(last[0], last[1], p[0], p[1])
        if d < 0.5:
            continue
        dist.append(dist[-1] + d)
        kept.append(p)
        last = p
    n = len(kept)
    lat0 = math.radians(kept[0][0])
    kx, ky = 111320.0 * math.cos(lat0), 110574.0
    xy = [(p[1] * kx, p[0] * ky) for p in kept]
    keep = {0, n - 1}
    stack = [(0, n - 1)]
    while stack:                      # Douglas-Peucker (iterative): the corners
        a, b = stack.pop()
        if b - a < 2:
            continue
        (ax, ay), (bx, by) = xy[a], xy[b]
        dx, dy = bx - ax, by - ay
        ln = math.hypot(dx, dy)
        far, fi = -1.0, a
        for i in range(a + 1, b):
            px, py = xy[i][0] - ax, xy[i][1] - ay
            d = abs(px * dy - py * dx) / ln if ln > 0 else math.hypot(px, py)
            if d > far:
                far, fi = d, i
        if far > CORNER_TOL_M:
            keep.add(fi)
            stack += [(a, fi), (fi, b)]
    idx = sorted(keep)
    out = [idx[0]]
    for i in idx[1:]:                 # long straight gaps: add points about every STEP_M
        if dist[i] - dist[out[-1]] > MAX_GAP_M:
            for j in range(out[-1] + 1, i):
                if dist[j] - dist[out[-1]] >= STEP_M and dist[i] - dist[j] >= STEP_M / 2:
                    out.append(j)
        out.append(i)
    return [(kept[i][0], kept[i][1]) for i in out], [dist[i] for i in out]


def chunk_ranges(n, size=None, overlap=None):
    """[(start, end)) index ranges of at most `size` points that share `overlap` points."""
    size, overlap = size or CHUNK, CHUNK_OVERLAP if overlap is None else overlap
    if n <= size:
        return [(0, n)]
    out, s = [], 0
    while True:
        e = min(n, s + size)
        out.append((s, e))
        if e >= n:
            return out
        s = e - overlap


# ---- HTTP
_throttle_lock = threading.Lock()
_last_request = [0.0]


def _sleep(s):
    time.sleep(s)


def _send(url, body, content_type, timeout):
    """One POST. Returns (status, bytes); raises OSError on network trouble. Replaced in tests."""
    req = urllib.request.Request(url, data=body, method="POST",
                                 headers={"Content-Type": content_type, "User-Agent": USER_AGENT, "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read(32 * 1024 * 1024)
    except urllib.error.HTTPError as e:
        return e.code, b""


def request_json(url, body, content_type):
    """POST with the rate limit, timeout and retries (5xx / 429 / network, with backoff). Raises on failure."""
    err = None
    for attempt in range(RETRIES + 1):
        with _throttle_lock:
            wait = _last_request[0] + MIN_INTERVAL - time.monotonic()
            if wait > 0:
                _sleep(wait)
            _last_request[0] = time.monotonic()
        try:
            status, data = _send(url, body, content_type, TIMEOUT)
        except (OSError, ValueError) as e:
            err = type(e).__name__
        else:
            if status == 200:
                return json.loads(data)
            err = "HTTP %d" % status
            if status < 500 and status != 429:
                break
        if attempt < RETRIES:
            _sleep(BACKOFF * 2 ** attempt)
    raise RuntimeError(err)


# ---- Valhalla
def valhalla_chunk(shape):
    """Per segment (len(shape) - 1) category letters or None, from trace_attributes.

    Edges are tied to our points through `matched_points` (one per point sent). `begin_shape_index` / `end_shape_index`
    of an edge count the points of Valhalla's own path geometry, not ours."""
    req = {"shape": [{"lat": round(a, 6), "lon": round(b, 6)} for a, b in shape], "costing": "bicycle",
           "shape_match": "map_snap",
           "filters": {"action": "include", "attributes": ["edge.surface", "edge.use", "edge.length", "matched.type",
                                                           "matched.edge_index", "matched.distance_along_edge"]}}
    res = request_json(VALHALLA_URL, json.dumps(req).encode(), "application/json")
    cats = match_points(len(shape), res.get("edges") or [], res.get("matched_points") or [])
    if all(c is None for c in cats):
        raise RuntimeError("no edges")
    return cats


def match_points(n, edges, matched):
    """The category that covers most of the matched path between points i and i + 1, or None."""
    if len(matched) != n:
        return [None] * (n - 1)
    start = [0.0]                                  # km along the matched path where each edge begins
    for e in edges:
        start.append(start[-1] + (e.get("length") or 0))
    at = []                                        # per point: (edge index, km along the path) or None
    for m in matched:
        i = m.get("edge_index")
        if m.get("type") == "unmatched" or not isinstance(i, int) or not 0 <= i < len(edges):
            at.append(None)
        else:
            at.append((i, start[i] + (m.get("distance_along_edge") or 0) * (edges[i].get("length") or 0)))
    cats = []
    for a, b in zip(at, at[1:]):
        if a is None or b is None:
            cats.append(None)
            continue
        got = {}
        for k in range(a[0], b[0] + 1):
            km = min(b[1], start[k + 1]) - max(a[1], start[k])
            if km > 0:
                c = valhalla_category(edges[k].get("surface"), edges[k].get("use"))
                got[c] = got.get(c, 0.0) + km
        cats.append(max(got, key=got.get) if got else valhalla_category(edges[a[0]].get("surface"), edges[a[0]].get("use")))
    return cats


# ---- Overpass matcher
CELL = 0.0005


def overpass_chunk(shape):
    south, north = min(p[0] for p in shape), max(p[0] for p in shape)
    west, east = min(p[1] for p in shape), max(p[1] for p in shape)
    pad = 0.0004
    q = "[out:json][timeout:60];way[highway](%.5f,%.5f,%.5f,%.5f);out geom tags;" % (south - pad, west - pad, north + pad, east + pad)
    res = request_json(OVERPASS_URL, ("data=" + urllib.parse.quote(q)).encode(), "application/x-www-form-urlencoded")
    return match_ways(shape, res.get("elements") or [])


def match_ways(shape, elements):
    """Per segment category: the nearest way (within MATCH_M of the segment midpoint, bearing breaks ties), else None."""
    lat0 = math.radians(shape[0][0])
    kx, ky = 111320.0 * math.cos(lat0), 110574.0

    def proj(lat, lon):
        return lon * kx, lat * ky

    cells = [(int(x // (CELL * kx)), int(y // (CELL * ky))) for x, y in (proj(a, b) for a, b in shape)]
    lim = (min(c[0] for c in cells) - 1, min(c[1] for c in cells) - 1, max(c[0] for c in cells) + 1,
           max(c[1] for c in cells) + 1)       # only cells near the track matter (a long way must not fill the grid)
    grid = {}
    for el in elements:
        geom, tags = el.get("geometry") or [], el.get("tags") or {}
        if el.get("type") != "way" or len(geom) < 2:
            continue
        cat = osm_category(tags)
        pp = [proj(g["lat"], g["lon"]) for g in geom]
        for (ax, ay), (bx, by) in zip(pp, pp[1:]):
            seg = (ax, ay, bx, by, cat)
            for cx in range(max(int(min(ax, bx) // (CELL * kx)), lim[0]), min(int(max(ax, bx) // (CELL * kx)), lim[2]) + 1):
                for cy in range(max(int(min(ay, by) // (CELL * ky)), lim[1]), min(int(max(ay, by) // (CELL * ky)), lim[3]) + 1):
                    grid.setdefault((cx, cy), []).append(seg)
    out = []
    for (la, lo), (lb, lob) in zip(shape, shape[1:]):
        ax, ay = proj(la, lo)
        bx, by = proj(lb, lob)
        mx, my = (ax + bx) / 2, (ay + by) / 2
        tb = math.atan2(by - ay, bx - ax)
        best, cat = None, None
        cx, cy = int(mx // (CELL * kx)), int(my // (CELL * ky))
        seen = set()
        for gx in (cx - 1, cx, cx + 1):
            for gy in (cy - 1, cy, cy + 1):
                for seg in grid.get((gx, gy), ()):
                    if id(seg) in seen:
                        continue
                    seen.add(id(seg))
                    sx, sy, ex, ey, c = seg
                    dx, dy = ex - sx, ey - sy
                    ln2 = dx * dx + dy * dy
                    t = 0.0 if ln2 == 0 else max(0.0, min(1.0, ((mx - sx) * dx + (my - sy) * dy) / ln2))
                    d = math.hypot(mx - (sx + t * dx), my - (sy + t * dy))
                    if d > MATCH_M:
                        continue
                    ang = abs(math.atan2(dy, dx) - tb) % math.pi
                    ang = min(ang, math.pi - ang)
                    score = d + ang * 20.0       # a parallel way 10 m away loses against a crossing way only when closer
                    if best is None or score < best:
                        best, cat = score, c
        out.append(cat)
    return out


# ---- assembly
def compute(shape, cum):
    """(shape, cum) from `prepare` -> (encoded string or None, 'ok' | 'failed'). Never raises."""
    n = len(shape)
    seg = [None] * (n - 1)
    any_ok = False
    for a, b in chunk_ranges(n):
        part = None
        try:
            part = valhalla_chunk(shape[a:b])
        except Exception:
            part = _overpass_part(shape[a:b])
        if part is None:
            continue
        any_ok = True
        for i, c in enumerate(part):
            if c is not None:
                seg[a + i] = c
    if not any_ok:
        return None, "failed"
    runs = []
    for i, c in enumerate(seg):
        runs.append((c or "U", cum[i + 1] - cum[i]))
    s = encode(runs, cum[-1])
    if not any(ch in "ARGT" for ch in s[3:]):
        return None, "failed"
    return s, "ok"


def _overpass_part(shape):
    out = []
    for a, b in chunk_ranges(len(shape), OVERPASS_CHUNK, 1):
        try:
            out += overpass_chunk(shape[a:b])
        except Exception:
            out += [None] * (b - a - 1)
    return out if any(c is not None for c in out) else None


# ---- encoding
def _merge_equal(runs):
    out = []
    for c, ln in runs:
        if out and out[-1][0] == c:
            out[-1] = (c, out[-1][1] + ln)
        elif ln > 0 or not out:
            out.append((c, ln))
    return out


def _absorb(runs, min_len, limit=None):
    """Merge the shortest run into its longer neighbour while it is shorter than `min_len` (and, with `limit`, while
    the rendered string is longer than `limit` bytes)."""
    runs = _merge_equal(runs)
    while len(runs) > 1:
        i = min(range(len(runs)), key=lambda k: runs[k][1])
        if runs[i][1] >= min_len and (limit is None or len(render(runs)) <= limit):
            break
        left = runs[i - 1][1] if i > 0 else -1
        right = runs[i + 1][1] if i + 1 < len(runs) else -1
        j = i - 1 if left >= right else i + 1
        c = runs[j][0]
        lo, hi = min(i, j), max(i, j)
        runs[lo:hi + 1] = [(c, runs[i][1] + runs[j][1])]
        runs = _merge_equal(runs)
    return runs


def render(runs):
    return "s1;" + "".join("%s%d" % (c, ln) for c, ln in runs)


def encode(runs, total_m):
    """Runs [(category, metres)] in route order -> "s1;A120R30..." with lengths in whole 10 m units (sum = total / 10)."""
    runs = _absorb(runs, MIN_RUN_M)
    total_u = max(1, int(round(total_m / 10.0)))
    cum, units, prev = 0.0, [], 0
    for k, (c, ln) in enumerate(runs):
        cum += ln
        b = total_u if k == len(runs) - 1 else min(total_u, int(round(cum * total_u / max(total_m, 1e-9))))
        units.append((c, b - prev))
        prev = b
    runs = _absorb([r for r in units if r[1] > 0] or [("U", total_u)], 0, MAX_STRING)
    return render(runs)


def decode(s):
    """"s1;A120R30" -> [(category, units)] (for tests and tools)."""
    if not s.startswith("s1;"):
        raise ValueError("bad surface string")
    out, cur, num = [], "", ""
    for ch in s[3:] + "\0":
        if ch.isdigit():
            num += ch
        else:
            if cur:
                out.append((cur, int(num)))
            cur, num = ch, ""
    return out


# ---- background worker: one job at a time, process-wide
_jobs = queue.Queue(QUEUE_MAX)
_worker = [None]
_worker_lock = threading.Lock()


def _work():
    while True:
        store, rid, prep = _jobs.get()
        try:
            try:
                s, status = compute(*prep)
            except Exception:
                s, status = None, "failed"
            try:
                store.set_surface(rid, s, status)
            except Exception:
                pass
        finally:
            _jobs.task_done()


def enqueue(store, rid, prep):
    """Queue a route for surface computation. False when the queue is full (the caller marks the route failed)."""
    with _worker_lock:
        if _worker[0] is None or not _worker[0].is_alive():
            _worker[0] = threading.Thread(target=_work, name="surface", daemon=True)
            _worker[0].start()
    try:
        _jobs.put_nowait((store, rid, prep))
        return True
    except queue.Full:
        return False


def wait_idle():
    """Block until the queue is drained (tests)."""
    _jobs.join()
