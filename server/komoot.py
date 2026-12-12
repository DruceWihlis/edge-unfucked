"""Minimal client for Komoot's unofficial API (login, list planned tours, download GPX).

Endpoints (verified from open-source clients, not from official docs; see server/README.md):
  login   GET  https://api.komoot.de/v006/account/email/<email>/      Basic(email:password)
          -> {"username": <user id>, "password": <token>, ...}        (timschneeb/KomootGPX komootgpx/api.py)
  list    GET  https://api.komoot.de/v007/users/<id>/tours/?type=tour_planned&limit=..&page=..
          Basic(<user id>:<token>) -> {"_embedded": {"tours": [...]}, "_links": {"next": {"href"}}}
          (KomootGPX api.py; sort_field/sort_direction/status params as in the Elixir client at yellowduck.be)
  gpx     GET  https://api.komoot.de/v007/tours/<tour id>.gpx         (Knio/komoot-export, yellowduck.be client)
Credentials come only from the caller (env in main.py); they are never logged or put into exceptions.
"""
import calendar
import time
from urllib.parse import quote

import httpx

BASE = "https://api.komoot.de"
USER_AGENT = "edge-unfucked-server/1"


class KomootError(Exception):
    """Komoot call failed. The message never contains credentials."""


def parse_ts(s):
    """'2026-12-06T10:15:30.123+00:00' / '...Z' -> epoch seconds (int); 0 if unparsable."""
    if not s:
        return 0
    try:
        base = s[:19]
        t = calendar.timegm(time.strptime(base, "%Y-%m-%dT%H:%M:%S"))
        rest = s[19:]
        if rest.startswith("."):
            i = 1
            while i < len(rest) and rest[i].isdigit():
                i += 1
            rest = rest[i:]
        if len(rest) >= 6 and rest[0] in "+-" and rest[3] == ":":
            off = int(rest[1:3]) * 3600 + int(rest[4:6]) * 60
            t -= off if rest[0] == "+" else -off
        return t
    except ValueError:
        return 0


class KomootClient:
    def __init__(self, email, password, client=None, base=BASE):
        self._email, self._password = email, password
        self._base = base
        self._http = client or httpx.Client(timeout=20.0, headers={"User-Agent": USER_AGENT})
        self.user_id = None
        self._token = None

    def _get(self, url, auth, params=None):
        try:
            r = self._http.get(url, auth=auth, params=params)
        except httpx.HTTPError as e:
            raise KomootError("network error: %s" % type(e).__name__) from None
        if r.status_code != 200:
            raise KomootError("HTTP %d from %s" % (r.status_code, url.split("?")[0].replace(self.user_id or "\0", "<id>")))
        return r

    def login(self):
        if not self._email or not self._password:
            raise KomootError("KOMOOT_EMAIL / KOMOOT_PASSWORD not set")
        r = self._get("%s/v006/account/email/%s/" % (self._base, quote(self._email, safe="")),
                      (self._email, self._password))
        j = r.json()
        self.user_id, self._token = str(j["username"]), j["password"]

    def _authed_get(self, url, params=None):
        if not self._token:
            self.login()
        try:
            return self._get(url, (self.user_id, self._token), params)
        except KomootError as e:
            if "HTTP 401" not in str(e):
                raise
            self.login()  # token expired / changed: re-login once
            return self._get(url, (self.user_id, self._token), params)

    def list_planned(self, limit=8, max_pages=4):
        """Planned tours, newest first (by changed_at). Items: id, name, distance, elevation_up, changed_at (epoch)."""
        if not self._token:
            self.login()
        tours, page = [], 0
        url = "%s/v007/users/%s/tours/" % (self._base, self.user_id)
        params = {"type": "tour_planned", "sort_field": "date", "sort_direction": "desc",
                  "limit": max(limit, 20), "page": 0}
        while page < max_pages:
            params["page"] = page
            j = self._authed_get(url, params).json()
            for t in j.get("_embedded", {}).get("tours", []):
                if t.get("type", "tour_planned") != "tour_planned":
                    continue
                tours.append({"id": str(t["id"]), "name": t.get("name") or str(t["id"]),
                              "distance": t.get("distance"), "elevation_up": t.get("elevation_up"),
                              "changed_at": parse_ts(t.get("changed_at") or t.get("date"))})
            nxt = j.get("_links", {}).get("next", {}).get("href")
            page += 1
            if not nxt or len(tours) >= limit * 3:
                break
        tours.sort(key=lambda t: t["changed_at"], reverse=True)
        return tours[:limit]

    def download_gpx(self, tour_id):
        url = "%s/v007/tours/%s.gpx" % (self._base, quote(str(tour_id), safe=""))
        return self._authed_get(url).content
