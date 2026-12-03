# © 2026 Byleem Codex.
import io
import json
import os
import sys
import tempfile
import time
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

from generator import archetypes, export                      # noqa: E402
from generator.analysis import foot_slide                      # noqa: E402
from generator.anim import make_animator                       # noqa: E402
from generator.asset import build_asset                        # noqa: E402
from generator.camera import directions                        # noqa: E402
from generator.cli import main                                 # noqa: E402
from generator.pipeline import build_result                    # noqa: E402

ASSETS = ["humanoid", "pig", "dog", "cat", "tree", "chair", "item"]
ASSET_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets")


def png_bytes(arr):
    from PIL import Image
    b = io.BytesIO()
    Image.fromarray(np.ascontiguousarray(arr), "RGBA").save(b, format="PNG")
    return b.getvalue()


class TestPalette(unittest.TestCase):
    def test_closed_palette(self):
        for name in ASSETS:
            for view in ("side", "rpg34", "iso", "top"):
                res = build_result(name, view=view, ndirs=4, anims=["idle"], preset="icon" if name == "item" else "paradice")
                allowed = res.renderer.allowed_colors()
                for a in res.frames.values():
                    for ims in a.values():
                        for im in ims:
                            cols = {tuple(int(v) for v in p) for p in im.reshape(-1, 4)}
                            self.assertTrue(cols <= allowed, f"{name}/{view}: colores fuera de paleta {cols - allowed}")

    def test_outline_modes_closed(self):
        for mode in ("selective", "global", "none"):
            res = build_result("humanoid", ndirs=4, anims=["walk"], outline=mode)
            allowed = res.renderer.allowed_colors()
            for ims in res.frames["walk"].values():
                for im in ims:
                    self.assertTrue({tuple(int(v) for v in p) for p in im.reshape(-1, 4)} <= allowed)


class TestDeterminism(unittest.TestCase):
    def test_same_seed_same_bytes(self):
        a = build_result("humanoid", seed=7, preset="paradice", anims=["walk"], ndirs=4)
        b = build_result("humanoid", seed=7, preset="paradice", anims=["walk"], ndirs=4, jobs=2)
        self.assertEqual(png_bytes(export.anim_sheet(a, "walk")), png_bytes(export.anim_sheet(b, "walk")))
        c = build_result("humanoid", seed=8, preset="paradice", anims=["walk"], ndirs=4)
        self.assertNotEqual(png_bytes(export.anim_sheet(a, "walk")), png_bytes(export.anim_sheet(c, "walk")))

    def test_cli_files_identical(self):
        with tempfile.TemporaryDirectory() as d:
            for k in ("a", "b"):
                main(["render", "pig", "--seed", "3", "--anim", "idle", "--out", os.path.join(d, k), "--dirs", "4"])
            for fn in os.listdir(os.path.join(d, "a")):
                self.assertEqual(open(os.path.join(d, "a", fn), "rb").read(), open(os.path.join(d, "b", fn), "rb").read())


class TestFootPlanting(unittest.TestCase):
    def test_no_slide(self):
        for name in ("humanoid", "pig", "dog", "cat"):
            a = build_asset({"archetype": name})
            ppu = 32 * 0.78 / a.fit
            an = make_animator(a, 1 / ppu)
            for kind in ("walk", "run"):
                for leg, v in foot_slide(an, kind).items():
                    self.assertGreater(v["n_contact"], 3)
                    for k in ("ankle_dz", "ankle_dy", "toe_dz", "toe_dy"):
                        self.assertLess(v[k] * ppu, 1.0, f"{name} {kind} {leg} {k}={v[k] * ppu:.2f}px")

    def test_variants_no_slide(self):
        for i in range(6):
            p = archetypes.sample("humanoid", i)
            a = build_asset({"archetype": "humanoid", "params": p})
            ppu = 32 * 0.78 / a.fit
            an = make_animator(a, 1 / ppu)
            for kind in ("walk", "run"):
                for v in foot_slide(an, kind).values():
                    self.assertLess(max(v["ankle_dz"], v["ankle_dy"]) * ppu, 1.0)


class TestTransitions(unittest.TestCase):
    def test_walk_to_run_phase_sync(self):
        res = build_result("humanoid", preset="paradice", ndirs=4, anims=["all"])
        t = res.clips["walk_to_run"]
        walk, run = res.clips["walk"], res.clips["run"]
        self.assertEqual(t.kind, "transition")
        fs = t.meta["from_frame"]
        ph = t.meta["phases"]
        # la fase avanza monótonamente desde el frame de walk hasta 1.0 (= frame 0 de run)
        seq = [fs / walk.frames] + ph + [1.0]
        self.assertTrue(all(b > a for a, b in zip(seq, seq[1:])), seq)
        self.assertEqual(t.meta["to_frame"], 0)
        self.assertIn("walk_to_run", res.frames)
        # el pie izquierdo (fase 0) está adelante en el último frame de transición y en run[0]
        an = make_animator(res.asset, 1 / res.renderer.cfg.ppu)
        fk_t = an.skel.fk(t.poses()[-1])["foot_l"][1][2]
        fk_r = an.skel.fk(run.poses()[0])["foot_l"][1][2]
        fk_r_other = an.skel.fk(run.poses()[run.frames // 2])["foot_l"][1][2]
        self.assertGreater(fk_t, 0)
        self.assertGreater(fk_r, 0)
        self.assertLess(fk_r_other, 0)

    def test_exported_metadata(self):
        with tempfile.TemporaryDirectory() as d:
            main(["render", "humanoid", "--preset", "paradice", "--out", d, "--dirs", "8"])
            meta = json.load(open(os.path.join(d, "humanoid.json")))
            names = [t["name"] for t in meta["transitions"]]
            for n in ("walk_to_run", "run_to_walk", "idle_to_walk", "walk_to_idle"):
                self.assertIn(n, names)
                self.assertTrue(os.path.exists(os.path.join(d, f"humanoid_{n}.png")))
            self.assertEqual(len(meta["directions"]), 8)
            self.assertEqual([x["name"] for x in meta["directions"]],
                             ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"])
            self.assertTrue(any(e["name"] == "footstep" for e in meta["animations"]["walk"]["events"]))
            tres = open(os.path.join(d, "humanoid.tres")).read()
            self.assertIn('&"walk_down_right"', tres)
            self.assertIn('&"walk_to_run_up_left"', tres)


class TestAllClipsAllDirs(unittest.TestCase):
    def test_every_clip_every_direction(self):
        for name in ("humanoid", "pig"):
            res = build_result(name, preset="paradice", ndirs=8, anims=["all"], jobs=2)
            cfg = res.renderer.cfg
            self.assertEqual(len(res.dirs), 8)
            bottoms = []
            for cname, clip in res.clips.items():
                self.assertEqual(set(res.frames[cname]), {d for d, _ in res.dirs}, cname)
                for d, _ in res.dirs:
                    ims = res.frames[cname][d]
                    self.assertEqual(len(ims), clip.frames)
                    for im in ims:
                        self.assertEqual(im.shape, (cfg.size, cfg.size, 4))
                        solid = im[..., 3] == 255
                        self.assertGreater(solid.sum(), 20, f"{name}/{cname}/{d} vacío")
                        ys, xs = np.nonzero(solid)
                        # mismo pivote: el sprite rodea el ancla horizontal y sus pies quedan cerca de ella
                        self.assertLessEqual(xs.min(), cfg.anchor[0] + 1)
                        self.assertGreaterEqual(xs.max(), cfg.anchor[0] - 2)
                        bottoms.append(ys.max())
                        self.assertLessEqual(abs(ys.max() - cfg.anchor[1]), 6, f"{name}/{cname}/{d} fuera del pivote")
            self.assertLessEqual(max(bottoms) - min(bottoms), 6)

    def test_direction_facing(self):
        """'right' mira a la derecha de la pantalla, 'left' a la izquierda, 'down' al espectador."""
        from generator.camera import Camera
        for dn, az in directions(8):
            cam = Camera(az, 40.0, 20, 32, (16, 27), 4)
            fx = float(np.array([0, 0, 1.0]) @ cam.right)
            expect = {"right": 1, "down_right": 1, "up_right": 1, "left": -1, "down_left": -1, "up_left": -1}.get(dn, 0)
            if expect:
                self.assertEqual(np.sign(round(fx, 6)), expect, dn)
            else:
                self.assertAlmostEqual(fx, 0, places=6)
            fy = float(np.array([0, 0, 1.0]) @ cam.up)   # hacia abajo en pantalla = mirando al espectador
            if dn.startswith("down"):
                self.assertLess(fy, 0)
            if dn.startswith("up"):
                self.assertGreater(fy, 0)

    def test_mirror_option_default_off(self):
        a = build_result("humanoid", ndirs=8, anims=["idle"])
        self.assertFalse(a.mirrored)
        self.assertFalse(np.array_equal(a.frames["idle"]["right"][0], a.frames["idle"]["left"][0][:, ::-1]))
        m = build_result("humanoid", ndirs=8, anims=["idle"], mirror=True)
        self.assertTrue(np.array_equal(m.frames["idle"]["right"][0], m.frames["idle"]["left"][0][:, ::-1]))


class TestCli(unittest.TestCase):
    def test_all_assets_views_dirs(self):
        with tempfile.TemporaryDirectory() as d:
            for name in ASSETS:
                for view in ("side", "rpg34", "iso", "top"):
                    for nd in ("4", "8"):
                        out = os.path.join(d, f"{name}_{view}_{nd}")
                        rc = main(["render", name, "--view", view, "--dirs", nd, "--size", "32", "--anim", "idle",
                                   "--seed", "7", "--out", out, "--jobs", "1"])
                        self.assertEqual(rc, 0)
                        self.assertTrue(os.path.exists(os.path.join(out, f"{name}_sheet.png")))

    def test_json_assets_render(self):
        for fn in sorted(os.listdir(ASSET_DIR)):
            if fn.endswith(".json"):
                res = build_result(os.path.join(ASSET_DIR, fn), ndirs=4, anims=["idle"])
                self.assertGreater((res.frames["idle"]["down"][0][..., 3] > 0).sum(), 20)

    def test_numeric_pitch_and_n_dirs(self):
        res = build_result("chair", view="55", ndirs=12, anims=["idle"])
        self.assertEqual(len(res.dirs), 12)

    def test_variants(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(main(["variants", "humanoid", "--count", "4", "--seed", "1", "--out", d,
                                   "--anim", "idle", "--dirs", "4"]), 0)
            self.assertTrue(os.path.exists(os.path.join(d, "humanoid_variants.png")))
            log = json.load(open(os.path.join(d, "humanoid_variants.json")))
            self.assertEqual(len(log), 4)
            self.assertNotEqual(log[0]["params"], log[1]["params"])


class TestSchema(unittest.TestCase):
    ARCHS = ("humanoid", "pig", "dog", "cat", "tree", "item", "chair")

    def test_schema_fields_and_defaults(self):
        from generator import schema
        for a in self.ARCHS:
            sc = json.loads(schema.schema_json(a))
            self.assertTrue(sc)
            for p in sc:
                self.assertEqual(set(p), {"id", "label_es", "type", "min", "max", "step", "default", "options", "group"})
                self.assertIn(p["type"], ("float", "int", "bool", "enum"))
                if p["type"] in ("float", "int"):
                    self.assertLessEqual(p["min"], p["default"])
                    self.assertLessEqual(p["default"], p["max"])
                if p["type"] == "enum":
                    self.assertIn(p["default"], [o["id"] for o in p["options"]])

    def test_clamp_and_invalid(self):
        from generator import schema
        n = schema.normalize("humanoid", {"height": 99, "build": -5, "hat": "no_existe", "bogus": 1})
        sc = {p["id"]: p for p in json.loads(schema.schema_json("humanoid"))}
        self.assertEqual(n["height"], sc["height"]["max"])
        self.assertEqual(n["build"], sc["build"]["min"])
        self.assertEqual(n["hat"], sc["hat"]["default"])
        self.assertNotIn("bogus", n)

    def test_cli_schema_matches(self):
        from generator import schema
        for a in self.ARCHS:
            buf = io.StringIO()
            old, sys.stdout = sys.stdout, buf
            try:
                main(["schema", a])
            finally:
                sys.stdout = old
            self.assertEqual(json.loads(buf.getvalue()), json.loads(schema.schema_json(a)))

    def test_header_fresh(self):
        from generator.tools import gen_schema_header
        path = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                            "engine", "src", "schema_data.hpp")
        with open(path, encoding="utf-8") as f:
            self.assertEqual(f.read(), gen_schema_header.render())

    def test_params_change_render_and_determinism(self):
        a = build_result("humanoid", ndirs=1, anims=["idle"], extra_params={"belly": 1.0, "legs": 1.3})
        b = build_result("humanoid", ndirs=1, anims=["idle"], extra_params={"belly": 1.0, "legs": 1.3})
        c = build_result("humanoid", ndirs=1, anims=["idle"])
        fa, fb, fc = (next(iter(r.frames["idle"].values()))[0] for r in (a, b, c))
        self.assertEqual(png_bytes(fa), png_bytes(fb))
        self.assertNotEqual(png_bytes(fa), png_bytes(fc))

    def test_slide_with_extreme_params(self):
        from generator import schema
        for name in ("humanoid", "pig", "dog"):
            for p in json.loads(schema.schema_json(name)):
                if p["type"] != "float":
                    continue
                for v in (p["min"], p["max"]):
                    a = build_asset({"archetype": name, "params": {p["id"]: v}})
                    ppu = 32 * 0.78 / a.fit
                    an = make_animator(a, 1 / ppu)
                    for kind in ("walk", "run"):
                        for leg, r in foot_slide(an, kind).items():
                            self.assertLess(max(r["ankle_dz"], r["ankle_dy"]) * ppu, 1.0, f"{name} {p['id']}={v} {kind}")

    def test_stride_responds_to_params(self):
        def stride(params):
            a = build_asset({"archetype": "humanoid", "params": params})
            return make_animator(a, 1 / (32 * 0.78 / a.fit)).gaits["walk"].stride
        self.assertGreater(stride({"legs": 1.3}), stride({}))
        self.assertLess(stride({"belly": 1.0}), stride({}) * 1.0001)


class TestIcons(unittest.TestCase):
    KINDS = ("sword", "axe", "potion", "chest", "coin", "shield", "bow")

    def test_icon_fill_no_shadow(self):
        for k in self.KINDS:
            res = build_result("item", preset="icon", extra_params={"kind": k})
            self.assertEqual(len(res.dirs), 1)
            im = res.frames["idle"][res.dirs[0][0]][0]
            ys, xs = np.nonzero(im[..., 3] > 0)
            self.assertGreater(max(ys.max() - ys.min(), xs.max() - xs.min()) + 1, 32 * 0.7, k)
            self.assertLessEqual(ys.max() - ys.min() + 1, 32)
            self.assertTrue(((im[..., 3] == 0) | (im[..., 3] == 255)).all())

    def test_item_variants_differ_and_repeat(self):
        def sheet(seed):
            r = build_result("item", preset="icon", seed=seed, extra_params={"kind": "sword"})
            return png_bytes(r.frames["idle"][r.dirs[0][0]][0])
        self.assertEqual(sheet(3), sheet(3))
        self.assertNotEqual(sheet(3), sheet(4))


class TestPerformance(unittest.TestCase):
    def test_biped_sheet_under_20s(self):
        t = time.time()
        res = build_result("humanoid", ndirs=4, anims=["idle", "walk", "run"], jobs=1)
        export.combined_sheet(res)
        dt = time.time() - t
        print(f"\n[rendimiento] humanoide 4 dir x (idle+walk+run), 1 proceso: {dt:.2f}s")
        self.assertLess(dt, 20.0)


if __name__ == "__main__":
    unittest.main()
