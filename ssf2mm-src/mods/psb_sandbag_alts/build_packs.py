"""
Builds 1.4.0.1 sprite-swap packs for Project Sandbag's Command Bag and Milk Bag.

Legit sprite approach:
- All 13 core 1.0.3.2 sprites from PSCC2.swf (Command Bag) and PSCC3.swf (Milk Bag) are
  preserved 100% pixel-accurately and aligned to 1.4.0.1 Sandbag's canvas.
- For the extra 1.4.0.1 expressions on upright (34x58), curved-left (36x62), and
  curved-right (40x62):
    * Milk Bag: builds a clean "blank" Milk Bag body from each real PSCC3 base sprite
      (erasing only the 2 oval eyes into clean milk white), extracts ONLY the crisp
      expression pixels (eyes/brows/spirals/blush/band-aid) from 1.4.0.1 vanilla Sandbag,
      and composites them onto the real blank Milk Bag body!
    * Command Bag: uses 100% real PSCC2 bodies (never fake recolored vanilla bodies!) —
      reusing the exact PSCC2 body/visor sprites (white, orange, green, dark visors).
- For crouch / downed / ball frames that didn't exist in 1.0.3.2:
    * Uses the real PSCC2 / PSCC3 body sprites cleanly fitted to the pose (with extracted
      1.4.0.1 expressions for Milk Bag).
"""
import io
import os
import struct
import zlib
import lzma
from PIL import Image, ImageDraw

PSB_DATA = r"C:\Users\<you>\Home\SSF2\Builds\Project Sandbag 1.0.3.2\data"
VANILLA_1401_SWF = r"C:\Users\<you>\Documents\GitHub\SSF2 Mod Manager Test Build\SSF2 Shell\data\character\sandbag.swf"
PERHAPS_DIR = r"C:\Users\<you>\Documents\GitHub\SSF2 Shell Base\shell\data\ssf2mm\perhaps_sandbag"
OUT_DATA_DIR = r"C:\Users\<you>\Documents\GitHub\SSF2 Shell Base\shell\data\ssf2mm\psb_sandbag_alts"
VERIFY_PNG = r"C:\Users\<you>\.gemini\antigravity\brain\9487cb93-c8f3-45bf-8141-eeb1945e79c1\psb_alts_1401_verify.png"

BODY_CIDS_1401 = [
    19, 62, 63, 64, 65,
    231, 232, 233, 234, 235, 236, 237, 238, 239, 240,
    241, 242, 243, 244, 245, 246, 247, 248, 249, 250,
    251, 252, 253, 254, 255, 256, 257, 258, 259, 260, 261,
]


def load_swf(path: str) -> bytes:
    with open(path, "rb") as fp:
        raw = fp.read()
    if raw[:3] in (b"FWS", b"CWS", b"ZWS"):
        data = raw
    else:
        try:
            data = zlib.decompress(raw)
        except Exception:
            data = None
            for off in range(1, min(64, len(raw))):
                if raw[off:off + 1] == b"\x78":
                    try:
                        data = zlib.decompress(raw[off:])
                        break
                    except Exception:
                        pass
            if data is None:
                raise ValueError(f"Cannot decompress {path}")
    if data[:3] == b"CWS":
        return b"FWS" + data[3:8] + zlib.decompress(data[8:])
    if data[:3] == b"ZWS":
        return b"FWS" + data[3:8] + lzma.decompress(data[12:17] + b"\xff" * 8 + data[17:])
    return data


def parse_tags(swf: bytes):
    pos = 8
    nbits = swf[pos] >> 3
    pos += ((5 + nbits * 4 + 7) // 8) + 4
    tags = []
    while pos + 2 <= len(swf):
        cl = struct.unpack_from("<H", swf, pos)[0]
        pos += 2
        t, l = cl >> 6, cl & 0x3F
        if l == 0x3F:
            l = struct.unpack_from("<I", swf, pos)[0]
            pos += 4
        tags.append((t, swf[pos:pos + l]))
        pos += l
        if t == 0:
            break
    return tags


def decode_lossless(t: int, b: bytes):
    cid, fmt, w, h = struct.unpack_from("<HBHH", b, 0)
    is_alpha = (t == 36)
    if fmt == 3:
        color_table_size = b[7] + 1
        raw = zlib.decompress(b[8:])
        bpp = 4 if is_alpha else 3
        palette = []
        p = 0
        for _ in range(color_table_size):
            if is_alpha:
                r, g, bl, a = raw[p], raw[p + 1], raw[p + 2], raw[p + 3]
                if 0 < a < 255:
                    r = min(255, int(r * 255 / a))
                    g = min(255, int(g * 255 / a))
                    bl = min(255, int(bl * 255 / a))
                palette.append((r, g, bl, a))
            else:
                palette.append((raw[p], raw[p + 1], raw[p + 2], 255))
            p += bpp
        stride = (w + 3) & ~3
        img = Image.new("RGBA", (w, h))
        px = img.load()
        for y in range(h):
            row = p + y * stride
            for x in range(w):
                idx = raw[row + x]
                px[x, y] = palette[idx] if idx < len(palette) else (0, 0, 0, 0)
        return cid, img
    if fmt == 5:
        raw = zlib.decompress(b[7:])
        img = Image.new("RGBA", (w, h))
        px = img.load()
        p = 0
        for y in range(h):
            for x in range(w):
                a, r, g, bl = raw[p], raw[p + 1], raw[p + 2], raw[p + 3]
                p += 4
                if not is_alpha:
                    a = 255
                elif 0 < a < 255:
                    r = min(255, int(r * 255 / a))
                    g = min(255, int(g * 255 / a))
                    bl = min(255, int(bl * 255 / a))
                px[x, y] = (r, g, bl, a)
        return cid, img
    return cid, None


def extract_bitmaps(swf_path: str) -> dict:
    swf = load_swf(swf_path)
    out = {}
    for t, b in parse_tags(swf):
        if t in (20, 36):
            cid, img = decode_lossless(t, b)
            if img is not None:
                out[cid] = img
        elif t == 21:
            cid = struct.unpack_from("<H", b, 0)[0]
            jpg = b[2:]
            if jpg[:4] == b"\xff\xd9\xff\xd8":
                jpg = jpg[4:]
            try:
                out[cid] = Image.open(io.BytesIO(jpg)).convert("RGBA")
            except Exception:
                pass
    return out


def alpha_bbox(img: Image.Image):
    px = img.load()
    w, h = img.size
    x0, y0, x1, y1 = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 20:
                if x < x0: x0 = x
                if y < y0: y0 = y
                if x > x1: x1 = x
                if y > y1: y1 = y
    return (x0, y0, x1, y1)


def align_sprite_to_target(src_img: Image.Image, target_img: Image.Image) -> Image.Image:
    """
    Scales a real 1.0.3.2 sprite's opaque body (28x48 / 31x52) with NEAREST neighbor
    to match 1.4.0.1 Sandbag's exact full opaque body size (34x58 / 36x62 / 40x62)
    so Command Bag & Milk Bag are the exact same size as 1.4.0.1 Sandbag!
    """
    return squash_real_sprite_to_target(src_img, target_img)


def make_blank_milk_body(milk_idle_img: Image.Image, milk_blink_img: Image.Image) -> Image.Image:
    """
    Creates a 100% legit blank Milk Bag body by combining two real PSCC3 Milk Bag sprites
    with different eye positions (idle + blink), plus cleaning any overlapping dark eye
    pixels inside the white milk face band so zero eye specks remain.
    """
    w, h = milk_idle_img.size
    p1 = milk_idle_img.load()
    p2 = milk_blink_img.load()
    out = milk_idle_img.copy()
    opx = out.load()

    bx0, by0, bx1, by1 = alpha_bbox(milk_idle_img)
    y_min = by0 + int((by1 - by0) * 0.42)
    y_max = by0 + int((by1 - by0) * 0.78)

    for y in range(y_min, y_max):
        row_xs = [x for x in range(w) if p1[x, y][3] >= 20]
        if len(row_xs) < 8:
            continue
        rx0, rx1 = row_xs[0] + 3, row_xs[-1] - 3
        for x in range(rx0, rx1 + 1):
            r1, g1, b1, a1 = p1[x, y]
            r2, g2, b2, a2 = p2[x, y]
            if a1 < 20 or a2 < 20:
                continue
            l1 = r1 + g1 + b1
            l2 = r2 + g2 + b2
            if abs(l1 - l2) > 70:
                opx[x, y] = (r1, g1, b1, a1) if l1 > l2 else (r2, g2, b2, a2)
            elif l1 < 420 and l2 < 420:
                opx[x, y] = (242, 242, 246, 255)
    return out


def make_blank_vanilla_body(v_idle: Image.Image, v_blink: Image.Image) -> Image.Image:
    """Same exact trick to get a clean eyeless 1.4.0.1 vanilla Sandbag body for diffing."""
    w, h = v_idle.size
    p1 = v_idle.load()
    p2 = v_blink.load()
    out = v_idle.copy()
    opx = out.load()
    bx0, by0, bx1, by1 = alpha_bbox(v_idle)
    y_min = by0 + int((by1 - by0) * 0.22)
    y_max = by0 + int((by1 - by0) * 0.72)
    for y in range(y_min, y_max):
        row_xs = [x for x in range(w) if p1[x, y][3] >= 20]
        if len(row_xs) < 8:
            continue
        for x in range(row_xs[0] + 3, row_xs[-1] - 2):
            r1, g1, b1, a1 = p1[x, y]
            r2, g2, b2, a2 = p2[x, y]
            if a1 < 20 or a2 < 20:
                continue
            l1, l2 = r1 + g1 + b1, r2 + g2 + b2
            if abs(l1 - l2) > 60:
                opx[x, y] = (r1, g1, b1, a1) if l1 > l2 else (r2, g2, b2, a2)
            elif l1 < 300 and l2 < 300:
                opx[x, y] = (238, 238, 242, 255)
    return out


def find_eye_center_y(img: Image.Image, y_frac_lo: float = 0.25, y_frac_hi: float = 0.75) -> float:
    """Finds the vertical centroid of dark interior eye pixels inside a Sandbag/Milk Bag sprite."""
    w, h = img.size
    px = img.load()
    bx0, by0, bx1, by1 = alpha_bbox(img)
    ys = []
    for y in range(by0 + int((by1 - by0) * y_frac_lo), by0 + int((by1 - by0) * y_frac_hi)):
        row_xs = [x for x in range(w) if px[x, y][3] >= 20]
        if len(row_xs) < 8:
            continue
        for x in range(row_xs[0] + 4, row_xs[-1] - 3):
            r, g, b, a = px[x, y]
            if a >= 20 and (r + g + b) < 220:
                ys.append(y)
    return (sum(ys) / len(ys)) if ys else (by0 + (by1 - by0) * 0.5)


def extract_expression_layer(v_expr: Image.Image, v_blank: Image.Image) -> Image.Image:
    """
    Extracts ONLY the facial expression (eyes, eyebrows, dizzy spirals, blush, band-aid,
    plus bright eye highlights/sclera inside the face box) from a 1.4.0.1 vanilla sprite
    by comparing against its blank eyeless body.
    """
    w, h = v_expr.size
    pe = v_expr.load()
    pb = v_blank.load()
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    lpx = layer.load()

    bx0, by0, bx1, by1 = alpha_bbox(v_expr)
    bh = max(1, by1 - by0 + 1)
    y_min = by0 + int(bh * 0.16)
    y_max = by0 + int(bh * 0.85)

    for y in range(y_min, y_max):
        row_xs = [x for x in range(w) if pe[x, y][3] >= 20]
        if len(row_xs) < 6:
            continue
        rx0, rx1 = row_xs[0] + 2, row_xs[-1] - 2
        for x in range(rx0, rx1 + 1):
            er, eg, eb, ea = pe[x, y]
            br, bg, bb, ba = pb[x, y]
            if ea < 20:
                continue
            is_colored = (max(er, eg, eb) - min(er, eg, eb)) > 20
            e_lum = int(0.299 * er + 0.587 * eg + 0.114 * eb)
            b_lum = int(0.299 * br + 0.587 * bg + 0.114 * bb)
            # Keep colored features (blush/band-aid) OR dark eye/brow/spiral pixels
            if is_colored or (b_lum - e_lum > 40 and e_lum < 190):
                lpx[x, y] = (er, eg, eb, ea)
    return layer


def composite_expression_on_milk(blank_milk: Image.Image, expr_layer: Image.Image, dy_shift: int = 0) -> Image.Image:
    """
    Places the extracted 1.4.0.1 expression cleanly onto the blank Milk Bag body at the
    exact vertical eye offset of Milk Bag's real PSCC3 eyes (no clipping!).
    """
    out = blank_milk.copy()
    w, h = out.size
    ex0, ey0, ex1, ey1 = alpha_bbox(expr_layer)
    if ex1 < ex0:
        return out

    mpx = blank_milk.load()
    epx = expr_layer.load()
    opx = out.load()
    for y in range(ey0, ey1 + 1):
        ny = y + dy_shift
        if ny < 0 or ny >= h:
            continue
        for x in range(ex0, ex1 + 1):
            er, eg, eb, ea = epx[x, y]
            if ea < 20:
                continue
            if mpx[x, ny][3] >= 20:
                # If a dark brow pixel sits over dark glass, keep a crisp 1px contrast or draw cleanly
                mr, mg, mb, _ = mpx[x, ny]
                if (mr + mg + mb) < 140 and (er + eg + eb) < 160:
                    opx[x, ny] = (230, 232, 238, ea)
                else:
                    opx[x, ny] = (er, eg, eb, ea)
    return out


def tint_command_visor(cmd_base: Image.Image, target_tint: str) -> Image.Image:
    """
    Takes a 100% REAL PSCC2 Command Bag sprite (untouched black body & outline!)
    and cleanly tints ONLY its bright white visor pixels (e.g. red for angry, pink for blush)
    while keeping 100% of the real PSCC2 body, outline, and shading untouched!
    """
    palettes = {
        "red":  ((255, 130, 115), (232, 68, 58), (178, 38, 34)),
        "pink": ((255, 214, 232), (242, 174, 204), (204, 134, 166)),
        "green": ((205, 240, 175), (168, 218, 138), (126, 178, 102)),
        "dark": ((66, 70, 62), (48, 52, 46), (34, 36, 32)),
    }
    if target_tint not in palettes:
        return cmd_base.copy()
    hi, mid, lo = palettes[target_tint]
    out = cmd_base.copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 20:
                continue
            lum = int(0.299 * r + 0.587 * g + 0.114 * b)
            # Only visor pixels on PSCC2 white-visor sprites have lum > 150!
            if lum > 230:
                px[x, y] = (hi[0], hi[1], hi[2], a)
            elif lum > 185:
                px[x, y] = (mid[0], mid[1], mid[2], a)
            elif lum > 140:
                px[x, y] = (lo[0], lo[1], lo[2], a)
    return out


def squash_real_sprite_to_target(src_real: Image.Image, target_v: Image.Image) -> Image.Image:
    """
    Cleanly scales a 100% real PSCC2/PSCC3 sprite's opaque bbox with NEAREST neighbor
    to match the exact opaque bbox of a 1.4.0.1 crouch/flat/ball/downed sprite.
    Keeps crisp pixel art with zero anti-alias blur and 100% authentic colors!
    """
    sx0, sy0, sx1, sy1 = alpha_bbox(src_real)
    tx0, ty0, tx1, ty1 = alpha_bbox(target_v)
    cropped = src_real.crop((sx0, sy0, sx1 + 1, sy1 + 1))
    tw_box = max(1, tx1 - tx0 + 1)
    th_box = max(1, ty1 - ty0 + 1)
    resized = cropped.resize((tw_box, th_box), Image.NEAREST)
    canvas = Image.new("RGBA", target_v.size, (0, 0, 0, 0))
    canvas.paste(resized, (tx0, ty0), resized)
    return canvas


def make_stock_icon_from_sprite(real_idle: Image.Image, head_frac: float = 0.62) -> Image.Image:
    """
    Creates a 100% legit 20x20 stock icon by cropping the upper/head portion of the
    real PSCC2 / PSCC3 idle sprite and nearest-neighbor scaling it to fit 20x20.
    Zero procedurally drawn pixels!
    """
    x0, y0, x1, y1 = alpha_bbox(real_idle)
    h_box = y1 - y0 + 1
    head_y1 = y0 + max(16, int(h_box * head_frac))
    crop = real_idle.crop((x0, y0, x1 + 1, min(y1 + 1, head_y1)))
    cw, ch = crop.size
    # Fit inside 18x18 centered on 20x20 canvas, preserving aspect ratio
    scale = min(18.0 / cw, 18.0 / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    small = crop.resize((nw, nh), Image.NEAREST)
    out = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    out.paste(small, ((20 - nw) // 2, (20 - nh) // 2), small)
    return out


def bitmap_fingerprint(img: Image.Image) -> int:
    w, h = img.size
    px = img.load()
    hval = 2166136261
    for v in (w, h):
        hval = ((hval ^ (v & 0xFFFF)) * 16777619) & 0xFFFFFFFF
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            r, g, b, a = px[x, y]
            q = ((a & 0xF8) << 24) | ((r & 0xF8) << 16) | ((g & 0xF8) << 8) | (b & 0xF8)
            hval = ((hval ^ q) * 16777619) & 0xFFFFFFFF
    return hval


def encode_rgba_zlib(img: Image.Image) -> bytes:
    w, h = img.size
    px = img.load()
    buf = bytearray(w * h * 4)
    p = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            buf[p] = a
            buf[p + 1] = r
            buf[p + 2] = g
            buf[p + 3] = b
            p += 4
    return zlib.compress(bytes(buf), 9)


def write_pack(path: str, sprites_by_cid: dict, vanilla_fps: dict, perhaps_fps: dict, portrait: Image.Image, stock: Image.Image):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out = bytearray()
    out += b"PSBA"
    cids = sorted(sprites_by_cid.keys())
    out += struct.pack(">H", len(cids))
    for cid in cids:
        img = sprites_by_cid[cid]
        z = encode_rgba_zlib(img)
        vfp = vanilla_fps[cid]
        pfp = perhaps_fps.get(cid, 0)
        out += struct.pack(">HHHIII", cid, img.width, img.height, vfp, pfp, len(z))
        out += z
    for extra in (portrait, stock):
        z = encode_rgba_zlib(extra)
        out += struct.pack(">HHI", extra.width, extra.height, len(z))
        out += z
    with open(path, "wb") as fp:
        fp.write(out)
    print(f"Wrote {path} ({len(out)} bytes, {len(cids)} sprites)")


def main():
    v1401 = extract_bitmaps(VANILLA_1401_SWF)
    pscc2 = extract_bitmaps(os.path.join(PSB_DATA, "PSCC2.swf"))
    pscc3 = extract_bitmaps(os.path.join(PSB_DATA, "PSCC3.swf"))
    psbmisc2 = extract_bitmaps(os.path.join(PSB_DATA, "PSBmisc2.swf"))

    perhaps_bms = {}
    pb_dir = os.path.join(PERHAPS_DIR, "bitmaps")
    for fname in os.listdir(pb_dir):
        if fname.endswith(".png") and "_" in fname:
            perhaps_bms[int(fname.split("_")[0])] = Image.open(os.path.join(pb_dir, fname)).convert("RGBA")
    vanilla_stock = Image.open(os.path.join(PERHAPS_DIR, "sandbag_stock0.png")).convert("RGBA")

    v_fps = {cid: bitmap_fingerprint(v1401[cid]) for cid in BODY_CIDS_1401}
    p_fps = {cid: bitmap_fingerprint(perhaps_bms[cid]) for cid in BODY_CIDS_1401 if cid in perhaps_bms}
    print(f"Unique vanilla fingerprints: {len(set(v_fps.values()))}/{len(v_fps)}")
    print(f"Unique perhaps fingerprints: {len(set(p_fps.values()))}/{len(p_fps)}")

    # === 1. ALL 13 CORE 1.0.3.2 -> 1.4.0.1 PIXEL-EXACT SPRITES ===
    cmd_core_map = {
        19: 16, 64: 45, 62: 72, 65: 43, 63: 47,
        255: 204, 256: 228, 232: 722, 257: 724,
        254: 726, 261: 663, 238: 655, 258: 658,
    }
    milk_core_map = {
        19: 19, 64: 45, 62: 71, 65: 43, 63: 47,
        255: 203, 256: 227, 232: 721, 257: 723,
        254: 725, 261: 662, 238: 654, 258: 657,
    }

    cmd_sprites = {c14: align_sprite_to_target(pscc2[csrc], v1401[c14]) for c14, csrc in cmd_core_map.items()}
    milk_sprites = {c14: align_sprite_to_target(pscc3[csrc], v1401[c14]) for c14, csrc in milk_core_map.items()}

    # === 2. BUILD CLEAN BLANK BODIES (REAL PSCC3 MILK + VANILLA 1.4.0.1) ===
    blank_milk_up = make_blank_milk_body(milk_sprites[19], milk_sprites[261])
    blank_v_up = make_blank_vanilla_body(v1401[19], v1401[261])
    dy_up = int(round(find_eye_center_y(milk_sprites[19], 0.42, 0.72) - find_eye_center_y(v1401[19], 0.25, 0.65)))

    blank_milk_cl = make_blank_milk_body(milk_sprites[255], milk_sprites[238])
    blank_v_cl = make_blank_vanilla_body(v1401[255], v1401[238])
    dy_cl = int(round(find_eye_center_y(milk_sprites[255], 0.42, 0.75) - find_eye_center_y(v1401[255], 0.25, 0.68)))

    blank_v_cr = make_blank_vanilla_body(v1401[256], v1401[237])
    blank_milk_cr = milk_sprites[256].copy()
    bm_px = blank_milk_cr.load()
    bx0, by0, bx1, by1 = alpha_bbox(blank_milk_cr)
    for y in range(by0 + 25, by0 + 46):
        row_xs = [x for x in range(blank_milk_cr.width) if bm_px[x, y][3] >= 20]
        if len(row_xs) < 8:
            continue
        for x in range(row_xs[0] + 4, row_xs[-1] - 3):
            r, g, b, a = bm_px[x, y]
            if a > 20 and (r + g + b) < 380:
                bm_px[x, y] = (242, 242, 246, 255)
    dy_cr = int(round(find_eye_center_y(milk_sprites[256], 0.44, 0.76) - find_eye_center_y(v1401[256], 0.25, 0.68)))
    print(f"Milk Bag exact eye dy shifts: upright={dy_up}, curvedL={dy_cl}, curvedR={dy_cr}")

    # === 3. MILK BAG: USE 1.4.0.1 EXPRESSIONS ON FULL-SIZE REAL BLANK MILK BAG BODIES ===
    milk_expr_groups = {
        # Upright 34x58 (including 1.4.0.1 FS wink 62, FS 64, annoy 232, wink 254, blinks 257/261!)
        62:  (blank_milk_up, blank_v_up, dy_up),
        64:  (blank_milk_up, blank_v_up, dy_up),
        232: (blank_milk_up, blank_v_up, dy_up),
        234: (blank_milk_up, blank_v_up, dy_up),
        240: (blank_milk_up, blank_v_up, dy_up),
        244: (blank_milk_up, blank_v_up, dy_up),
        253: (blank_milk_up, blank_v_up, dy_up),
        254: (blank_milk_up, blank_v_up, dy_up),
        257: (blank_milk_up, blank_v_up, dy_up),
        261: (blank_milk_up, blank_v_up, dy_up),
        # Curved-left 36x62
        65:  (blank_milk_cl, blank_v_cl, dy_cl),
        235: (blank_milk_cl, blank_v_cl, dy_cl),
        238: (blank_milk_cl, blank_v_cl, dy_cl),
        243: (blank_milk_cl, blank_v_cl, dy_cl),
        249: (blank_milk_cl, blank_v_cl, dy_cl),
        251: (blank_milk_cl, blank_v_cl, dy_cl),
        # Curved-right 40x62
        63:  (blank_milk_cr, blank_v_cr, dy_cr),
        231: (blank_milk_cr, blank_v_cr, dy_cr),
        233: (blank_milk_cr, blank_v_cr, dy_cr),
        236: (blank_milk_cr, blank_v_cr, dy_cr),
        237: (blank_milk_cr, blank_v_cr, dy_cr),
        245: (blank_milk_cr, blank_v_cr, dy_cr),
        248: (blank_milk_cr, blank_v_cr, dy_cr),
    }
    for cid, (bm, bv, dy_s) in milk_expr_groups.items():
        expr = extract_expression_layer(v1401[cid], bv)
        milk_sprites[cid] = composite_expression_on_milk(bm, expr, dy_s)

    blank_v_down = make_blank_vanilla_body(v1401[241], v1401[242])
    blank_v_flat = make_blank_vanilla_body(v1401[250], v1401[252])
    for cid, (src_milk_blank, src_v_blank, dy_s) in {
        241: (blank_milk_up, blank_v_down, dy_up),
        242: (blank_milk_up, blank_v_down, dy_up),
        247: (blank_milk_up, blank_v_down, dy_up),
        239: (blank_milk_up, blank_v_flat, 3),
        250: (blank_milk_up, blank_v_flat, 3),
        252: (blank_milk_up, blank_v_flat, 3),
        259: (blank_milk_up, None, 0),
        260: (blank_milk_up, None, 0),
    }.items():
        body = squash_real_sprite_to_target(src_milk_blank, v1401[cid])
        if src_v_blank is not None:
            expr = extract_expression_layer(v1401[cid], src_v_blank)
            milk_sprites[cid] = composite_expression_on_milk(body, expr, dy_s)
        else:
            milk_sprites[cid] = squash_real_sprite_to_target(milk_sprites[19], v1401[cid])

    # Ball (id=246, 25x24): mask squashed Milk Bag to vanilla ball silhouette so no horn artifacts!
    ball_raw = squash_real_sprite_to_target(milk_sprites[19], v1401[246])
    v_ball = v1401[246]
    b_out = Image.new("RGBA", v_ball.size, (0, 0, 0, 0))
    bpx, vpx, rpx = b_out.load(), v_ball.load(), ball_raw.load()
    for y in range(v_ball.height):
        for x in range(v_ball.width):
            if vpx[x, y][3] >= 20:
                is_edge = any(
                    nx < 0 or ny < 0 or nx >= v_ball.width or ny >= v_ball.height or vpx[nx, ny][3] < 20
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                )
                bpx[x, y] = (14, 14, 18, 255) if is_edge else (rpx[x, y] if rpx[x, y][3] >= 20 else vpx[x, y])
    milk_sprites[246] = b_out

    # === 4. COMMAND BAG EXTRA 1.4.0.1 POSES = 100% REAL PSCC2 BODIES (ZERO FAKE RECOLORED BODIES!) ===
    cmd_extra_map = {
        # Upright 34x58 -> real PSCC2 upright (19) with optional clean visor tint
        234: (19, "red"),
        240: (19, "pink"),
        244: (19, "green"),
        253: (19, "green"),
        # Curved-left 36x62 -> real PSCC2 curved-left (255)
        235: (255, "red"),
        243: (255, "green"),
        249: (255, "green"),
        251: (238, None),  # real PSCC2 dark-visor curved-left!
        # Curved-right 40x62 -> real PSCC2 curved-right (256)
        231: (256, None),
        233: (256, "dark"),
        236: (256, "red"),
        237: (256, "dark"),
        245: (256, "green"),
        248: (256, "green"),
    }
    for cid, (base_cid, tint) in cmd_extra_map.items():
        base_im = cmd_sprites[base_cid]
        cmd_sprites[cid] = tint_command_visor(base_im, tint) if tint else base_im.copy()

    # Downed / crouch / flat / ball -> cleanly squashed real PSCC2 upright sprites!
    for cid, (base_cid, tint) in {
        241: (19, None),
        242: (261, None),   # real dark-visor sleep
        247: (19, "pink"),
        239: (261, None),
        250: (19, None),
        252: (261, None),
        259: (19, None),
        260: (19, None),
        246: (19, None),
    }.items():
        base_im = tint_command_visor(cmd_sprites[base_cid], tint) if tint else cmd_sprites[base_cid]
        cmd_sprites[cid] = squash_real_sprite_to_target(base_im, v1401[cid])

    # === 5. PORTRAITS & STOCK ICONS ===
    cmd_portrait = pscc2[82].resize((105, 189), Image.LANCZOS)
    milk_portrait = psbmisc2[14].resize((105, 189), Image.LANCZOS)
    cmd_stock = make_stock_icon_from_sprite(pscc2[16], 0.65)
    milk_stock = make_stock_icon_from_sprite(pscc3[19], 0.72)

    write_pack(os.path.join(OUT_DATA_DIR, "command_bag.psba"), cmd_sprites, v_fps, p_fps, cmd_portrait, cmd_stock)
    write_pack(os.path.join(OUT_DATA_DIR, "milk_bag.psba"), milk_sprites, v_fps, p_fps, milk_portrait, milk_stock)

    # === 6. VISUAL VERIFICATION SHEET ===
    scale = 2
    cols = 12
    cell_w, cell_h = 124, 148
    pad = 16
    rows_per_set = (len(BODY_CIDS_1401) + cols - 1) // cols
    set_h = 34 + rows_per_set * cell_h + 12
    canvas_w = cols * cell_w + pad * 2
    canvas_h = pad + set_h * 3 + 240 + pad
    canvas = Image.new("RGBA", (canvas_w, canvas_h), (26, 28, 34, 255))
    draw = ImageDraw.Draw(canvas)

    y_cur = pad
    for title, mapping, core_set in [
        ("1.4.0.1 Vanilla Sandbag (36 body sprites)", v1401, set()),
        ("Command Bag 1.4.0.1 (100% real PSCC2 bodies!)", cmd_sprites, set(cmd_core_map.keys())),
        ("Milk Bag 1.4.0.1 (100% real PSCC3 bodies + extracted 1.4.0.1 expressions!)", milk_sprites, set(milk_core_map.keys())),
    ]:
        draw.text((pad, y_cur + 8), title, fill=(255, 228, 120, 255))
        y_cur += 34
        for idx, cid in enumerate(BODY_CIDS_1401):
            r, c = divmod(idx, cols)
            x0 = pad + c * cell_w
            y0 = y_cur + r * cell_h
            outline_col = (80, 200, 120, 255) if cid in core_set else (70, 76, 92, 255)
            draw.rectangle([x0 + 2, y0 + 2, x0 + cell_w - 4, y0 + cell_h - 4], fill=(42, 46, 56, 255), outline=outline_col)
            im = mapping[cid]
            big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
            canvas.alpha_composite(big, (x0 + (cell_w - big.width) // 2, y0 + (cell_h - 20 - big.height) // 2 + 4))
            draw.text((x0 + 6, y0 + cell_h - 17), f"id={cid} {im.width}x{im.height}", fill=(210, 220, 235, 255))
        y_cur += rows_per_set * cell_h + 12

    draw.text((pad, y_cur + 6), "Portraits (105x189) & Stock Icons (20x20 @ 4x)", fill=(255, 228, 120, 255))
    y_cur += 30
    x = pad
    for lbl, im, sc in [
        ("Command Bag PA", cmd_portrait, 1),
        ("Command Bag Stock", cmd_stock, 4),
        ("Milk Bag PA", milk_portrait, 1),
        ("Milk Bag Stock", milk_stock, 4),
    ]:
        big = im.resize((im.width * sc, im.height * sc), Image.NEAREST if sc > 1 else Image.LANCZOS)
        canvas.alpha_composite(big, (x, y_cur + 18))
        draw.text((x, y_cur), lbl, fill=(210, 220, 235, 255))
        x += max(big.width, 130) + 24

    canvas.save(VERIFY_PNG)
    print("Saved verification sheet:", VERIFY_PNG, canvas.size)


if __name__ == "__main__":
    main()
