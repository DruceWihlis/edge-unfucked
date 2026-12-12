import os
import random
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gpx2profile as g

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "testdata")


def build1(pts, **kw):
    """Algorithm tests run unscaled (ascent calibration factor 1.0)."""
    kw.setdefault("scale", 1.0)
    return g.build(pts, **kw)


def line_pts(km, ele_fn, noise=0.0, seed=0, spacing=25.0):
    """Straight north-going line of points every `spacing` m."""
    rnd = random.Random(seed)
    n = int(km * 1000 / spacing)
    return [(50.0 + i * spacing / 111195.0, 10.0, ele_fn(i * spacing) + rnd.gauss(0, noise)) for i in range(n + 1)]


class Elevation(unittest.TestCase):
    def test_roundtrip_and_shape(self):
        pts = line_pts(20, lambda s: 100 + s / 100.0)  # 100 m -> 300 m
        _, info = build1(pts)
        vals = g.decode_elevation(info["elevation"])
        self.assertEqual(len(vals), g.ELEV_POINTS + 1)
        self.assertLessEqual(abs(vals[0] - 100), 2)
        self.assertLessEqual(abs(vals[-1] - 300), 2)
        self.assertEqual(vals, sorted(vals))

    def test_negative_elevation(self):
        self.assertEqual(g.decode_elevation(g.encode_elevation([-50, 0, 3800])), [-50, 0, 3800])


class Encoding(unittest.TestCase):
    def test_roundtrip_incl_escape(self):
        vals = [0, 1, 62, 63, 64, 100, 4095, 5, 0]
        self.assertEqual(g.decode_deltas(g.encode_deltas(vals)), vals)

    def test_out_of_range(self):
        with self.assertRaises(ValueError):
            g.encode_deltas([4096])
        with self.assertRaises(ValueError):
            g.encode_deltas([-1])

    def test_ascii_only(self):
        s = g.encode_deltas(list(range(0, 300)))
        self.assertTrue(s.isascii() and ";" not in s)

    def test_profile_roundtrip(self):
        p = g.make_profile(1000, 200, [0, 10, 25.4, 25.4, 90, 100])
        length, step, cum = g.decode_profile(p)
        self.assertEqual((length, step, cum), (1000, 200, [0, 10, 25, 25, 90, 100]))


class Profile(unittest.TestCase):
    def test_flat(self):
        p, info = build1(line_pts(10, lambda x: 100.0))
        self.assertEqual(round(info["ascent_m"]), 0)
        self.assertEqual(g.decode_profile(p)[2][-1], 0)

    def test_single_climb(self):
        # +100 m over the middle 4 km of a 10 km route
        fn = lambda x: 100 + 100 * min(1, max(0, (x - 3000) / 4000))
        p, info = build1(line_pts(10, fn))
        self.assertAlmostEqual(info["ascent_m"], 100, delta=3)
        L, step, cum = g.decode_profile(p)
        self.assertAlmostEqual(L, 10000, delta=30)
        self.assertEqual(g.ascent_at((L, step, cum), 2500), 0)
        self.assertAlmostEqual(g.ascent_at((L, step, cum), 5000), 50, delta=3)
        self.assertAlmostEqual(g.ascent_at((L, step, cum), L), cum[-1])

    def test_noise_not_inflated(self):
        # flat route with +-2 m noise: naive summing would give hundreds of metres
        p, info = build1(line_pts(20, lambda x: 100.0, noise=2.0, seed=3))
        self.assertLess(info["ascent_m"], 100)  # naive sum would be ~1500 m

    def test_noisy_climb_close_to_truth(self):
        fn = lambda x: 100 + 300 * min(1, max(0, (x - 2000) / 8000))
        _, info = build1(line_pts(20, fn, noise=1.5, seed=5))
        self.assertAlmostEqual(info["ascent_m"], 300, delta=30)

    def test_step_autoincrease(self):
        p, info = build1(line_pts(60, lambda x: 100 + x / 100.0), step=100, max_len=150)
        self.assertLessEqual(len(p), 150)
        self.assertGreater(info["step"], 100)

    def test_last_partial_step(self):
        p = g.make_profile(450, 200, [0, 10, 20, 30])  # steps: 200, 200, 50
        t = g.decode_profile(p)
        self.assertAlmostEqual(g.ascent_at(t, 400), 20)
        self.assertAlmostEqual(g.ascent_at(t, 425), 25)
        self.assertAlmostEqual(g.ascent_at(t, 450), 30)
        self.assertAlmostEqual(g.ascent_at(t, 9999), 30)

    def test_rtept_fallback_and_errors(self):
        with tempfile.TemporaryDirectory() as d:
            f = os.path.join(d, "r.gpx")
            with open(f, "w") as fh:
                fh.write('<gpx xmlns="http://www.topografix.com/GPX/1/1"><rte>'
                         '<rtept lat="50" lon="10"><ele>100</ele></rtept>'
                         '<rtept lat="50.01" lon="10"><ele>130</ele></rtept></rte></gpx>')
            pts = g.parse_gpx(f)
            self.assertEqual(len(pts), 2)
            with open(f, "w") as fh:
                fh.write('<gpx><trk><trkseg><trkpt lat="50" lon="10"/><trkpt lat="50.1" lon="10"/></trkseg></trk></gpx>')
            with self.assertRaises(ValueError):
                build1(g.parse_gpx(f))

    def test_synthetic_file(self):
        p, info = build1(g.parse_gpx(os.path.join(DATA, "synthetic_40km.gpx")))
        self.assertAlmostEqual(info["length_m"], 40000, delta=100)
        self.assertAlmostEqual(info["ascent_m"], 549, delta=55)  # ~10% of the noise-free truth
        self.assertLessEqual(len(p), 2000)

    def test_default_scale_applied(self):
        pts = line_pts(10, lambda x: 100 + 100 * min(1, max(0, (x - 3000) / 4000)))
        _, raw = build1(pts)
        _, cal = g.build(pts)
        self.assertAlmostEqual(cal["ascent_m"], raw["ascent_m"] * g.ASCENT_SCALE, delta=0.5)


if __name__ == "__main__":
    unittest.main()
