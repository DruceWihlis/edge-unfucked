import pytest

import surface


@pytest.fixture(autouse=True)
def no_public_services(monkeypatch):
    """No test may reach the public Valhalla / Overpass instances: every request fails fast unless a test replaces _send."""
    calls = []

    def blocked(url, body, content_type, timeout):
        calls.append(url)
        raise OSError("network blocked in tests")

    monkeypatch.setattr(surface, "_send", blocked)
    monkeypatch.setattr(surface, "_sleep", lambda s: None)
    monkeypatch.setattr(surface, "MIN_INTERVAL", 0)
    yield calls
    surface.wait_idle()


@pytest.fixture(autouse=True)
def fast_sqlite(monkeypatch):
    """No fsync in tests: the database lives in a temp dir, and WAL + synchronous=FULL made most of the run time."""
    import sqlite3
    real = sqlite3.connect

    def connect(*a, **kw):
        db = real(*a, **kw)
        db.execute("PRAGMA synchronous=OFF")
        return db

    monkeypatch.setattr(sqlite3, "connect", connect)
