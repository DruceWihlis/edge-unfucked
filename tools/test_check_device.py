import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_device as c

UID_A = bytes(range(1, 17))
UID_B = bytes(range(101, 117))


def vint(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        out.append(b | (0x80 if n else 0))
        if not n:
            return bytes(out)


def ld(num, payload):
    return vint(num << 3 | 2) + vint(len(payload)) + payload


def entry(uid, title, fname, size):
    body = ld(1, uid) + vint(2 << 3) + vint(4) + ld(3, title.encode()) + ld(6, fname.encode()) + vint(7 << 3) + vint(size)
    return ld(3, body)


class CheckDevice(unittest.TestCase):
    def test_parse_apps(self):
        data = ld(3, b"") + entry(UID_A, "App A", "A", 221340) + entry(UID_B, "App B", "B", 5)
        apps = c.parse_apps(data)
        self.assertEqual(apps[UID_A.hex()], {"title": "App A", "file": "A", "size": 221340})
        self.assertEqual(apps[UID_B.hex()]["size"], 5)

    def test_wrapped_in_a_container(self):
        data = ld(1, entry(UID_A, "App A", "A", 70000))
        self.assertEqual(c.parse_apps(data)[UID_A.hex()]["size"], 70000)

    def test_malformed_input_never_raises(self):
        good = entry(UID_A, "App A", "A", 300)
        for data in (b"", b"\x00", b"\xff" * 20, good[:-1], good[:5], b"\x1a\xff\xff\xff\xff\x0f", b"\x08" + b"\x80" * 12,
                     good + b"\x1a\x05abc"):
            c.parse_apps(data)  # must not raise
        self.assertEqual(c.parse_apps(b""), {})

    def test_entry_without_size(self):
        body = ld(1, UID_A) + ld(3, b"App A")
        self.assertIsNone(c.parse_apps(ld(3, body))[UID_A.hex()]["size"])

    def test_report(self):
        ids = {"route": UID_A.hex(), "heart": UID_B.hex(), "daylight": "ff" * 16}
        apps = {UID_A.hex(): {"title": "R", "file": "R", "size": 221340}, UID_B.hex(): {"title": "H", "file": "H", "size": 59676}}
        builds = [("bin/EdgeUnfucked-Route.prg", 229948), ("release/EdgeUnfucked-Heart.prg", 59676),
                  ("release/EdgeUnfucked-Route.prg", 98268)]
        lines = c.report(apps, ids, builds)
        self.assertIn("OLD / unknown build", lines[0])
        self.assertIn("= release/EdgeUnfucked-Heart.prg", lines[1])
        self.assertIn("not installed", lines[2])

    def test_main_on_a_file(self):
        with tempfile.TemporaryDirectory() as d:
            p = os.path.join(d, "OUT.BIN")
            with open(p, "wb") as f:
                f.write(entry(UID_A, "App A", "A", 10))
            self.assertEqual(c.main([p, "--root", d]), 0)
            with open(p, "wb") as f:
                f.write(b"\xff\xff")
            self.assertEqual(c.main([p, "--root", d]), 1)
            self.assertEqual(c.main([os.path.join(d, "missing"), "--root", d]), 1)


if __name__ == "__main__":
    unittest.main()
