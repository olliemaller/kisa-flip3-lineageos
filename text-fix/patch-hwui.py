"""Mali-400 text fix: nudge the letter-sheet coordinates off exact pixel edges in LineageOS 17.1's libhwui.so.
Usage: python3 -I patch-hwui.py in.so out.so 0.2|-0.2   (length-preserving; only edits Skia's text shader source strings)"""
import sys
src, dst, nudge = sys.argv[1], sys.argv[2], float(sys.argv[3])
d = open(src, "rb").read(); size = len(d)
edits = {
    "float2 unormTexCoords = floor(0.5*indexTexCoords);": "float2 uTxC = floor(0.5*indexTexCoords);",
    "float2 diff = indexTexCoords - 2.0*unormTexCoords;": "float2 diff = indexTexCoords - 2.0*uTxC;",
    "float2 unormTexCoords = float2(signedCoords.x/2, signedCoords.y/2);": "float2 uTxC = float2(signedCoords.x/2, signedCoords.y/2);",
    "%s = unormTexCoords * %s;": "%%s = (uTxC%+.1f) * %%s;" % nudge,
    "%s = unormTexCoords;": "%s = uTxC;",
}
for old, new in edits.items():
    o = b"\0" + old.encode() + b"\0"
    assert d.count(o) == 1, old
    assert len(new) <= len(old)
    d = d.replace(o, b"\0" + new.ljust(len(old)).encode() + b"\0")
assert len(d) == size and b"unormTexCoords" not in d
open(dst, "wb").write(d)
