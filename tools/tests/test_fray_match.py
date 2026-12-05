"""Frankie frames in SSF2 have to match the Fraymakers placement.

Fraymakers puts each image's top-left at the symbol x, y. Scale happens from
that corner, and rotation spins around it. SSF2's character origin points the
other way, so the finished picture is flipped once. The parts stay together.

This checks two things:
- FrayBody.as still places parts that way.
- Those frames keep the face on the body, the jab fist on the body, and the
  idle feet on the ground.
"""

import io
import json
import math
import unittest
import zipfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / "Build" / "expansions" / "character" / "Frankie" / "src" / "scripts" / "_pack" / "Frankie.bin"
BODY = next(ROOT.glob("patches/vanilla/*/added/com/mcleodgaming/ssf2/FrayReader/FrayBody.as"))


def load_pack():
    z = zipfile.ZipFile(PACK)
    ent = json.loads(z.read("entities/character.entity"))
    images = {}
    for name in z.namelist():
        if name.endswith(".meta"):
            meta = json.loads(z.read(name))
            if meta.get("guid"):
                images[meta["guid"]] = name[:-5]
    return z, ent, images


def frame_at(frames, layer, tick):
    at = 0
    last = None
    for kid in layer["keyframes"]:
        fr = frames[kid]
        ln = int(fr.get("length") or 1)
        if tick < at + ln:
            return fr
        at += ln
        last = fr
    return last


def parts_at(ent, images, name, tick):
    layers = {layer["$id"]: layer for layer in ent["layers"]}
    frames = {frame["$id"]: frame for frame in ent["keyframes"]}
    symbols = {symbol["$id"]: symbol for symbol in ent["symbols"]}
    anim = next(item for item in ent["animations"] if item["name"] == name)
    out = []
    for lid in anim["layers"]:
        layer = layers[lid]
        if layer.get("type") != "IMAGE" or layer.get("hidden"):
            continue
        frame = frame_at(frames, layer, tick)
        if not frame or not frame.get("symbol"):
            continue
        symbol = symbols.get(frame["symbol"])
        path = images.get(symbol.get("imageAsset")) if symbol else None
        if path:
            out.append((symbol, path))
    return out


def place(u, v, symbol):
    """Same placement FrayBody.as uses, and the same one Fraymakers uses."""
    x = float(symbol["x"])
    y = float(symbol["y"])
    sx = float(symbol["scaleX"]) if symbol.get("scaleX") is not None else 1
    sy = float(symbol["scaleY"]) if symbol.get("scaleY") is not None else 1
    rot = math.radians(float(symbol.get("rotation") or 0))
    lx = u * sx
    ly = v * sy
    c = math.cos(rot)
    s = math.sin(rot)
    return x + lx * c - ly * s, y + lx * s + ly * c


def opaque_points(image, step=2):
    src = image.load()
    w, h = image.size
    pts = []
    for v in range(0, h, step):
        for u in range(0, w, step):
            if src[u, v][3] >= 20:
                pts.append((u, v))
    return pts


def cover(face, body, pad=3):
    near = set()
    for x, y in body:
        for dx in range(-pad, pad + 1, pad):
            for dy in range(-pad, pad + 1, pad):
                near.add((x + dx, y + dy))
    if not face:
        return 0
    return sum(1 for p in face if p in near) / len(face)


def anim_length(ent, name):
    layers = {layer["$id"]: layer for layer in ent["layers"]}
    frames = {frame["$id"]: frame for frame in ent["keyframes"]}
    anim = next(item for item in ent["animations"] if item["name"] == name)
    best = 0
    for lid in anim["layers"]:
        layer = layers[lid]
        if layer.get("type") != "IMAGE" or layer.get("hidden"):
            continue
        total = 0
        for kid in layer["keyframes"]:
            total += int(frames[kid].get("length") or 1)
        best = max(best, total)
    return best or 1


def collision_at(ent, name, tick):
    layers = {layer["$id"]: layer for layer in ent["layers"]}
    frames = {frame["$id"]: frame for frame in ent["keyframes"]}
    symbols = {symbol["$id"]: symbol for symbol in ent["symbols"]}
    anim = next(item for item in ent["animations"] if item["name"] == name)
    out = []
    for lid in anim["layers"]:
        layer = layers[lid]
        if layer.get("type") != "COLLISION_BOX" or layer.get("hidden"):
            continue
        frame = frame_at(frames, layer, tick)
        if not frame or not frame.get("symbol"):
            continue
        symbol = symbols.get(frame["symbol"])
        meta = (layer.get("pluginMetadata") or {}).get("com.fraymakers.FraymakersMetadata") or {}
        kind = meta.get("collisionBoxType")
        if kind == "HURT_BOX":
            kind = "hitBox"
        elif kind == "HIT_BOX":
            kind = "attackBox"
        elif kind == "GRAB_BOX":
            kind = "grabBox"
        else:
            continue
        if not symbol:
            continue
        out.append({
            "name": kind,
            "x": float(symbol["x"]),
            "y": float(symbol["y"]),
            "w": float(symbol["scaleX"]),
            "h": float(symbol["scaleY"]),
        })
    return out


def shown_box(box):
    """Same flip as the art parent: the box stays on the visible body."""
    return box["x"], -(box["y"] + box["h"]), box["w"], box["h"]


def jab_at(ent, tick):
    names = ["jab1", "jab2", "jab3"]
    lens = [anim_length(ent, name) for name in names]
    remain = tick
    total = sum(lens)
    for i, name in enumerate(names):
        if remain < lens[i] or i == 2:
            index = remain if remain < lens[i] else lens[i] - 1
            return name, index, i, total
        remain -= lens[i]
    return "jab3", 0, 2, total


def boxes_touch(a, b, pad=6):
    if not a or not b:
        return False
    ax0, ay0, ax1, ay1 = min(p[0] for p in a), min(p[1] for p in a), max(p[0] for p in a), max(p[1] for p in a)
    bx0, by0, bx1, by1 = min(p[0] for p in b), min(p[1] for p in b), max(p[0] for p in b), max(p[1] for p in b)
    return ax0 - pad <= bx1 and bx0 - pad <= ax1 and ay0 - pad <= by1 and by0 - pad <= ay1


class FrayMatchTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.z, cls.ent, cls.images = load_pack()
        cls.cache = {}

    def png(self, path):
        if path not in self.cache:
            self.cache[path] = Image.open(io.BytesIO(self.z.read(path))).convert("RGBA")
        return self.cache[path]

    def groups(self, name, tick):
        body, face, fists = [], [], []
        for symbol, path in parts_at(self.ent, self.images, name, tick):
            placed = [place(u, v, symbol) for u, v in opaque_points(self.png(path))]
            placed = [(int(round(x)), int(round(y))) for x, y in placed]
            label = path.rsplit("/", 1)[-1]
            if "face" in label:
                face.extend(placed)
            elif "piece_point" in label:
                fists.append(placed)
            elif "body" in label:
                body.extend(placed)
        return body, face, fists

    def test_source_uses_fraymakers_placement(self):
        text = BODY.read_text(encoding="utf-8")
        self.assertIn("holder.x = part.x;", text)
        self.assertIn("holder.y = part.y;", text)
        self.assertIn("holder.rotation = part.rotation;", text)
        self.assertIn("bitmap.x = 0;", text)
        self.assertIn("bitmap.y = 0;", text)
        self.assertIn("this.m_art.scaleY = -1;", text)
        self.assertNotIn("m_anchor", text)
        self.assertNotIn("-part.pivotX", text)
        self.assertNotIn("-part.pivotY", text)

    def test_idle_stands_on_the_ground_with_its_face(self):
        body, face, fists = self.groups("stand", 0)
        self.assertGreater(cover(face, body), 0.9)
        shown = [-y for _, y in body]
        self.assertLess(min(shown), 4)
        self.assertGreater(min(shown), -4)
        self.assertGreater(max(shown), 40)

    def test_walk_and_run_keep_the_face_on_the_body(self):
        for name, tick in (("walk_loop", 4), ("run", 0)):
            body, face, fists = self.groups(name, tick)
            self.assertGreater(cover(face, body), 0.75, name)

    def test_jab_and_tilt_keep_the_limb_on_the_body(self):
        body, face, fists = self.groups("jab1", 2)
        self.assertGreater(cover(face, body), 0.25)
        self.assertTrue(any(boxes_touch(fist, body) for fist in fists))
        body, face, fists = self.groups("jab1", 4)
        self.assertGreater(cover(face, body), 0.2)
        body, face, fists = self.groups("tilt_forward", 7)
        self.assertGreater(cover(face, body), 0.2)
        self.assertTrue(any(boxes_touch(fist, body) for fist in fists))

    def test_hitboxes_follow_the_flipped_body(self):
        text = BODY.read_text(encoding="utf-8")
        self.assertIn("y = -(param2.y + param2.h);", text)
        boxes = [box for box in collision_at(self.ent, "stand", 0) if box["name"] == "hitBox"]
        self.assertTrue(boxes)
        shown = [shown_box(box) for box in boxes]
        self.assertTrue(any(abs(y) < 4 and h > 40 for _, y, _, h in shown))

    def test_jab_is_three_swings_not_one_pile(self):
        text = BODY.read_text(encoding="utf-8")
        self.assertIn('var names:Array = ["jab1","jab2","jab3"];', text)
        first, index, slot, _ = jab_at(self.ent, 2)
        self.assertEqual((first, index, slot), ("jab1", 2, 0))
        self.assertTrue(any(box["name"] == "attackBox" for box in collision_at(self.ent, "jab1", 2)))
        second_tick = anim_length(self.ent, "jab1")
        second, _, slot, _ = jab_at(self.ent, second_tick)
        self.assertEqual(second, "jab2")
        self.assertEqual(slot, 1)
        third_tick = second_tick + anim_length(self.ent, "jab2")
        third, _, slot, _ = jab_at(self.ent, third_tick)
        self.assertEqual(third, "jab3")
        self.assertEqual(slot, 2)
        self.assertNotEqual(first, second)
        self.assertNotEqual(second, third)

    def test_loops_and_one_shots_stay_split(self):
        text = BODY.read_text(encoding="utf-8")
        start = text.index("function shouldFinish")
        end = text.index("function finishMove")
        finish = text[start:end]
        for name in ("walk", "run", "fall", "crouch", "stand"):
            self.assertNotIn('case "%s"' % name, finish)
        for name in ("land", "heavyland", "sidestep", "dodgeroll", "roll", "grab", "b", "b_down"):
            self.assertIn('case "%s"' % name, finish)
        reader = BODY.with_name("FrayReader.as").read_text(encoding="utf-8")
        self.assertIn("NeutralSpecialProjectile", text)
        self.assertIn("attackHit", reader)
        self.assertIn("lightattack1", text)


if __name__ == "__main__":
    unittest.main()
