"""
Builds real, crash-free SSF2 Shell CharacterAlts ("altKind": "echo") folders for Sandbag:
  1. expansions/character/sandbag Perhaps Sandbag/  (id="perhaps_sandbag")
  2. expansions/character/sandbag Command Bag/      (id="commandbag")
  3. expansions/character/sandbag Milk Bag/         (id="milkbag")

Key reliability guarantee:
- Uses a 100% lossless binary ABC constant-pool string table + SymbolClass renamer
  (ZERO FFDec script recompilation!). Every bytecode instruction and frame script stays
  bit-for-bit intact, while every Sandbag-specific class/symbol/package/sound/trail is
  uniquely namespaced per echo so Sandbag, Perhaps Sandbag, Command Bag, and Milk Bag
  never collide in Flash's ApplicationDomain.
"""
import json
import os
import shutil
import struct
import sys
import zlib
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_packs as bp

TEST_SHELL = r"C:\Users\<you>\Documents\GitHub\SSF2 Mod Manager Test Build\SSF2 Shell"
TEST_EXPANSIONS_CHAR = os.path.join(TEST_SHELL, "expansions", "character")
ROSTER_INDEX_PATH = os.path.join(TEST_SHELL, "expansions", "state", "roster-index.json")

# Exact Project Sandbag 1.0.3.2 costumes from psbmisc.swf -> Misc.as lines 5682-5858
MILK_COSTUMES = [
    {"team": "red", "hue": 180, "saturation": 100, "redMultiplier": 0.83, "greenMultiplier": 0.85, "greenOffset": -180, "blueMultiplier": 0.85, "blueOffset": -120},
    {"team": "blue", "hue": -65, "saturation": 95, "redMultiplier": 0.8, "redOffset": -10, "greenMultiplier": 0.82, "greenOffset": -10, "blueMultiplier": 0.84, "blueOffset": 15},
    {"team": "green", "hue": -112, "saturation": 100, "contrast": -8, "redOffset": -51, "blueOffset": -68},
    {"hue": 0, "saturation": -100, "redMultiplier": -0.75, "redOffset": 184, "greenMultiplier": -0.75, "greenOffset": 184, "blueMultiplier": -0.75, "blueOffset": 180},
    {"hue": 180, "saturation": 100, "redMultiplier": 0.83, "greenMultiplier": 0.85, "greenOffset": -180, "blueMultiplier": 0.85, "blueOffset": -120},
    {"hue": 28, "saturation": 27, "redMultiplier": 0.7, "redOffset": -17, "greenMultiplier": 0.65, "greenOffset": -24, "blueMultiplier": 0.43, "blueOffset": -20},
    {"hue": -154, "saturation": 100, "brightness": -100, "contrast": 42, "redMultiplier": 0.95, "redOffset": 20, "greenMultiplier": 0.95, "greenOffset": 20, "blueMultiplier": 0.95, "blueOffset": 30},
    {"hue": 0, "saturation": 10, "redMultiplier": 1.1, "redOffset": 14, "greenMultiplier": 0.68, "greenOffset": 6, "blueMultiplier": 1.07, "blueOffset": 14},
    {"hue": 0, "saturation": 0, "brightness": 0, "contrast": -1, "blueMultiplier": 0.47, "blueOffset": -5},
    {"hue": -65, "saturation": 100, "redMultiplier": 0.96, "greenMultiplier": 0.88, "blueMultiplier": 0.85, "blueOffset": 20},
]

COMMAND_COSTUMES = [
    {"team": "red", "hue": 100, "saturation": 16, "redMultiplier": 1.75, "redOffset": -10, "greenMultiplier": 0.94, "greenOffset": -10},
    {"team": "blue", "hue": 0, "saturation": 20, "redOffset": 10, "greenMultiplier": 1.05, "blueMultiplier": 2.1, "blueOffset": 26},
    {"team": "green", "hue": -133, "saturation": 65, "contrast": -2, "redMultiplier": 1.1, "redOffset": 7, "greenMultiplier": 1.2, "greenOffset": 11, "blueMultiplier": 3.4, "blueOffset": 5},
    {"hue": 0, "saturation": -100, "brightness": 48, "contrast": 44},
    {"hue": 107, "saturation": -20, "redOffset": 5, "greenMultiplier": 1.03, "greenOffset": 4, "blueMultiplier": 1.02, "blueOffset": -6},
    {"hue": 59, "saturation": -50, "redMultiplier": 1.02, "redOffset": 27, "blueOffset": 30},
    {"hue": -133, "saturation": 65, "contrast": -2, "redMultiplier": 1.1, "redOffset": 7, "greenMultiplier": 1.2, "greenOffset": 11, "blueMultiplier": 3.4, "blueOffset": 5},
    {"hue": 0, "saturation": 20, "redOffset": 10, "greenMultiplier": 1.05, "blueMultiplier": 2.1, "blueOffset": 26},
    {"hue": 100, "saturation": 16, "redMultiplier": 1.75, "redOffset": -10, "greenMultiplier": 0.94, "greenOffset": -10},
]


def read_u30(b: bytes, p: int):
    val = 0
    shift = 0
    for _ in range(5):
        byte = b[p]
        p += 1
        val |= (byte & 0x7F) << shift
        if not (byte & 0x80):
            break
        shift += 7
    return val, p


def write_u30(val: int) -> bytes:
    out = bytearray()
    while True:
        byte = val & 0x7F
        val >>= 7
        if val:
            out.append(byte | 0x80)
        else:
            out.append(byte)
            break
    return bytes(out)


def rename_symbol_str(s: str, char_id: str, class_prefix: str, guid: str) -> str:
    """
    Deterministically renames every Sandbag-specific symbol/class/package/linkage string
    while preserving global shared assets (sandbag_confetti, supersmashbros_icon, etc.).
    """
    if s == "sandbag_confetti":
        return s
    if s == "sandbag":
        return char_id
    if s == "Sandbag":
        return class_prefix
    if s == "SandbagExt":
        return f"{class_prefix}Ext"
    if s == "Sandbag_hud":
        return f"{class_prefix}_hud"
    if s == "sandbag_fla":
        return f"{char_id}_fla"
    if s == "getSandbag":
        return f"get{class_prefix}"
    if s == "45222bb7-fb4d-4103-b84e-84ebd27839fa":
        return guid
    if s == "... Sandbag loaded okay, if you were wondering.":
        return f"... {class_prefix} loaded okay, if you were wondering."
    if s.startswith("sandbag_fla:"):
        return f"{char_id}_fla:" + s[len("sandbag_fla:"):]
    if s.startswith("sandbag_fla."):
        return f"{char_id}_fla." + s[len("sandbag_fla."):]
    if s.startswith("trail_sandbag_"):
        return f"trail_{char_id}_" + s[len("trail_sandbag_"):]
    if s.startswith("sand_"):
        return f"{char_id}_s_" + s[len("sand_"):]
    if s.startswith("sandbag_"):
        return f"{char_id}_" + s[len("sandbag_"):]
    return s


def rewrite_abc_strings(doabc_body: bytes, char_id: str, class_prefix: str, guid: str) -> bytes:
    """Losslessly rewrites ONLY the string constant pool in a DoABC (tag 82) payload."""
    name_end = doabc_body.index(b"\x00", 4) + 1
    prefix_hdr = doabc_body[:name_end]
    abc = doabc_body[name_end:]

    p = 4  # minor + major
    # int_count
    n, p = read_u30(abc, p)
    for _ in range(max(0, n - 1)):
        _, p = read_u30(abc, p)
    # uint_count
    n, p = read_u30(abc, p)
    for _ in range(max(0, n - 1)):
        _, p = read_u30(abc, p)
    # double_count
    n, p = read_u30(abc, p)
    p += max(0, n - 1) * 8

    str_pool_start = p
    n_strings, p = read_u30(abc, p)
    new_pool = bytearray()
    new_pool += write_u30(n_strings)
    renamed_count = 0
    for _ in range(1, n_strings):
        slen, p = read_u30(abc, p)
        s = abc[p:p + slen].decode("utf-8", "surrogateescape")
        p += slen
        ns = rename_symbol_str(s, char_id, class_prefix, guid)
        if ns != s:
            renamed_count += 1
        nb = ns.encode("utf-8", "surrogateescape")
        new_pool += write_u30(len(nb))
        new_pool += nb

    str_pool_end = p
    print(f"  ABC string pool renamed {renamed_count} strings")
    return prefix_hdr + abc[:str_pool_start] + bytes(new_pool) + abc[str_pool_end:]


def rewrite_symbol_class(sc_body: bytes, char_id: str, class_prefix: str, guid: str) -> bytes:
    """Rewrites SymbolClass (tag 76) entries to match the renamed ABC classes."""
    num = struct.unpack_from("<H", sc_body, 0)[0]
    p = 2
    out = bytearray(struct.pack("<H", num))
    renamed = 0
    for _ in range(num):
        cid = struct.unpack_from("<H", sc_body, p)[0]
        p += 2
        end = sc_body.index(b"\x00", p)
        name = sc_body[p:end].decode("utf-8", "replace")
        p = end + 1
        nname = rename_symbol_str(name, char_id, class_prefix, guid)
        if nname != name:
            renamed += 1
        out += struct.pack("<H", cid) + nname.encode("utf-8") + b"\x00"
    print(f"  SymbolClass renamed {renamed}/{num} entries")
    return bytes(out)


def encode_define_bits_lossless2(cid: int, img: Image.Image) -> bytes:
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    raw = bytearray(w * h * 4)
    p = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 255:
                raw[p], raw[p + 1], raw[p + 2], raw[p + 3] = 255, r, g, b
            elif a == 0:
                raw[p], raw[p + 1], raw[p + 2], raw[p + 3] = 0, 0, 0, 0
            else:
                raw[p] = a
                raw[p + 1] = (r * a + 127) // 255
                raw[p + 2] = (g * a + 127) // 255
                raw[p + 3] = (b * a + 127) // 255
            p += 4
    z = zlib.compress(bytes(raw), 9)
    return struct.pack("<HBHH", cid, 5, w, h) + z


def build_echo_swf(swf_bytes: bytes, repl_by_cid: dict, char_id: str, class_prefix: str, guid: str) -> bytes:
    """
    Patches bitmaps, losslessly renames DoABC strings, and renames SymbolClass entries
    into a clean uncompressed FWS SWF.
    """
    pos = 8
    nbits = swf_bytes[pos] >> 3
    header_end = pos + ((5 + nbits * 4 + 7) // 8) + 4
    out = bytearray(swf_bytes[:header_end])
    cur = header_end
    replaced = 0
    while cur + 2 <= len(swf_bytes):
        cl = struct.unpack_from("<H", swf_bytes, cur)[0]
        cur += 2
        t, l = cl >> 6, cl & 0x3F
        if l == 0x3F:
            l = struct.unpack_from("<I", swf_bytes, cur)[0]
            cur += 4
        body = swf_bytes[cur:cur + l]
        cur += l
        if t in (20, 36) and len(body) >= 2:
            cid = struct.unpack_from("<H", body, 0)[0]
            if cid in repl_by_cid:
                t = 36
                body = encode_define_bits_lossless2(cid, repl_by_cid[cid])
                replaced += 1
        elif t == 82:
            body = rewrite_abc_strings(body, char_id, class_prefix, guid)
        elif t == 76:
            body = rewrite_symbol_class(body, char_id, class_prefix, guid)

        blen = len(body)
        if blen >= 0x3F:
            out += struct.pack("<HI", (t << 6) | 0x3F, blen)
        else:
            out += struct.pack("<H", (t << 6) | blen)
        out += body
        if t == 0:
            break
    struct.pack_into("<I", out, 4, len(out))
    print(f"  Patched {replaced}/{len(repl_by_cid)} bitmaps -> {len(out)} bytes")
    return bytes(out)


def extract_mp3_sounds_from_psbmenumusic(cids: dict):
    swf = bp.load_swf(os.path.join(bp.PSB_DATA, "PSBmenumusic.swf"))
    pos = 8
    nbits = swf[pos] >> 3
    pos += ((5 + nbits * 4 + 7) // 8) + 4
    out = {}
    while pos + 2 <= len(swf):
        cl = struct.unpack_from("<H", swf, pos)[0]
        pos += 2
        t, l = cl >> 6, cl & 0x3F
        if l == 0x3F:
            l = struct.unpack_from("<I", swf, pos)[0]
            pos += 4
        b = swf[pos:pos + l]
        pos += l
        if t == 14 and len(b) >= 9:
            cid = struct.unpack_from("<H", b, 0)[0]
            if cid in cids:
                fmt = (b[2] >> 4) & 0xF
                if fmt == 2:
                    out[cids[cid]] = b[9:]
                    print(f"  Extracted MP3 {cids[cid]} (cid={cid}): {len(b) - 9} bytes")
        if t == 0:
            break
    return out


def build_cmd_and_milk_sprites():
    v1401 = bp.extract_bitmaps(bp.VANILLA_1401_SWF)
    pscc2 = bp.extract_bitmaps(os.path.join(bp.PSB_DATA, "PSCC2.swf"))
    pscc3 = bp.extract_bitmaps(os.path.join(bp.PSB_DATA, "PSCC3.swf"))
    psbmisc2 = bp.extract_bitmaps(os.path.join(bp.PSB_DATA, "PSBmisc2.swf"))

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

    cmd_sprites = {c14: bp.align_sprite_to_target(pscc2[csrc], v1401[c14]) for c14, csrc in cmd_core_map.items()}
    milk_sprites = {c14: bp.align_sprite_to_target(pscc3[csrc], v1401[c14]) for c14, csrc in milk_core_map.items()}

    blank_milk_up = bp.make_blank_milk_body(milk_sprites[19], milk_sprites[261])
    blank_v_up = bp.make_blank_vanilla_body(v1401[19], v1401[261])
    dy_up = int(round(bp.find_eye_center_y(milk_sprites[19], 0.42, 0.72) - bp.find_eye_center_y(v1401[19], 0.25, 0.65))) + 3

    blank_milk_cl = bp.make_blank_milk_body(milk_sprites[255], milk_sprites[238])
    blank_v_cl = bp.make_blank_vanilla_body(v1401[255], v1401[238])
    dy_cl = int(round(bp.find_eye_center_y(milk_sprites[255], 0.42, 0.75) - bp.find_eye_center_y(v1401[255], 0.25, 0.68))) + 3

    blank_v_cr = bp.make_blank_vanilla_body(v1401[256], v1401[237])
    blank_milk_cr = milk_sprites[256].copy()
    bm_px = blank_milk_cr.load()
    bx0, by0, bx1, by1 = bp.alpha_bbox(blank_milk_cr)
    for y in range(by0 + 25, by0 + 48):
        row_xs = [x for x in range(blank_milk_cr.width) if bm_px[x, y][3] >= 20]
        if len(row_xs) < 8:
            continue
        for x in range(row_xs[0] + 4, row_xs[-1] - 3):
            r, g, b, a = bm_px[x, y]
            if a > 20 and (r + g + b) < 380:
                bm_px[x, y] = (242, 242, 246, 255)
    dy_cr = int(round(bp.find_eye_center_y(milk_sprites[256], 0.44, 0.76) - bp.find_eye_center_y(v1401[256], 0.25, 0.68))) + 3

    milk_expr_groups = {
        62: (blank_milk_up, blank_v_up, dy_up),
        64: (blank_milk_up, blank_v_up, dy_up),
        232: (blank_milk_up, blank_v_up, dy_up),
        234: (blank_milk_up, blank_v_up, dy_up),
        240: (blank_milk_up, blank_v_up, dy_up),
        244: (blank_milk_up, blank_v_up, dy_up),
        253: (blank_milk_up, blank_v_up, dy_up),
        254: (blank_milk_up, blank_v_up, dy_up),
        257: (blank_milk_up, blank_v_up, dy_up),
        261: (blank_milk_up, blank_v_up, dy_up),
        65: (blank_milk_cl, blank_v_cl, dy_cl),
        235: (blank_milk_cl, blank_v_cl, dy_cl),
        238: (blank_milk_cl, blank_v_cl, dy_cl),
        243: (blank_milk_cl, blank_v_cl, dy_cl),
        249: (blank_milk_cl, blank_v_cl, dy_cl),
        251: (blank_milk_cl, blank_v_cl, dy_cl),
        63: (blank_milk_cr, blank_v_cr, dy_cr),
        231: (blank_milk_cr, blank_v_cr, dy_cr),
        233: (blank_milk_cr, blank_v_cr, dy_cr),
        236: (blank_milk_cr, blank_v_cr, dy_cr),
        237: (blank_milk_cr, blank_v_cr, dy_cr),
        245: (blank_milk_cr, blank_v_cr, dy_cr),
        248: (blank_milk_cr, blank_v_cr, dy_cr),
    }
    for cid, (bm, bv, dy_s) in milk_expr_groups.items():
        expr = bp.extract_expression_layer(v1401[cid], bv)
        milk_sprites[cid] = bp.composite_expression_on_milk(bm, expr, dy_s)

    blank_v_down = bp.make_blank_vanilla_body(v1401[241], v1401[242])
    blank_v_flat = bp.make_blank_vanilla_body(v1401[250], v1401[252])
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
        body = bp.squash_real_sprite_to_target(src_milk_blank, v1401[cid])
        if src_v_blank is not None:
            expr = bp.extract_expression_layer(v1401[cid], src_v_blank)
            milk_sprites[cid] = bp.composite_expression_on_milk(body, expr, dy_s)
        else:
            milk_sprites[cid] = bp.squash_real_sprite_to_target(milk_sprites[19], v1401[cid])

    ball_raw = bp.squash_real_sprite_to_target(milk_sprites[19], v1401[246])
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

    cmd_extra_map = {
        234: (19, "red"), 240: (19, "pink"), 244: (19, "green"), 253: (19, "green"),
        235: (255, "red"), 243: (255, "green"), 249: (255, "green"), 251: (238, None),
        231: (256, None), 233: (256, "dark"), 236: (256, "red"), 237: (256, "dark"),
        245: (256, "green"), 248: (256, "green"),
    }
    for cid, (base_cid, tint) in cmd_extra_map.items():
        base_im = cmd_sprites[base_cid]
        cmd_sprites[cid] = bp.tint_command_visor(base_im, tint) if tint else base_im.copy()

    for cid, (base_cid, tint) in {
        241: (19, None), 242: (261, None), 247: (19, "pink"),
        239: (261, None), 250: (19, None), 252: (261, None),
        259: (19, None), 260: (19, None), 246: (19, None),
    }.items():
        base_im = bp.tint_command_visor(cmd_sprites[base_cid], tint) if tint else cmd_sprites[base_cid]
        cmd_sprites[cid] = bp.squash_real_sprite_to_target(base_im, v1401[cid])

    cmd_pa = pscc2[82].resize((105, 189), Image.LANCZOS)
    milk_pa = psbmisc2[14].resize((105, 189), Image.LANCZOS)
    cmd_stock = bp.make_stock_icon_from_sprite(pscc2[16], 0.65)
    milk_stock = bp.make_stock_icon_from_sprite(pscc3[19], 0.72)

    cmd_sprites[51] = cmd_pa
    milk_sprites[51] = milk_pa
    return (cmd_sprites, cmd_pa, cmd_stock), (milk_sprites, milk_pa, milk_stock)


# Exact 76/52-color Perhaps Sandbag -> Vanilla 1.4.0.1 white Sandbag base palette
# (from PerhapsCostumeConverter.as) so Default (base) renders as clean white Sandbag!
PERHAPS_BASE_COSTUME = {
    "base": True,
    "name": "Default",
    "perhapsNative": True,
    "paletteSwap": {
        "colors": [
            0xFFF0F0FF, 0xFFE3E1EE, 0xFFCDCCD5, 0xFFABA9B5, 0xFF8D8B94, 0xFF605E69, 0xFF2D2E33,
            0xFFFFFFFF, 0xFF0A0A0B,
            0xFFFFCCC5, 0xFFFFAFA4, 0xFFFF9182, 0xFFA04134,
            0xFF2B2B2D,
            0xFF99C5FF, 0xFF4D99FC, 0xFF2266C0, 0xFF10468C, 0xFF072B59, 0xFF031630, 0xFF000915,
            0xFFA659F9, 0xFF8740D2, 0xFF592293, 0xFF3D136A, 0xFF260A44, 0xFF0B0215,
            0xFFFDC34F, 0xFFF0A320, 0xFFD7731C, 0xFF9A4012, 0xFF612709, 0xFF2A1104,
            0xFFEF75FF, 0xFFE739FE, 0xFFBD1AD2, 0xFF840E93, 0xFF5E0969, 0xFF2D0432, 0xFF19021C,
            0xFF8DCA12, 0xFF6CA005, 0xFF446404, 0xFF314904, 0xFF131C03,
            0xFFBAC7FF, 0xFF0C184D, 0xFF040B2A,
            0xFFFFF4DC, 0xFFFCD178, 0xFFF4AD09, 0xFFD67E0A, 0xFFA76307,
            0xFFBFC9BD, 0xFF869684, 0xFF4C634B, 0xFF31402F, 0xFF1B2B19, 0xFF0B110B,
            0xFFF52466, 0xFFC8144D, 0xFF9B0E3B, 0xFF6A0A29, 0xFF560620, 0xFF320312,
            0xFF1F5DF9, 0xFF1242BD, 0xFF0B2D84, 0xFF08215E, 0xFF021134, 0xFF010817,
            0xFFDFFFF3, 0xFF8AFCD0, 0xFF19E194, 0xFF10A46B, 0xFF056641
        ],
        "replacements": [
            0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
            0xFFFFFFFF, 0xFF0A0A0B,
            0xFFFFCCC5, 0xFFFFAFA4, 0xFFFF9182, 0xFF7A2F25,
            0xFF313339,
            0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF43424A, 0xFF19191C,
            0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
            0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
            0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
            0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
            0xFFFFFFFF, 0xFF313339, 0xFF0A0A0B,
            0xFFFFFFFF, 0xFFFCD178, 0xFFF4AD09, 0xFFD67E0A, 0xFFA76307,
            0xFFF1F1F1, 0xFFD3D3D3, 0xFFA6A6A6, 0xFF737373, 0xFF484848, 0xFF1F1F1F,
            0xFFF52466, 0xFFC8144D, 0xFF9B0E3B, 0xFF6A0A29, 0xFF560620, 0xFF320312,
            0xFF1F5DF9, 0xFF1242BD, 0xFF0B2D84, 0xFF08215E, 0xFF021134, 0xFF010817,
            0xFFFFFFFF, 0xFFFCD178, 0xFFF4AD09, 0xFFD67E0A, 0xFFA76307
        ],
    },
    "paletteSwapPA": {
        "colors": [
            0xFFF0F0FF, 0xFFE3E1EE, 0xFFCDCCD5, 0xFFABA9B5, 0xFF8D8B94, 0xFF605E69, 0xFF2D2E33,
            0xFFFFFFFF, 0xFFD3D3D3, 0xFF9F9F9F, 0xFF636363, 0xFF2B2B2F, 0xFF0A0A0B, 0xFF2B2B2D,
            0xFF99C5FF, 0xFF4D99FC, 0xFF2266C0, 0xFF10468C, 0xFF072B59, 0xFF031630, 0xFF000915,
            0xFFA659F9, 0xFF8740D2, 0xFF592293, 0xFF3D136A, 0xFF260A44, 0xFF0B0215,
            0xFFFDC34F, 0xFFF0A320, 0xFFD7731C, 0xFF9A4012, 0xFF612709, 0xFF2A1104,
            0xFFEF75FF, 0xFFE739FE, 0xFF840E93, 0xFF5E0969, 0xFF2D0432, 0xFF19021C,
            0xFFC5FB5A, 0xFF8DCA12, 0xFF6CA005, 0xFF446404, 0xFF314904, 0xFF131C03,
            0xFFBAC7FF, 0xFF788BE1, 0xFF3B55C6, 0xFF1A2C7E, 0xFF0C184D, 0xFF06113E, 0xFF040B2A
        ],
        "replacements": [
            0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
            0xFFFFFFFF, 0xFFCDCDCF, 0xFF949498, 0xFF5F5F64, 0xFF29292B, 0xFF0A0A0B, 0xFF313339,
            0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF43424A, 0xFF19191C,
            0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
            0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
            0xFFF0F0FF, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF43424A, 0xFF19191C,
            0xFFF0F0FF, 0xFFD6D4E2, 0xFFB9B8C3, 0xFF9795A0, 0xFF6E6C74, 0xFF19191C,
            0xFFFFFFFF, 0xFFCDCDCF, 0xFF949498, 0xFF5F5F64, 0xFF313339, 0xFF29292B, 0xFF0A0A0B
        ],
    },
}


def build_perhaps_sprites_and_costumes():
    pb_bms = {}
    pb_dir = os.path.join(bp.PERHAPS_DIR, "bitmaps")
    for fname in os.listdir(pb_dir):
        if fname.endswith(".png") and "_" in fname:
            cid = int(fname.split("_")[0])
            pb_bms[cid] = Image.open(os.path.join(pb_dir, fname)).convert("RGBA")
    pa = pb_bms[51]
    stock = Image.open(os.path.join(bp.PERHAPS_DIR, "sandbag_stock0.png")).convert("RGBA")
    with open(os.path.join(bp.PERHAPS_DIR, "costumes.json"), "r", encoding="utf-8") as fp:
        raw_costumes = json.load(fp)
    costumes = [PERHAPS_BASE_COSTUME]
    for c in raw_costumes:
        entry = dict(c)
        entry.pop("profile", None)
        entry["perhapsNative"] = True
        costumes.append(entry)
    return pb_bms, pa, stock, costumes


def build_echo_folder(folder_name: str, char_id: str, class_prefix: str, display_name: str,
                      creator: str, guid: str, vanilla_swf_bytes: bytes, sprites: dict,
                      pa_img: Image.Image, stock_img: Image.Image, costumes: list, mp3_bytes: bytes):
    print(f"\n=== Building {folder_name} (id={char_id}, class={class_prefix}) ===")
    folder = os.path.join(TEST_EXPANSIONS_CHAR, folder_name)
    assets_dir = os.path.join(folder, "assets")
    os.makedirs(assets_dir, exist_ok=True)

    swf_bytes = build_echo_swf(vanilla_swf_bytes, sprites, char_id, class_prefix, guid)
    final_swf = os.path.join(folder, f"{char_id}.swf")
    with open(final_swf, "wb") as fp:
        fp.write(swf_bytes)
    print(f"  Wrote {final_swf} ({len(swf_bytes)} bytes)")

    pa_path = os.path.join(assets_dir, "charselect.png")
    pa_img.save(pa_path)
    shutil.copyfile(pa_path, os.path.join(assets_dir, "select.png"))
    shutil.copyfile(pa_path, os.path.join(assets_dir, "select_src.png"))
    stock_path = os.path.join(assets_dir, "stock.png")
    stock_img.save(stock_path)
    shutil.copyfile(stock_path, os.path.join(folder, "stock.png"))

    if mp3_bytes:
        with open(os.path.join(folder, "announcer.mp3"), "wb") as fp:
            fp.write(mp3_bytes)

    with open(os.path.join(folder, "costumes.json"), "w", encoding="utf-8") as fp:
        json.dump({"costumes": costumes}, fp, indent=2)

    info_doc = {
        "id": char_id,
        "name": display_name,
        "alts": "sandbag",
        "altKind": "echo",
        "scope": "all",
        "shareCostumes": False,
        "sharePa": False,
        "seriesIcon": "smash_symbol",
        "creator": creator,
        "description": f"{display_name} echo alt for Sandbag (1.4.0.1).",
        "enabled": True,
        "type": "Character",
        "engine": "beta",
        "v09b": False,
        "highColor": False,
        "portraits": {
            "classicMap": {"scale": 1, "y": -138, "x": 0}
        }
    }
    with open(os.path.join(folder, "info.json"), "w", encoding="utf-8") as fp:
        json.dump(info_doc, fp, indent=2)
    return os.path.getsize(pa_path)


def update_roster_index(echo_entries: list):
    with open(ROSTER_INDEX_PATH, "r", encoding="utf-8") as fp:
        doc = json.load(fp)
    echo_ids = {e["Id"] for e in echo_entries}
    entries = [e for e in doc.get("Entries", []) if e.get("Id") not in echo_ids]
    entries.extend(echo_entries)
    doc["Entries"] = entries
    with open(ROSTER_INDEX_PATH, "w", encoding="utf-8") as fp:
        json.dump(doc, fp, separators=(",", ":"))
    print(f"\nUpdated roster-index.json: {len(entries)} entries ({len(echo_entries)} echo alts marked IsEcho=true)")


def main():
    vanilla_swf = bp.load_swf(bp.VANILLA_1401_SWF)
    (cmd_sprites, cmd_pa, cmd_stock), (milk_sprites, milk_pa, milk_stock) = build_cmd_and_milk_sprites()
    pb_sprites, pb_pa, pb_stock, pb_costumes = build_perhaps_sprites_and_costumes()
    sounds = extract_mp3_sounds_from_psbmenumusic({17: "commandbag", 16: "milkbag"})

    specs = [
        ("sandbag Perhaps Sandbag", "perhaps_sandbag", "PerhapsSandbag", "Perhaps Sandbag", "Perhaps Sandbag",
         "9a4d7c12-6e11-4f83-a9b2-71c80f2e4101", pb_sprites, pb_pa, pb_stock, pb_costumes, None),
        ("sandbag Command Bag", "commandbag", "CommandBag", "Command Bag", "Project Sandbag",
         "43262bc7-fn4d-4243-b04a-24vbh23589fd", cmd_sprites, cmd_pa, cmd_stock, COMMAND_COSTUMES, sounds.get("commandbag")),
        ("sandbag Milk Bag", "milkbag", "MilkBag", "Milk Bag", "Project Sandbag",
         "43262ac7-fn7d-4213-b84a-29vgh23559sd", milk_sprites, milk_pa, milk_stock, MILK_COSTUMES, sounds.get("milkbag")),
    ]

    ri_entries = []
    for folder_name, cid, cls_pref, dname, creator, guid, sprites, pa, stock, costumes, mp3 in specs:
        pa_bytes = build_echo_folder(folder_name, cid, cls_pref, dname, creator, guid,
                                     vanilla_swf, sprites, pa, stock, costumes, mp3)
        ri_entries.append({
            "Id": cid,
            "DisplayName": dname,
            "FolderRelative": f"expansions/character/{folder_name}",
            "SelectChipRelative": f"expansions/character/{folder_name}/assets/select.png",
            "CharselectChipRelative": f"expansions/character/{folder_name}/assets/charselect.png",
            "FighterRelative": f"expansions/character/{folder_name}/{cid}.swf",
            "StampPresent": True,
            "IsV9b": False,
            "HighColor": False,
            "IsEcho": True,
            "ChipBytes": pa_bytes,
        })

    update_roster_index(ri_entries)

    # Turn off old global perhaps_sandbag toggle so Default Sandbag stays clean vanilla
    pb_state = os.path.join(TEST_SHELL, "data", "ssf2mm", "perhaps_sandbag", "enabled.json")
    if os.path.isdir(os.path.dirname(pb_state)):
        with open(pb_state, "w", encoding="utf-8") as fp:
            json.dump({"enabled": False}, fp)
        print("Set data/ssf2mm/perhaps_sandbag/enabled.json -> false (now an echo alt on Jump!)")


if __name__ == "__main__":
    main()
