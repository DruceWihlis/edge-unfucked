"""Edge Unfucked route server: pairing, GPX upload and route profiles for the Edge data field.

Owner path: API_TOKEN gets the Komoot routes of the env account. Everyone else: device tokens with their own uploads."""
import hmac
import io
import ipaddress
import json
import logging
import os
import secrets
import threading
import time
import unicodedata
import xml.etree.ElementTree as ET
from collections import defaultdict, deque
from urllib.parse import parse_qs, urlparse

from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.responses import HTMLResponse, PlainTextResponse, RedirectResponse, Response
from starlette.concurrency import run_in_threadpool

import gpxprofile
import qrhex
import store as store_mod
import web
from komoot import KomootClient, KomootError

log = logging.getLogger("edge-unfucked")
MAX_BODY = 5 * 1024 * 1024
MAX_RESPONSE = 4500        # bytes; Background.exit limit on the Edge is ~8 KB incl. serialization overhead
REFRESH_S = 60             # Komoot list refreshed at most once a minute (the Edge asks every 5 min)
MAX_ROUTES = 20


def make_route(rid, name, gpx_source, changed=0):
    """GPX (path or binary file object) -> route object. Raises ValueError on bad GPX."""
    profile, info = gpxprofile.build(gpxprofile.parse_gpx(gpx_source))
    return {"id": rid, "name": name, "len": int(round(info["length_m"])), "asc": int(round(info["ascent_m"])),
            "p": profile, "e": info["elevation"], "t": info["track"], "changed": int(changed)}


def dumps(obj):
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False)


def fit_routes(routes, limit, cap=MAX_RESPONSE, extra=None):
    """Newest first; keep at most `limit`, drop the oldest until the whole reply (plus `extra` keys) fits `cap` bytes."""
    routes = sorted(routes, key=lambda r: r["changed"], reverse=True)[:limit]
    while routes and len(dumps(dict({"v": 1, "routes": routes}, **(extra or {}))).encode()) > cap:
        routes.pop()
    return routes


class RouteService:
    def __init__(self, komoot, data_dir=None, refresh_s=REFRESH_S, clock=time.time):
        self.komoot, self.refresh_s, self.clock = komoot, refresh_s, clock
        self.cache = {}        # (tour id, changed_at) -> route
        self.listing = []      # last known list of tours (newest first)
        self.listed_at = 0.0
        self.lock = threading.Lock()
        self.path = os.path.join(data_dir, "profiles.json") if data_dir else None
        if self.path and os.path.exists(self.path):
            try:
                with open(self.path) as f:
                    for r in json.load(f):
                        if "t" in r:  # entries cached before the track existed are rebuilt
                            self.cache[(r["id"], r["changed"])] = r
            except (OSError, ValueError, KeyError):
                log.warning("ignoring unreadable cache file")

    def _save(self):
        if not self.path:
            return
        try:
            os.makedirs(os.path.dirname(self.path), exist_ok=True)
            tmp = self.path + ".tmp"
            with open(tmp, "w") as f:
                json.dump(sorted(self.cache.values(), key=lambda r: r["changed"], reverse=True)[:MAX_ROUTES], f)
            os.replace(tmp, self.path)
        except OSError:
            log.warning("cannot write cache file")

    def routes(self, limit):
        if self.komoot is None:
            raise HTTPException(503, "Komoot credentials not configured")
        with self.lock:
            if self.clock() - self.listed_at >= self.refresh_s or len(self.listing) < limit:
                self._refresh(max(limit, 1))
            out = []
            for t in self.listing[:limit]:
                r = self.cache.get((t["id"], t["changed_at"]))
                if r:
                    out.append(r)
            return fit_routes(out, limit)

    def _refresh(self, limit):
        try:
            tours = self.komoot.list_planned(limit)
        except KomootError as e:
            if not self.listing:
                raise HTTPException(502, "Komoot: %s" % e)
            log.warning("Komoot list failed (%s), serving stale data", e)
            self.listed_at = self.clock() - self.refresh_s + 60  # retry in a minute
            return
        self.listing, self.listed_at = tours, self.clock()
        changed = False
        for t in tours:
            key = (t["id"], t["changed_at"])
            if key in self.cache:
                continue
            try:
                self.cache[key] = make_route(t["id"], t["name"], io.BytesIO(self.komoot.download_gpx(t["id"])),
                                             t["changed_at"])
                changed = True
            except (KomootError, ValueError, ET.ParseError) as e:
                log.warning("tour %s skipped: %s", t["id"], e)
        live = {(t["id"], t["changed_at"]) for t in tours}
        for k in [k for k in self.cache if k not in live and len(self.cache) > MAX_ROUTES]:
            del self.cache[k]
        if changed:
            self._save()


def build_service():
    email, pw = os.environ.get("KOMOOT_EMAIL"), os.environ.get("KOMOOT_PASSWORD")
    komoot = KomootClient(email, pw) if email and pw else None
    return RouteService(komoot, os.environ.get("DATA_DIR") or None)


app = FastAPI(title="Edge Unfucked route server", docs_url=None, redoc_url=None, openapi_url=None)
app.state.service = None


def get_service():
    if app.state.service is None:
        app.state.service = build_service()
    return app.state.service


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


def is_owner(token):
    owner = os.environ.get("API_TOKEN", "")
    return bool(owner and token and hmac.compare_digest(token.encode(), owner.encode()))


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
        "default-src 'none'; style-src 'nonce-%s'; script-src 'nonce-%s'; connect-src 'self'; form-action 'self'; "
        "base-uri 'none'; frame-ancestors 'none'" % (nonce, nonce))
    return r


@app.middleware("http")
async def security_headers(request: Request, call_next):
    r = await call_next(request)
    r.headers.setdefault("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
    r.headers["Cache-Control"] = "no-store"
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
    """Pairing info added to every device reply: code, site, paired and (only while unpaired) the QR."""
    st = get_store()
    out = {"code": code}
    base = qrhex.public_url(os.environ.get("PUBLIC_URL"))
    if base:
        out["site"] = qrhex.site(base)
    paired = st.is_paired(dev)
    out["paired"] = paired
    if base and not paired:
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
    token = bearer(request)
    if is_owner(token):  # owner: Komoot account from the environment, as before, no code, always "paired"
        items = fit_routes(get_service().routes(limit), limit, extra={"paired": True})
        return Response(dumps({"v": 1, "routes": items, "paired": True}), media_type="application/json")
    st = get_store()
    dev = st.device_by_token(token)
    if dev is None:
        raise unauthorized()
    return device_reply(dev, st.routes(dev, limit), limit)


# ---- web
@app.get("/")
def home(request: Request, connected: int = 0, uploaded: int = 0):
    st = get_store()
    dev = st.session_device(request.cookies.get(SESSION_COOKIE))
    if dev is None:
        r = html(web.pair_page)
        if request.cookies.get(SESSION_COOKIE):
            r.delete_cookie(SESSION_COOKIE, path="/")
        return r
    return html(web.routes_page, routes=st.routes(dev), connected=bool(connected), uploaded=bool(uploaded))


@app.get("/privacy")
def privacy():
    return html(web.privacy_page)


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
    cookie = get_store().pair(code) if limit_global else None
    if cookie:
        get_store().end_session(request.cookies.get(SESSION_COOKIE))  # switching Edges: drop the old session
    if not cookie:
        return html(web.pair_page, 400, error="That code is not valid or has expired. Check your Edge for a current one.")
    r = RedirectResponse("/?connected=1", status_code=303)
    host = request.headers.get("host", "").rsplit(":", 1)[0]
    r.set_cookie(SESSION_COOKIE, cookie, max_age=store_mod.SESSION_TTL, httponly=True, samesite="strict", path="/",
                 secure=host not in ("localhost", "127.0.0.1", "[::1]"))
    return r


def parse_upload(data, name):
    with PARSE_SEM:
        try:
            return make_route("", name, io.BytesIO(data), int(time.time()))
        except Exception as e:  # bad XML, forbidden entities, bad numbers: never log file content
            raise ValueError(type(e).__name__)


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
        route = await run_in_threadpool(parse_upload, bytes(buf), clean_name(name))
    except ValueError:
        raise HTTPException(422, "That does not look like a GPX route with elevation data.")
    finally:
        del buf
    try:
        rid = await run_in_threadpool(get_store().add_route, dev, route)
    except store_mod.Full:
        raise HTTPException(409, "You already have %d routes. Delete one first." % store_mod.MAX_ROUTES_PER_DEVICE)
    return Response(dumps({"id": rid}), media_type="application/json", status_code=201)


@app.post("/routes/{rid}/delete")
def delete_route(rid: str, request: Request):
    check_origin(request)
    get_store().delete_route(session_device(request), rid)
    return RedirectResponse("/", status_code=303)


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
