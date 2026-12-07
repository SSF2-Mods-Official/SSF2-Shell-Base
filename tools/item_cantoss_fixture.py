"""Fails if sealed Item has no CanToss, or toToss still reads a missing Item property."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ITEM_PATCH = ROOT / "patches/overrides/installer-32/com.mcleodgaming.ssf2.items.Item.as.patch"
CHAR_PATCH = ROOT / "patches/overrides/installer-32/com.mcleodgaming.ssf2.engine.Character.as.patch"
ITEM_AS = Path(r"C:\Users\glwex\Documents\GitHub\expansions\decompiled\engine2\scripts\com\mcleodgaming\ssf2\items\Item.as")
CHAR_AS = Path(r"C:\Users\glwex\Documents\GitHub\expansions\decompiled\engine2\scripts\com\mcleodgaming\ssf2\engine\Character.as")


def getters(text):
    return set(re.findall(r"function get (\w+)\s*\(", text))


def to_toss_body(text):
    m = re.search(r"function toToss\b", text)
    if not m:
        raise SystemExit("toToss not found")
    start = text.rfind("public function toToss", 0, m.end() + 1)
    if start < 0:
        start = m.start()
    nxt = text.find("public function ", start + 10)
    return text[start:nxt if nxt > 0 else None]


def main():
    item_patch = ITEM_PATCH.read_text(encoding="utf-8")
    char_patch = CHAR_PATCH.read_text(encoding="utf-8")
    if "function get CanToss()" not in item_patch:
        raise SystemExit("Item patch has no CanToss getter")
    if "m_item.CanToss" in char_patch:
        raise SystemExit("toToss patch still reads m_item.CanToss")
    known = getters(ITEM_AS.read_text(encoding="utf-8"))
    known.add("CanToss")
    body = to_toss_body(CHAR_AS.read_text(encoding="utf-8"))
    reads = set(re.findall(r"m_item\.(\w+)", body))
    missing = sorted(p for p in reads if p not in known)
    if missing:
        raise SystemExit("toToss reads missing Item properties: " + ",".join(missing))
    print("OK cantoss getters=%d reads=%s" % (len(known), ",".join(sorted(reads))))


if __name__ == "__main__":
    main()
