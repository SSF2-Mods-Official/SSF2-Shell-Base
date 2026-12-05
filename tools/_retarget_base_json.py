"""Recompute base.json target hashes from applied patches (same tree as build)."""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import shellbase as sb  # noqa: E402


def retarget(eng_root: Path, vanilla: Path, n2f_path: Path) -> None:
    work = sb.reset_dir(ROOT / "work" / "retarget")
    n2f = sb.N2f(n2f_path, work)
    meta = json.loads((eng_root / "base.json").read_text(encoding="utf-8"))
    base, _ = sb.vanilla_base(n2f, vanilla, work)
    tree = {}
    for rel, text in base.items():
        if rel in meta["removed"]:
            continue
        p = eng_root / "patches" / (rel + ".patch")
        tree[rel] = sb.apply_patch(text, sb.read_utf8(p), rel) if p.exists() else text
    added_dir = eng_root / "added"
    if added_dir.is_dir():
        for f in sorted(added_dir.rglob("*.as")):
            tree[f.relative_to(added_dir).as_posix()] = sb.read_utf8(f)
    old = meta.get("target", {})
    new = {r: sb.sha256_text(t) for r, t in tree.items()}
    changed = sorted(r for r in new if old.get(r) != new[r])
    missing = sorted(r for r in old if r not in new)
    extra = sorted(r for r in new if r not in old)
    meta["target"] = new
    (eng_root / "base.json").write_text(json.dumps(meta, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print(f"{eng_root.name[:12]} changed={len(changed)} missing={len(missing)} extra={len(extra)}")
    for r in changed[:30]:
        print("  ", r)


def main() -> None:
    vanilla_env = os.environ.get("SSF2_VANILLA")
    n2f_env = os.environ.get("SSF2_NEXT2FLASH")
    if not vanilla_env or not n2f_env:
        print("skip: set SSF2_VANILLA and SSF2_NEXT2FLASH")
        return
    vanilla = Path(vanilla_env)
    n2f = Path(n2f_env)
    vsha = sb.sha256_bytes((vanilla / "SSF2.swf").read_bytes())
    eng = sb.engine_for(vsha)
    retarget(eng, vanilla, n2f)
    # Keep engine2 installer pin in sync when it shares the same sha
    eng2 = ROOT / "patches" / "engine2"
    meta2 = json.loads((eng2 / "base.json").read_text(encoding="utf-8"))
    if meta2.get("vanilla_ssf2_sha256") == vsha:
        # Copy target from variant for files that exist in both trees after same apply would be hard;
        # instead re-apply from engine2 patches/added.
        retarget(eng2, vanilla, n2f)


if __name__ == "__main__":
    main()
