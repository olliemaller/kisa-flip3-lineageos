"""Turns the LineageOS image into one that fits the Flip 3's system partition.
Usage: python3 prepare-image.py lineage.img system-flash.img   (after unpacking the .xz)
It expands the sparse image, then keeps the ext4 filesystem and leaves off the AVB data after it,
which this phone never checks (its fstab has no verify or avb flag for /system)."""
import struct, sys
PARTITION = 1277952 * 1024
src, dst = sys.argv[1:]
with open(src, "rb") as f, open(dst, "wb") as o:
    magic, _, _, fh, ch, bs, total, n, _ = struct.unpack("<IHHHHIIII", f.read(28))
    assert magic == 0xED26FF3A, "not an Android sparse image"
    f.seek(fh); done = 0
    for _ in range(n):
        kind, _, count, _ = struct.unpack("<HHII", f.read(12)); f.seek(ch - 12, 1)
        if kind == 0xCAC1:
            left = count * bs
            while left:
                b = f.read(min(left, 1 << 22)); assert b, "file is cut short"
                o.write(b); left -= len(b)
        elif kind == 0xCAC2:
            fill = f.read(4) * (bs // 4)
            for _ in range(count): o.write(fill)
        elif kind == 0xCAC3: o.seek(count * bs, 1)
        elif kind == 0xCAC4: f.read(4); continue
        else: raise SystemExit("unknown chunk " + hex(kind))
        done += count
    assert done == total; o.truncate(total * bs)
with open(dst, "r+b") as f:
    f.seek(1024); sb = f.read(1024)
    assert sb[56:58] == b"\x53\xef", "no ext4 filesystem found"
    size = struct.unpack("<I", sb[4:8])[0] * (1024 << struct.unpack("<I", sb[24:28])[0])
    f.truncate(size)
print(size, "bytes,", "fits with %.1f MB spare" % ((PARTITION - size) / 1048576) if size <= PARTITION else "TOO BIG: do not flash")
sys.exit(size > PARTITION)
