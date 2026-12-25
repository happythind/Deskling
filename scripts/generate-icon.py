#!/usr/bin/env python3
"""
Generates a real macOS AppIcon.icns file (PNG-compressed ic07/ic08/ic09/ic10 chunks)
and AppIcon.png preview featuring Bloop, Deskling's original glowing mochi-sprite mascot.
Pure Python standard library (zero Pillow dependency required!).
"""
import math
import os
import struct
import zlib


def write_png(width: int, height: int, rgba_bytes: bytes) -> bytes:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)  # Filter type 0 (None)
        raw_rows.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw_rows), level=6)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def blend(dst, r, g, b, a):
    if a <= 0.0:
        return dst
    if a >= 1.0:
        return (r, g, b, 1.0)
    dr, dg, db, da = dst
    out_a = a + da * (1.0 - a)
    if out_a <= 1e-6:
        return (0.0, 0.0, 0.0, 0.0)
    out_r = (r * a + dr * da * (1.0 - a)) / out_a
    out_g = (g * a + dg * da * (1.0 - a)) / out_a
    out_b = (b * a + db * da * (1.0 - a)) / out_a
    return (out_r, out_g, out_b, out_a)


def smoothstep(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def render_icon(size: int) -> bytes:
    buf = bytearray(size * size * 4)
    inv = 1.0 / size

    for py in range(size):
        ny = (py + 0.5) * inv  # 0..1 top to bottom
        for px in range(size):
            nx = (px + 0.5) * inv
            col = (0.0, 0.0, 0.0, 0.0)

            # macOS squircle mask (centered at 0.5, 0.5)
            dx = abs(nx - 0.5) / 0.44
            dy = abs(ny - 0.5) / 0.44
            sq_dist = (dx ** 5.2 + dy ** 5.2) ** (1.0 / 5.2)
            bg_alpha = 1.0 - smoothstep(0.985, 1.015, sq_dist)
            if bg_alpha > 0.0:
                # Deep midnight-sky to cozy indigo-teal gradient
                t = ny
                br = 0.09 + 0.10 * t
                bg = 0.14 + 0.28 * (1.0 - abs(t - 0.65))
                bb = 0.30 + 0.26 * (1.0 - t * 0.5)
                # Subtle top highlight glow
                glow = max(0.0, 1.0 - math.hypot(nx - 0.5, ny - 0.22) * 1.45)
                br = min(1.0, br + glow * 0.12)
                bg = min(1.0, bg + glow * 0.24)
                bb = min(1.0, bb + glow * 0.28)
                col = blend(col, br, bg, bb, bg_alpha)

                # Mini window ledge bar at bottom inside icon
                if 0.16 < nx < 0.84 and 0.72 < ny < 0.82:
                    col = blend(col, 0.96, 0.98, 1.0, 0.20 * bg_alpha)
                if 0.16 < nx < 0.84 and 0.72 < ny < 0.745:
                    col = blend(col, 0.55, 0.88, 1.0, 0.55 * bg_alpha)

                # Soft mascot aura glow
                aura = max(0.0, 1.0 - math.hypot(nx - 0.5, ny - 0.53) * 2.5)
                col = blend(col, 0.48, 0.88, 1.0, aura * 0.38 * bg_alpha)

                # Bloop squishy mochi body
                bx = (nx - 0.50) / 0.23
                by = (ny - 0.56) / 0.195
                bdist = (abs(bx) ** 2.6 + abs(by) ** 2.6) ** (1.0 / 2.6)
                body_a = 1.0 - smoothstep(0.97, 1.03, bdist)
                if body_a > 0.0:
                    shade = 0.92 + 0.08 * (1.0 - ny)
                    col = blend(col, 0.86 * shade, 0.97 * shade, 1.0, body_a)

                # Glowing golden sprout bulb on top
                bulb_d = math.hypot(nx - 0.50, ny - 0.285)
                bulb_a = 1.0 - smoothstep(0.045, 0.056, bulb_d)
                if bulb_a > 0.0:
                    col = blend(col, 1.0, 0.86, 0.30, bulb_a)
                # Sprout stem
                if abs(nx - 0.50) < 0.014 and 0.32 < ny < 0.38:
                    col = blend(col, 0.42, 0.80, 0.95, 1.0)

                # Rosy cheeks
                for cx in (0.385, 0.615):
                    cd = math.hypot((nx - cx) / 0.042, (ny - 0.595) / 0.026)
                    ca = (1.0 - smoothstep(0.7, 1.1, cd)) * 0.65
                    col = blend(col, 1.0, 0.52, 0.68, ca)

                # Cute glossy kawaii eyes
                for ex in (0.435, 0.565):
                    ed = math.hypot((nx - ex) / 0.032, (ny - 0.545) / 0.038)
                    ea = 1.0 - smoothstep(0.85, 1.08, ed)
                    col = blend(col, 0.10, 0.12, 0.18, ea)
                    # Eye sparkle
                    sd = math.hypot(nx - (ex - 0.010), ny - 0.533)
                    sa = 1.0 - smoothstep(0.008, 0.014, sd)
                    col = blend(col, 1.0, 1.0, 1.0, sa)

                # Cute tiny smile arc
                sx = nx - 0.50
                sy = ny - 0.595
                if abs(sx) < 0.035 and sy > 0.0:
                    arc_err = abs(math.hypot(sx, sy) - 0.028)
                    smile_a = 1.0 - smoothstep(0.005, 0.011, arc_err)
                    col = blend(col, 0.16, 0.18, 0.24, smile_a)

            idx = (py * size + px) * 4
            buf[idx] = int(max(0, min(255, round(col[0] * 255))))
            buf[idx + 1] = int(max(0, min(255, round(col[1] * 255))))
            buf[idx + 2] = int(max(0, min(255, round(col[2] * 255))))
            buf[idx + 3] = int(max(0, min(255, round(col[3] * 255))))

    return write_png(size, size, bytes(buf))


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    res_dir = os.path.join(root, "Resources")
    os.makedirs(res_dir, exist_ok=True)

    # Pack standard macOS PNG-based ICNS chunks: ic07 (128), ic08 (256), ic09 (512)
    chunks = bytearray()
    for tag, px in [(b"ic07", 128), (b"ic08", 256), (b"ic09", 512)]:
        png_data = render_icon(px)
        chunks.extend(tag)
        chunks.extend(struct.pack(">I", len(png_data) + 8))
        chunks.extend(png_data)
        if px == 256:
            with open(os.path.join(res_dir, "AppIcon.png"), "wb") as f:
                f.write(png_data)

    icns = b"icns" + struct.pack(">I", len(chunks) + 8) + bytes(chunks)
    icns_path = os.path.join(res_dir, "AppIcon.icns")
    with open(icns_path, "wb") as f:
        f.write(icns)
    print(f"Generated {icns_path} ({len(icns)} bytes)")


if __name__ == "__main__":
    main()
