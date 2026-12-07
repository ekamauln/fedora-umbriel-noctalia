#!/usr/bin/env python3
"""Wallpaper MangaLofi: malam espresso dengan cahaya lampu amber & kabut lavender.
Murni stdlib (zlib/struct) — tidak butuh Pillow/ImageMagick.
Pemakaian: gen-wallpaper.py <output.png> [lebar] [tinggi]"""
import math, random, struct, sys, zlib

out = sys.argv[1]
W = int(sys.argv[2]) if len(sys.argv) > 2 else 1920
H = int(sys.argv[3]) if len(sys.argv) > 3 else 1080

def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

BASE_TOP, BASE_BOT = hexrgb("#1a1724"), hexrgb("#0e0d14")
AMBER, LAV = hexrgb("#e28743"), hexrgb("#b39ddb")

# sumber cahaya: (cx, cy, radius relatif lebar, kekuatan, warna)
lights = [
    (0.80, 0.86, 0.60, 0.55, AMBER),   # lampu meja hangat, kanan-bawah
    (0.18, 0.15, 0.55, 0.20, LAV),     # kabut lavender, kiri-atas
]

random.seed(45)
stars = {}
for _ in range(int(W * H / 14000)):
    x, y = random.randrange(W), random.randrange(int(H * 0.6))
    stars[(x, y)] = random.uniform(0.25, 0.7)

raw = bytearray()
dx2 = [[(x / W - cx) ** 2 for x in range(W)] for (cx, _, _, _, _) in lights]
for y in range(H):
    t = y / (H - 1)
    base = [BASE_TOP[i] * (1 - t) + BASE_BOT[i] * t for i in range(3)]
    dy2 = [((y / H - cy) * (H / W)) ** 2 for (_, cy, _, _, _) in lights]
    raw.append(0)  # filter: None
    for x in range(W):
        r, g, b = base
        for k, (_, _, rad, strength, col) in enumerate(lights):
            d = math.sqrt(dx2[k][x] + dy2[k]) / rad
            if d < 1:
                a = (1 - d) ** 2 * strength
                r += (col[0] - r) * a; g += (col[1] - g) * a; b += (col[2] - b) * a
        # vinyet halus
        vx, vy = x / W - 0.5, y / H - 0.5
        v = 1 - min(0.35, (vx * vx + vy * vy) * 0.7)
        r *= v; g *= v; b *= v
        s = stars.get((x, y))
        if s:
            r += (243 - r) * s; g += (240 - g) * s; b += (247 - b) * s
        n = random.random() * 2 - 1  # grain anti-banding
        raw.append(max(0, min(255, int(r + n))))
        raw.append(max(0, min(255, int(g + n))))
        raw.append(max(0, min(255, int(b + n))))

def chunk(tag, data):
    c = struct.pack(">I", len(data)) + tag + data
    return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
       + chunk(b"IEND", b""))
with open(out, "wb") as f:
    f.write(png)
print(f"wallpaper ditulis: {out} ({W}x{H})")
