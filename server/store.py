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
        try:
            os.chmod(self.path, 0o600)
        except OSError:
            pass
        self.cleanup()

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
        """The device's valid code (stable between calls); a new one when none is left."""
        n = self.now()
        with self._tx() as db:
            row = db.execute("SELECT code FROM codes WHERE device_id=? AND expires>? ORDER BY expires DESC LIMIT 1",
                             (device_id, n)).fetchone()
            return row["code"] if row else self._new_code(db, device_id)

    def pair(self, code):
        """Consume a code (single use) and open a browser session. Returns the cookie value or None."""
        code = (code or "").strip().upper()
        if len(code) != 6 or any(c not in CODE_ALPHABET for c in code):
            return None
        n = self.now()
        with self._tx() as db:
            row = db.execute("SELECT device_id FROM codes WHERE code=? AND expires>?", (code, n)).fetchone()
            if not row:
                return None
            db.execute("DELETE FROM codes WHERE code=?", (code,))
            cookie = secrets.token_urlsafe(32)
            db.execute("INSERT INTO sessions(hash,device_id,expires) VALUES(?,?,?)",
                       (sha(cookie), row["device_id"], n + SESSION_TTL))
            db.execute("UPDATE devices SET last_seen=? WHERE id=?", (n, row["device_id"]))
            return cookie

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
            db.execute("INSERT INTO routes(id,device_id,name,len,asc,p,e,t,created) VALUES(?,?,?,?,?,?,?,?,?)",
                       (rid, device_id, route["name"], route["len"], route["asc"], route["p"], route["e"], route["t"],
                        route["changed"]))
        return rid

    def routes(self, device_id, limit=MAX_ROUTES_PER_DEVICE):
        """Newest first, in the API shape used by the Edge."""
        with self._db() as db:
            rows = db.execute("SELECT id,name,len,asc,p,e,t,created FROM routes WHERE device_id=? "
                              "ORDER BY created DESC, rowid DESC LIMIT ?", (device_id, limit)).fetchall()
        return [{"id": r["id"], "name": r["name"], "len": r["len"], "asc": r["asc"], "p": r["p"], "e": r["e"],
                 "t": r["t"], "changed": r["created"]} for r in rows]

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
