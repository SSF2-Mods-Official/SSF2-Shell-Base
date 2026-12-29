#!/usr/bin/env python3
"""
Reusable Wavefront OBJ + MTL + PNGs -> glTF 2.0 Binary (.glb) converter for SSF2 Mesh3D.
Zero external dependencies (pure Python 3 stdlib).
"""
import argparse, json, math, os, pathlib, struct, sys

def parse_mtl(mtl_path: pathlib.Path):
    mats = {}
    cur = None
    if not mtl_path or not mtl_path.exists():
        return mats
    for raw in mtl_path.read_text("utf-8", errors="ignore").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 1)
        key = parts[0].lower()
        val = parts[1].strip() if len(parts) > 1 else ""
        if key == "newmtl":
            cur = {"kd": [1.0, 1.0, 1.0], "d": 1.0, "map_kd": None, "map_d": None}
            mats[val] = cur
        elif cur is not None:
            if key == "kd":
                nums = [float(x) for x in val.split()[:3]]
                if len(nums) == 3:
                    cur["kd"] = nums
            elif key == "d":
                try: cur["d"] = float(val.split()[0])
                except: pass
            elif key == "tr":
                try: cur["d"] = 1.0 - float(val.split()[0])
                except: pass
            elif key == "map_kd":
                # Take last token (handles options like -s/-o)
                cur["map_kd"] = val.split()[-1].strip('"')
            elif key == "map_d":
                cur["map_d"] = val.split()[-1].strip('"')
    return mats

def png_has_alpha(data: bytes) -> bool:
    # Check PNG IHDR color type (byte 25): 4 = gray+alpha, 6 = RGBA; or tRNS chunk
    if len(data) >= 26 and data[:8] == b"\x89PNG\r\n\x1a\n":
        ctype = data[25]
        if ctype in (4, 6):
            return True
        if b"tRNS" in data[:4096]:
            return True
    return False

def convert_obj_to_glb(obj_path: pathlib.Path, out_glb: pathlib.Path,
                       center_xyz=(0.0, 0.0, 0.0), scale=1.0,
                       clip_radius=0.0, double_sided=True, exclude_mtls=None):
    exclude_set = set(exclude_mtls or [])
    tex_dir = obj_path.parent
    mtls = {}
    positions = []
    normals = []
    uvs = []
    # mat_name -> list of (p, n, uv) triangles
    mat_prims = {}
    cur_mtl = "__default__"

    for raw in obj_path.read_text("utf-8", errors="ignore").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("mtllib "):
            mtl_name = line[7:].strip()
            mtls.update(parse_mtl(tex_dir / mtl_name))
        elif line.startswith("v "):
            p = line.split()
            x = (float(p[1]) - center_xyz[0]) * scale
            y = (float(p[2]) - center_xyz[1]) * scale
            z = (float(p[3]) - center_xyz[2]) * scale
            positions.append((x, y, z))
        elif line.startswith("vn "):
            p = line.split()
            normals.append((float(p[1]), float(p[2]), float(p[3])))
        elif line.startswith("vt "):
            p = line.split()
            # Flip V from OBJ (bottom-up) to glTF (top-down)
            uvs.append((float(p[1]), 1.0 - float(p[2])))
        elif line.startswith("usemtl "):
            cur_mtl = line[7:].strip()
        elif line.startswith("f "):
            toks = line.split()[1:]
            if len(toks) < 3:
                continue
            face = []
            for tok in toks:
                sp = tok.split("/")
                vi = int(sp[0])
                vi = vi - 1 if vi > 0 else len(positions) + vi
                ti = -1
                if len(sp) > 1 and sp[1]:
                    ti = int(sp[1])
                    ti = ti - 1 if ti > 0 else len(uvs) + ti
                ni = -1
                if len(sp) > 2 and sp[2]:
                    ni = int(sp[2])
                    ni = ni - 1 if ni > 0 else len(normals) + ni
                face.append((vi, ti, ni))
            if clip_radius > 0:
                if any(abs(positions[vi][0]) > clip_radius or abs(positions[vi][2]) > clip_radius for vi, _, _ in face):
                    continue
            tris = mat_prims.setdefault(cur_mtl, [])
            for k in range(1, len(face) - 1):
                tris.append((face[0], face[k], face[k + 1]))

    # Build glTF binary buffers
    bin_chunks = bytearray()
    buffer_views = []
    accessors = []
    images = []
    textures = []
    materials = []
    primitives = []

    def add_view(data_bytes: bytes, target=None):
        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        off = len(bin_chunks)
        bin_chunks.extend(data_bytes)
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(data_bytes)}
        if target is not None:
            bv["target"] = target
        idx = len(buffer_views)
        buffer_views.append(bv)
        return idx

    tex_cache = {}
    def get_tex_index(rel_name: str):
        if not rel_name:
            return -1, False
        key = rel_name.lower()
        if key in tex_cache:
            return tex_cache[key]
        cand = tex_dir / rel_name
        if not cand.exists():
            # Try stem + .png (common when MTL says .dds/.tga but folder has .png)
            cand = tex_dir / (pathlib.Path(rel_name).stem + ".png")
        if not cand.exists():
            # Try stripping leading underscore
            stem = pathlib.Path(rel_name).stem.lstrip("_")
            cand = tex_dir / (stem + ".png")
        if not cand.exists():
            tex_cache[key] = (-1, False)
            return -1, False
        raw = cand.read_bytes()
        has_a = png_has_alpha(raw)
        mime = "image/png" if cand.suffix.lower() == ".png" else "image/jpeg"
        bv_idx = add_view(raw)
        img_idx = len(images)
        images.append({"bufferView": bv_idx, "mimeType": mime})
        tex_idx = len(textures)
        textures.append({"source": img_idx})
        tex_cache[key] = (tex_idx, has_a)
        return tex_idx, has_a

    # Build materials + primitives
    total_tris = 0
    for mtl_name, tris in mat_prims.items():
        if not tris or mtl_name in exclude_set:
            continue
        mdef = mtls.get(mtl_name, {"kd": [1.0, 1.0, 1.0], "d": 1.0, "map_kd": None})
        tex_idx, has_a = get_tex_index(mdef.get("map_kd"))
        if tex_idx < 0:
            # Fallback: try material name as texture stem (e.g. _04dce949_dds -> 04dce949.png)
            guess = mtl_name.lstrip("_")
            if guess.endswith("_dds"):
                guess = guess[:-4]
            tex_idx, has_a = get_tex_index(guess + ".png")

        kd = mdef.get("kd", [1.0, 1.0, 1.0])
        alpha = max(0.0, min(1.0, float(mdef.get("d", 1.0))))
        # Use white baseColor when textured so dark OBJ Kd doesn't crush textures
        base_col = [1.0, 1.0, 1.0, alpha] if tex_idx >= 0 else [kd[0], kd[1], kd[2], alpha]
        mat_obj = {
            "name": mtl_name,
            "doubleSided": double_sided,
            "pbrMetallicRoughness": {
                "baseColorFactor": base_col,
                "metallicFactor": 0.0,
                "roughnessFactor": 0.9
            }
        }
        if tex_idx >= 0:
            mat_obj["pbrMetallicRoughness"]["baseColorTexture"] = {"index": tex_idx}
        if alpha < 0.99:
            mat_obj["alphaMode"] = "BLEND"
        elif has_a:
            mat_obj["alphaMode"] = "MASK"
            mat_obj["alphaCutoff"] = 0.25

        mat_idx = len(materials)
        materials.append(mat_obj)

        # Deduplicate vertices per primitive
        vert_map = {}
        p_list, n_list, u_list, idx_list = [], [], [], []
        p_min = [1e9, 1e9, 1e9]
        p_max = [-1e9, -1e9, -1e9]

        for tri in tris:
            # Compute flat fallback normal if missing
            p0, p1, p2 = positions[tri[0][0]], positions[tri[1][0]], positions[tri[2][0]]
            ex, ey, ez = p1[0]-p0[0], p1[1]-p0[1], p1[2]-p0[2]
            fx, fy, fz = p2[0]-p0[0], p2[1]-p0[1], p2[2]-p0[2]
            nx, ny, nz = ey*fz - ez*fy, ez*fx - ex*fz, ex*fy - ey*fx
            nl = math.sqrt(nx*nx + ny*ny + nz*nz)
            fn = (nx/nl, ny/nl, nz/nl) if nl > 1e-8 else (0.0, 1.0, 0.0)

            for vi, ti, ni in tri:
                key = (vi, ti, ni if ni >= 0 else -1)
                if ni < 0:
                    key = (vi, ti, round(fn[0], 3), round(fn[1], 3), round(fn[2], 3))
                out_i = vert_map.get(key)
                if out_i is None:
                    out_i = len(p_list)
                    vert_map[key] = out_i
                    pos = positions[vi]
                    nrm = normals[ni] if 0 <= ni < len(normals) else fn
                    uv = uvs[ti] if 0 <= ti < len(uvs) else (0.0, 0.0)
                    p_list.append(pos)
                    n_list.append(nrm)
                    u_list.append(uv)
                    for c in range(3):
                        if pos[c] < p_min[c]: p_min[c] = pos[c]
                        if pos[c] > p_max[c]: p_max[c] = pos[c]
                idx_list.append(out_i)
            total_tris += 1

        if not idx_list:
            continue

        pos_bytes = b"".join(struct.pack("<3f", *v) for v in p_list)
        nrm_bytes = b"".join(struct.pack("<3f", *v) for v in n_list)
        uv_bytes  = b"".join(struct.pack("<2f", *v) for v in u_list)
        ind_bytes = b"".join(struct.pack("<I", i) for i in idx_list)

        bv_pos = add_view(pos_bytes, 34962)
        bv_nrm = add_view(nrm_bytes, 34962)
        bv_uv  = add_view(uv_bytes, 34962)
        bv_ind = add_view(ind_bytes, 34963)

        acc_pos = len(accessors)
        accessors.append({"bufferView": bv_pos, "componentType": 5126, "count": len(p_list), "type": "VEC3", "min": p_min, "max": p_max})
        acc_nrm = len(accessors)
        accessors.append({"bufferView": bv_nrm, "componentType": 5126, "count": len(n_list), "type": "VEC3"})
        acc_uv = len(accessors)
        accessors.append({"bufferView": bv_uv, "componentType": 5126, "count": len(u_list), "type": "VEC2"})
        acc_ind = len(accessors)
        accessors.append({"bufferView": bv_ind, "componentType": 5125, "count": len(idx_list), "type": "SCALAR"})

        primitives.append({
            "attributes": {"POSITION": acc_pos, "NORMAL": acc_nrm, "TEXCOORD_0": acc_uv},
            "indices": acc_ind,
            "material": mat_idx
        })

    while len(bin_chunks) % 4 != 0:
        bin_chunks.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "ssf2-mesh3d-obj2glb"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": obj_path.stem}],
        "meshes": [{"name": obj_path.stem, "primitives": primitives}],
        "materials": materials,
        "textures": textures,
        "images": images,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_chunks)}]
    }

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
    out_glb.parent.mkdir(parents=True, exist_ok=True)
    with open(out_glb, "wb") as f:
        f.write(struct.pack("<3I", 0x46546C67, 2, total_len))
        f.write(struct.pack("<2I", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<2I", len(bin_chunks), 0x004E4942))
        f.write(bin_chunks)

    print(f"OK {out_glb} ({total_len/1024:.1f} KB) prims={len(primitives)} tris={total_tris} textures={len(textures)}")

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("obj", type=pathlib.Path)
    ap.add_argument("out", type=pathlib.Path)
    ap.add_argument("--center", nargs=3, type=float, default=[0.0, 0.0, 0.0])
    ap.add_argument("--scale", type=float, default=1.0)
    ap.add_argument("--clip-radius", type=float, default=0.0)
    ap.add_argument("--exclude-mtl", action="append", default=[])
    args = ap.parse_args()
    convert_obj_to_glb(args.obj, args.out, tuple(args.center), args.scale, args.clip_radius, True, args.exclude_mtl)
