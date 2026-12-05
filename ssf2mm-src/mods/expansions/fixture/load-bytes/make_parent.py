import pathlib
import sys

root = pathlib.Path(__file__).resolve().parents[5]
sys.path.insert(0, str(root))
import tools.shellbase as s

ver, head, tags = s.read_swf((root / "Build" / "data" / "engine" / "engine2.swf").read_bytes())
keep = [(code, data) for code, data in tags if code != 76]
out = pathlib.Path(__file__).resolve().parent / "parent.swf"
out.write_bytes(s.write_swf(ver, head, keep))
print("parent", out.stat().st_size)
