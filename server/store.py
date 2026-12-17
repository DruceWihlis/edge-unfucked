"""SQLite store for devices, pairing codes, browser sessions and uploaded routes (stdlib only).

Every route query is scoped by device_id; nothing here can read another device's rows by id alone.
Secrets (device token, session cookie) are stored only as SHA-256 hashes.
"""
import hashlib
import json
import os
import secrets
import sqlite3
import time
from contextlib import contextmanager

CODE_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
CODE_TTL = 24 * 3600
SESSION_TTL = 30 * 24 * 3600
ROUTE_TTL = 30 * 24 * 3600
DEVICE_TTL = 90 * 24 * 3600
MAX_ROUTES_PER_DEVICE = 20
MAX_DEVICES = 10000
ROUTE_EXTRA = ("hi", "lo")      # nullable route columns, added to existing databases at start
ROUTE_TEXT = ("surface", "surface_status", "climbs")   # nullable TEXT columns: surface string, pending / ok / failed, climbs string `c`
PENDING_TIMEOUT = 600           # s: a route still `pending` after this is reported as `failed`
CODE_EXTRA = ("used",)          # nullable code column: epoch s of the pairing that used the code (kept until it expires)
PAIR_OK, PAIR_SAME, PAIR_USED, PAIR_NONE = "ok", "same", "used", "none"   # results of Store.pair

SCHEMA = """
CREATE TABLE IF NOT EXISTS devices(id INTEGER PRIMARY KEY, token_hash TEXT NOT NULL UNIQUE,
  created INTEGER NOT NULL, last_seen INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS codes(code TEXT PRIMARY KEY, device_id INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  expires INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS codes_device ON codes(device_id);
CREATE TABLE IF NOT EXISTS sessions(hash TEXT PRIMARY KEY, device_id INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  expires INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS sessions_device ON sessions(device_id);
CREATE TABLE IF NOT EXISTS routes(id TEXT PRIMARY KEY, device_id INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  name TEXT NOT NULL, len INTEGER NOT NULL, asc INTEGER NOT NULL, p TEXT NOT NULL, e TEXT NOT NULL, t TEXT NOT NULL,
  created INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS routes_device ON routes(device_id, created);
"""


def sha(s):
    return hashlib.sha256(s.encode()).hexdigest()


class Full(Exception):
    """Route or device limit reached."""


class Store:
    def __init__(self, data_dir, clock=time.time):
        os.makedirs(data_dir, exist_ok=True)
        self.path = os.path.join(data_dir, "app.db")
        self.clock = clock
        self.last_cleanup = 0.0
        with self._db() as db:
            db.execute("PRAGMA journal_mode=WAL")
            db.executescript(SCHEMA)
            self._migrate(db)
        try:
            os.chmod(self.path, 0o600)
        except OSError:
            pass
        self.cleanup()

    @staticmethod
    def _migrate(db):
        """Additive and idempotent: columns added after the first release (routes.hi / lo: exact highest / lowest point,
        whole metres; codes.used: when the code was used; NULL for rows stored before). No row is changed or dropped."""
        for table, cols in (("routes", ROUTE_EXTRA + ROUTE_TEXT), ("codes", CODE_EXTRA)):
            have = {r["name"] for r in db.execute("PRAGMA table_info(%s)" % table)}
            for col in cols:
                if col not in have:
                    db.execute("ALTER TABLE %s ADD COLUMN %s %s" % (table, col, "TEXT" if col in ROUTE_TEXT else "INTEGER"))

    @contextmanager
    def _db(self):
        db = sqlite3.connect(self.path, timeout=10, isolation_level=None)
        db.row_factory = sqlite3.Row
        db.execute("PRAGMA foreign_keys=ON")
        try:
            yield db
        finally:
            db.close()

    @contextmanager
    def _tx(self):
        with self._db() as db:
            db.execute("BEGIN IMMEDIATE")
            try:
                yield db
            except BaseException:
                db.execute("ROLLBACK")
                raise
            db.execute("COMMIT")

    def now(self):
        return int(self.clock())

    def cleanup(self, force=False):
        """Expired codes/sessions, routes older than 30 days, devices unseen for 90 days. At most once a minute."""
        n = self.clock()
        if not force and n - self.last_cleanup < 60:
            return
        self.last_cleanup = n
        n = int(n)
        with self._tx() as db:
            db.execute("DELETE FROM codes WHERE expires<=?", (n,))
            db.execute("DELETE FROM sessions WHERE expires<=?", (n,))
            db.execute("DELETE FROM routes WHERE created<=?", (n - ROUTE_TTL,))
            db.execute("DELETE FROM devices WHERE last_seen<=?", (n - DEVICE_TTL,))

    # ---- devices and codes
    def _new_code(self, db, device_id):
        n = self.now()
        db.execute("DELETE FROM codes WHERE expires<=?", (n,))
        while True:
            code = "".join(secrets.choice(CODE_ALPHABET) for _ in range(6))
            try:
                db.execute("INSERT INTO codes(code,device_id,expires) VALUES(?,?,?)", (code, device_id, n + CODE_TTL))
                return code
            except sqlite3.IntegrityError:
                continue

    def create_device(self):
        token = secrets.token_urlsafe(24)
        n = self.now()
        with self._tx() as db:
            if db.execute("SELECT COUNT(*) FROM devices").fetchone()[0] >= MAX_DEVICES:
                raise Full("device limit")
            cur = db.execute("INSERT INTO devices(token_hash,created,last_seen) VALUES(?,?,?)", (sha(token), n, n))
            self._new_code(db, cur.lastrowid)
        return token, cur.lastrowid

    def device_by_token(self, token):
        """Device id for a device token (and refresh last_seen), else None."""
        if not token:
            return None
        n = self.now()
        with self._db() as db:
            row = db.execute("SELECT id FROM devices WHERE token_hash=?", (sha(token),)).fetchone()
            if row:
                db.execute("UPDATE devices SET last_seen=? WHERE id=?", (n, row["id"]))
            return row["id"] if row else None

    def is_paired(self, device_id):
        """A live browser session or at least one route exists."""
        with self._db() as db:
            return bool(db.execute("SELECT 1 FROM sessions WHERE device_id=? AND expires>? UNION ALL "
                                   "SELECT 1 FROM routes WHERE device_id=? LIMIT 1", (device_id, self.now(), device_id)).fetchone())

    def current_code(self, device_id):
        """The device's valid unused code (stable between calls); a new one when none is left."""
        n = self.now()
        with self._tx() as db:
            row = db.execute("SELECT code FROM codes WHERE device_id=? AND expires>? AND used IS NULL "
                             "ORDER BY expires DESC LIMIT 1",
                             (device_id, n)).fetchone()
            return row["code"] if row else self._new_code(db, device_id)

    def device_codes(self, device_id):
        """Codes of the device that are still remembered (valid or used, not expired): the routes page hides its "switch
        Edge" note for them. Only handed to a browser that has a session for this device."""
        with self._db() as db:
            return [r["code"] for r in db.execute("SELECT code FROM codes WHERE device_id=? AND expires>?",
                                                  (device_id, self.now()))]

    def pair(self, code, cookie=None):
        """Use a code (single use) and open a browser session. Returns (status, cookie): PAIR_OK with the new cookie;
        PAIR_SAME for a used code of the device this browser (cookie) already has a session for, PAIR_USED for any other
        used code, PAIR_NONE for an unknown or expired one (no cookie). A used code is remembered until it expires."""
        code = (code or "").strip().upper()
        if len(code) != 6 or any(c not in CODE_ALPHABET for c in code):
            return PAIR_NONE, None
        n = self.now()
        with self._tx() as db:
            row = db.execute("SELECT device_id,used FROM codes WHERE code=? AND expires>?", (code, n)).fetchone()
            mine = db.execute("SELECT device_id FROM sessions WHERE hash=? AND expires>?", (sha(cookie or ""), n)).fetchone()
            if not row:
                return PAIR_NONE, None
            if row["used"] is not None:
                return (PAIR_SAME if mine and mine["device_id"] == row["device_id"] else PAIR_USED), None
            db.execute("UPDATE codes SET used=? WHERE code=?", (n, code))
            new = secrets.token_urlsafe(32)
            db.execute("INSERT INTO sessions(hash,device_id,expires) VALUES(?,?,?)", (sha(new), row["device_id"], n + SESSION_TTL))
            db.execute("UPDATE devices SET last_seen=? WHERE id=?", (n, row["device_id"]))
            return PAIR_OK, new

    def session_device(self, cookie):
        if not cookie:
            return None
        with self._db() as db:
            row = db.execute("SELECT device_id FROM sessions WHERE hash=? AND expires>?",
                             (sha(cookie), self.now())).fetchone()
            return row["device_id"] if row else None

    def end_session(self, cookie):
        with self._db() as db:
            db.execute("DELETE FROM sessions WHERE hash=?", (sha(cookie or ""),))

    # ---- routes (always scoped to one device)
    def add_route(self, device_id, route):
        rid = secrets.token_hex(8)
        with self._tx() as db:
            if db.execute("SELECT COUNT(*) FROM routes WHERE device_id=?", (device_id,)).fetchone()[0] >= MAX_ROUTES_PER_DEVICE:
                raise Full("route limit")
            db.execute("INSERT INTO routes(id,device_id,name,len,asc,p,e,t,created,hi,lo,surface_status,climbs) "
                       "VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)",
                       (rid, device_id, route["name"], route["len"], route["asc"], route["p"], route["e"], route["t"],
                        route["changed"], route.get("hi"), route.get("lo"), route.get("surface_status"), route.get("c")))
        return rid

    def set_surface(self, rid, surface, status):
        """Result of the background surface task (a route deleted meanwhile is simply not found)."""
        with self._db() as db:
            db.execute("UPDATE routes SET surface=?, surface_status=? WHERE id=?",
                       (surface if status == "ok" else None, status, rid))

    def routes(self, device_id, limit=MAX_ROUTES_PER_DEVICE, status=False):
        """Newest first, in the API shape used by the Edge: `s` (surface string) only when its status is ok, `sp`=1 while it is pending. With `status`
        also `surface_status` (the web page): NULL for routes stored before the feature, `pending` older than
        PENDING_TIMEOUT counts as `failed` (the task died with a restart)."""
        with self._db() as db:
            rows = db.execute("SELECT id,name,len,asc,p,e,t,created,hi,lo,surface,surface_status,climbs FROM routes WHERE device_id=? "
                              "ORDER BY created DESC, rowid DESC LIMIT ?", (device_id, limit)).fetchall()
        out = []
        for r in rows:
            d = dict({"id": r["id"], "name": r["name"], "len": r["len"], "asc": r["asc"], "p": r["p"], "e": r["e"],
                      "t": r["t"], "changed": r["created"]}, **{c: r[c] for c in ROUTE_EXTRA if r[c] is not None})
            if r["climbs"]:
                d["c"] = r["climbs"]   # absent for routes stored before the feature (the GPX is not kept)
            ss = r["surface_status"]
            if ss == "pending" and self.now() - r["created"] > PENDING_TIMEOUT:
                ss = "failed"
            if ss == "ok" and r["surface"]:
                d["s"] = r["surface"]
            elif ss == "pending":
                d["sp"] = 1   # the surface is still being computed: the Edge keeps polling until `s` arrives
            if status and ss:
                d["surface_status"] = ss
            out.append(d)
        return out

    def delete_route(self, device_id, rid):
        with self._db() as db:
            return db.execute("DELETE FROM routes WHERE id=? AND device_id=?", (rid, device_id)).rowcount

    def delete_everything(self, device_id):
        """All routes, browser sessions and codes of the device. The device row (token hash + timestamps) stays, so the
        Edge keeps working and gets a fresh pairing code."""
        with self._tx() as db:
            for t in ("routes", "sessions", "codes"):
                db.execute("DELETE FROM %s WHERE device_id=?" % t, (device_id,))


def dumps(obj):
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False)
