"""Pairing QR for the Edge: "<n>;<hex rows>" (n x n modules, black = 1, no quiet zone).

Each row is ceil(n/4) hex digits, MSB first, the n module bits right-aligned (padding zeros on the left).
Rows are joined without a separator. Content is PUBLIC_URL/#CODE in byte mode; EC level M if the symbol stays
<= MAX_MODULES, else L; None if even L does not fit."""
from functools import lru_cache
from urllib.parse import urlparse

import segno

MAX_MODULES = 37


@lru_cache(maxsize=256)
def encode(content):
    for level in ("M", "L"):
        qr = segno.make(content, mode="byte", error=level, micro=False, boost_error=False)
        if qr.symbol_size(border=0)[0] <= MAX_MODULES:
            n = qr.symbol_size(border=0)[0]
            w = (n + 3) // 4
            rows = ["%0*x" % (w, int("".join("1" if b else "0" for b in row), 2)) for row in qr.matrix]
            return "%d;%s" % (n, "".join(rows))
    return None


def decode(s):
    """Inverse of encode(): list of rows, each a string of '0'/'1' (for tests and tools)."""
    n, hexrows = s.split(";", 1)
    n = int(n)
    w = (n + 3) // 4
    assert len(hexrows) == n * w
    return [bin(int(hexrows[i * w:(i + 1) * w], 16))[2:].zfill(w * 4)[-n:] for i in range(n)]


def public_url(raw):
    """Normalised PUBLIC_URL (scheme://host[:port], no path) or None if unset/invalid."""
    u = urlparse((raw or "").strip())
    if u.scheme not in ("http", "https") or not u.hostname or u.username or u.password:
        return None
    return "%s://%s" % (u.scheme, u.netloc)


def site(url):
    """Host without scheme and a leading www."""
    h = urlparse(url).netloc
    return h[4:] if h.startswith("www.") else h
