"""Edge Unfucked route server: pairing, GPX upload and route profiles for the Edge data field."""
import io
import ipaddress
import json
import os
import secrets
import threading
import time
import unicodedata
from collections import defaultdict, deque
from urllib.parse import parse_qs, urlparse

from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.responses import HTMLResponse, PlainTextResponse, RedirectResponse, Response
from starlette.concurrency import run_in_threadpool

import gpxprofile
import qrhex
import store as store_mod
import surface
import web

MAX_BODY = 5 * 1024 * 1024
MAX_RESPONSE = 4500        # bytes; Background.exit limit on the Edge is ~8 KB incl. serialization overhead
MAX_ROUTES = 20


def make_route(rid, name, gpx_source, changed=0):
    """GPX (path or binary file object) -> route object. Raises ValueError on bad GPX."""
    return route_from_pts(rid, name, gpxprofile.parse_gpx(gpx_source), changed)


def route_from_pts(rid, name, pts, changed=0):
    profile, info = gpxprofile.build(pts)
    return {"id": rid, "name": name, "len": int(round(info["length_m"])), "asc": int(round(info["ascent_m"])),
            "p": profile, "e": info["elevation"], "t": info["track"], "changed": int(changed),
            "hi": info["hi"], "lo": info["lo"], "c": info["climbs"]}


def dumps(obj):
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False)


def fit_routes(routes, limit, cap=MAX_RESPONSE, extra=None):
    """Newest first; keep at most `limit`. Until the whole reply (plus `extra` keys) fits `cap` bytes: first take the
    climbs string `c` off the older routes (the newest keeps its `c`), then the surface string `s` off the oldest routes
    (the newest keeps its `s` the longest), then drop the oldest routes."""
    routes = [dict(r) for r in sorted(routes, key=lambda r: r["changed"], reverse=True)[:limit]]
    while routes and len(dumps(dict({"v": 1, "routes": routes}, **(extra or {}))).encode()) > cap:
        old_c = next((r for r in reversed(routes[1:]) if "c" in r), None)
        old = next((r for r in reversed(routes[1:]) if "s" in r), None)
        if old_c is not None:
            del old_c["c"]
        elif old is not None:
            del old["s"]
        elif len(routes) == 1 and "s" in routes[0]:
            del routes[0]["s"]
        else:
            routes.pop()
    return routes


app = FastAPI(title="Edge Unfucked route server", docs_url=None, redoc_url=None, openapi_url=None)
PARSE_SEM = threading.BoundedSemaphore(2)   # at most 2 GPX parses at a time (CPU heavy)
app.state.store = None
app.state.limiter = None
SESSION_COOKIE = "eu_session"
PAIR_BODY_MAX = 1024


class Limiter:
    """Sliding-window counters in memory, per (bucket, key). Not persisted, not shared between processes."""

    def __init__(self, clock=time.monotonic):
        self.clock, self.hits, self.lock = clock, defaultdict(deque), threading.Lock()

    def allow(self, bucket, key, n, window):
        now = self.clock()
        with self.lock:
            if len(self.hits) > 50000:
                self.hits = defaultdict(deque, {k: v for k, v in self.hits.items() if v and now - v[-1] < 3600})
            q = self.hits[(bucket, key)]
            while q and now - q[0] >= window:
                q.popleft()
            if len(q) >= n:
                return False
            q.append(now)
            return True


def get_store():
    if app.state.store is None:
        app.state.store = store_mod.Store(os.environ.get("DATA_DIR") or "data")
    app.state.store.cleanup()
    return app.state.store


def limit(request, bucket, n, window):
    """429 when this client IP is over its budget."""
    if app.state.limiter is None:
        app.state.limiter = Limiter()
    if not app.state.limiter.allow(bucket, client_ip(request), n, window):
        raise HTTPException(429, "too many requests, try again later", headers={"Retry-After": str(window)})


def client_ip(request):
    """Railway's edge proxy passes the client address in X-Real-IP (docs.railway.com, Public Networking > Specs and
    Limits). That header is trusted only when named by CLIENT_IP_HEADER or when RAILWAY_ENVIRONMENT is set (we run on
    Railway); otherwise, and if the header is missing/invalid, the TCP peer address is used."""
    hdr = os.environ.get("CLIENT_IP_HEADER") or ("x-real-ip" if os.environ.get("RAILWAY_ENVIRONMENT") else "")
    v = request.headers.get(hdr, "").strip() if hdr else ""
    try:
        return str(ipaddress.ip_address(v))
    except ValueError:
        return request.client.host if request.client else "unknown"


def bearer(request):
    h = request.headers.get("authorization", "")
    return h[7:] if h[:7].lower() == "bearer " else ""


def unauthorized():
    return HTTPException(401, "unauthorized", headers={"WWW-Authenticate": "Bearer"})


def check_origin(request):
    """State-changing browser requests must come from this site (Origin host == Host)."""
    o = request.headers.get("origin")
    if not o or urlparse(o).netloc != request.headers.get("host", "\0"):
        raise HTTPException(403, "bad origin")


def session_device(request):
    dev = get_store().session_device(request.cookies.get(SESSION_COOKIE))
    if dev is None:
        raise HTTPException(401, "not connected")
    return dev


def clean_name(s):
    s = "".join(" " if c.isspace() else c for c in (s or "") if unicodedata.category(c)[0] != "C" or c.isspace())
    return " ".join(s.split())[:60] or "Route"


def html(make, status=200, **kw):
    nonce = secrets.token_urlsafe(12)
    r = HTMLResponse(make(nonce, **kw), status_code=status)
    r.headers["Content-Security-Policy"] = (
        "default-src 'none'; style-src 'nonce-%s'; script-src 'nonce-%s'; font-src 'self'; connect-src 'self'; form-action 'self'; "
        "base-uri 'none'; frame-ancestors 'none'" % (nonce, nonce))
    return r


@app.middleware("http")
async def security_headers(request: Request, call_next):
    r = await call_next(request)
    r.headers.setdefault("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
    r.headers.setdefault("Cache-Control", "no-store")
    r.headers["X-Content-Type-Options"] = "nosniff"
    r.headers["Referrer-Policy"] = "same-origin"   # not no-referrer: browsers then send "Origin: null" with forms
    r.headers["X-Frame-Options"] = "DENY"
    return r


@app.exception_handler(HTTPException)
async def http_error(request: Request, e: HTTPException):
    return PlainTextResponse(str(e.detail), status_code=e.status_code, headers=e.headers)


# ---- Edge API
@app.get("/health", response_class=PlainTextResponse)
def health():
    return "ok"


def extras(dev, code):
    """Pairing info added to every device reply: code, site, paired and the QR. The QR also goes to a paired Edge: the rider
    taps the checklist to see it again and upload the next route (the code is a fresh unused one, see Store.current_code)."""
    st = get_store()
    out = {"code": code}
    base = qrhex.public_url(os.environ.get("PUBLIC_URL"))
    if base:
        out["site"] = qrhex.site(base)
    paired = st.is_paired(dev)
    out["paired"] = paired
    if base:
        qr = qrhex.encode("%s/#%s" % (base, code))
        if qr:
            out["qr"] = qr
    return out


def device_reply(dev, routes, limit):
    code = get_store().current_code(dev)
    ex = extras(dev, code)
    items = fit_routes(routes, limit, extra=ex)
    return Response(dumps(dict({"v": 1, "routes": items}, **ex)), media_type="application/json")


@app.post("/v1/devices")
def create_device(request: Request):
    limit(request, "device", 10, 3600)
    try:
        token, dev = get_store().create_device()
    except store_mod.Full:
        raise HTTPException(503, "server is full")
    ex = extras(dev, get_store().current_code(dev))
    return Response(dumps(dict({"v": 1, "token": token}, **ex)), media_type="application/json")


@app.get("/v1/routes")
def routes(request: Request, limit: int = Query(8, ge=1, le=MAX_ROUTES)):
    st = get_store()
    dev = st.device_by_token(bearer(request))
    if dev is None:
        raise unauthorized()
    return device_reply(dev, st.routes(dev, limit), limit)


# ---- web
@app.get("/")
def home(request: Request, uploaded: int = 0):
    st = get_store()
    dev = st.session_device(request.cookies.get(SESSION_COOKIE))
    if dev is None:
        r = html(web.pair_page)
        if request.cookies.get(SESSION_COOKIE):
            r.delete_cookie(SESSION_COOKIE, path="/")
        return r
    return html(web.routes_page, routes=st.routes(dev), uploaded=bool(uploaded), own=st.device_codes(dev))


@app.get("/privacy")
def privacy():
    return html(web.privacy_page)


@app.get("/fonts/{name}")
def font(name: str):
    if name not in web.FONTS:   # a fixed set: the name from the URL is never used as a path
        raise HTTPException(404, "not found")
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts", name), "rb") as f:
        return Response(f.read(), media_type=web.FONTS[name], headers={"Cache-Control": "public, max-age=31536000, immutable"})


@app.post("/pair")
async def pair(request: Request):
    check_origin(request)
    try:
        limit(request, "pair", 10, 60)
        limit_global = app.state.limiter.allow("pair", "*", 300, 60)
    except HTTPException:
        return html(web.pair_page, 429, error="Too many attempts. Wait a minute and try again.")
    body = b""
    async for chunk in request.stream():
        body += chunk
        if len(body) > PAIR_BODY_MAX:
            raise HTTPException(413, "too large")
    code = (parse_qs(body.decode("utf-8", "replace")).get("code") or [""])[0]
    old = request.cookies.get(SESSION_COOKIE)
    status, cookie = get_store().pair(code, old) if limit_global else (store_mod.PAIR_NONE, None)
    if status == store_mod.PAIR_SAME:
        return RedirectResponse("/", status_code=303)   # this browser is connected to that Edge already
    if status == store_mod.PAIR_USED:
        return html(web.pair_page, 400, error=web.USED_MSG)
    if not cookie:
        return html(web.pair_page, 400, error=web.BAD_MSG)
    get_store().end_session(old)  # switching Edges: drop the old session
    r = RedirectResponse("/?connected=1", status_code=303)
    host = request.headers.get("host", "").rsplit(":", 1)[0]
    r.set_cookie(SESSION_COOKIE, cookie, max_age=store_mod.SESSION_TTL, httponly=True, samesite="strict", path="/",
                 secure=host not in ("localhost", "127.0.0.1", "[::1]"))
    return r


def parse_upload(data, name):
    """-> (route, surface job input or None). The parsed track lives only in this call; the job keeps ~1 point per 120 m."""
    with PARSE_SEM:
        try:
            pts = gpxprofile.parse_gpx(io.BytesIO(data))
            route = route_from_pts("", name, pts, int(time.time()))
        except Exception as e:  # bad XML, forbidden entities, bad numbers: never log file content
            raise ValueError(type(e).__name__)
        try:
            prep = surface.prepare(pts)
        except Exception:
            prep = None
        route["surface_status"] = "pending" if prep else "failed"
        return route, prep


@app.post("/routes")
async def upload(request: Request, name: str = Query("", max_length=300)):
    check_origin(request)
    dev = session_device(request)
    limit(request, "upload", 30, 3600)
    if int(request.headers.get("content-length") or 0) > MAX_BODY:
        raise HTTPException(413, "too large")
    buf = bytearray()
    async for chunk in request.stream():
        buf += chunk
        if len(buf) > MAX_BODY:
            raise HTTPException(413, "too large")
    if not buf:
        raise HTTPException(400, "empty file")
    try:
        route, prep = await run_in_threadpool(parse_upload, bytes(buf), clean_name(name))
    except ValueError:
        raise HTTPException(422, "That does not look like a GPX route with elevation data.")
    finally:
        del buf
    try:
        rid = await run_in_threadpool(get_store().add_route, dev, route)
    except store_mod.Full:
        raise HTTPException(409, "You already have %d routes. Delete one first." % store_mod.MAX_ROUTES_PER_DEVICE)
    if prep and not surface.enqueue(get_store(), rid, prep):   # the elevation profile never waits for the surface
        get_store().set_surface(rid, None, "failed")
    return Response(dumps({"id": rid}), media_type="application/json", status_code=201)


@app.post("/routes/{rid}/delete")
def delete_route(rid: str, request: Request):
    check_origin(request)
    get_store().delete_route(session_device(request), rid)
    return RedirectResponse("/", status_code=303)


@app.get("/delete-all")
def delete_all_page(request: Request):
    dev = get_store().session_device(request.cookies.get(SESSION_COOKIE))
    if dev is None:
        return RedirectResponse("/", status_code=303)
    return html(web.delete_page, n=len(get_store().routes(dev)))


@app.post("/delete-all")
def delete_all(request: Request):
    check_origin(request)
    get_store().delete_everything(session_device(request))
    r = RedirectResponse("/", status_code=303)
    r.delete_cookie(SESSION_COOKIE, path="/")
    return r


@app.post("/logout")
def logout(request: Request):
    check_origin(request)
    get_store().end_session(request.cookies.get(SESSION_COOKIE))
    r = RedirectResponse("/", status_code=303)
    r.delete_cookie(SESSION_COOKIE, path="/")
    return r
