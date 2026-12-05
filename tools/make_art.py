#!/usr/bin/env python3
"""Generate OctoCompass art: media/arrow.tga and media/pin.tga.

Python standard library only. Output is uncompressed 32-bit BGRA TGA,
64x64, top-left origin, 8 alpha bits. Shapes are white/grey so the addon
can tint them with SetVertexColor. Everything is drawn inside the inscribed
circle so the arrow survives rotation via texture coordinates.
"""
import math
import os
import struct

SIZE = 64
SS = 4  # supersamples per axis


def inside_poly(px, py, poly):
    hit = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def coverage(test, x, y):
    n = 0
    for sy in range(SS):
        for sx in range(SS):
            if test(x + (sx + 0.5) / SS, y + (sy + 0.5) / SS):
                n += 1
    return n / (SS * SS)


def shrink(poly, factor, cx, cy):
    return [(cx + (x - cx) * factor, cy + (y - cy) * factor) for x, y in poly]


def arrow_pixel(x, y):
    # Broad arrowhead pointing up with a notched tail.
    outer = [(32, 5), (53, 50), (32, 40), (11, 50)]
    inner = shrink(outer, 0.78, 32, 34)
    a = coverage(lambda u, v: inside_poly(u, v, outer), x, y)
    w = coverage(lambda u, v: inside_poly(u, v, inner), x, y)
    shade = 70 + int(185 * w)  # dark rim, white body
    return shade, shade, shade, int(255 * a)


def pin_pixel(x, y):
    # Round pin: dark ring, white disc, small dark centre dot.
    def r(u, v):
        return math.hypot(u - 32, v - 32)
    a = coverage(lambda u, v: r(u, v) <= 27, x, y)
    body = coverage(lambda u, v: r(u, v) <= 23, x, y)
    dot = coverage(lambda u, v: r(u, v) <= 6, x, y)
    shade = 60 + int(195 * body) - int(150 * dot)
    return shade, shade, shade, int(255 * a)


def icon_pixel(x, y):
    # Compass rose: gold disc, dark rim, red north needle, white south needle.
    r = math.hypot(x + 0.5 - 32, y + 0.5 - 32)
    a = coverage(lambda u, v: math.hypot(u - 32, v - 32) <= 30, x, y)
    north = coverage(lambda u, v: inside_poly(u, v, [(32, 6), (39, 32), (25, 32)]), x, y)
    south = coverage(lambda u, v: inside_poly(u, v, [(32, 58), (39, 32), (25, 32)]), x, y)
    if north > 0:
        return 200, 40, 30, int(255 * a)
    if south > 0:
        return 235, 235, 235, int(255 * a)
    rim = r > 26
    base = (90, 70, 30) if rim else (205, 165, 70)
    return base[0], base[1], base[2], int(255 * a)


def write_tga(path, pixel):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0,
                         SIZE, SIZE, 32, 0x28)
    data = bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b, a = pixel(x, y)
            data += bytes((b, g, r, a))
    with open(path, "wb") as fh:
        fh.write(header + bytes(data))


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "media")
    os.makedirs(root, exist_ok=True)
    write_tga(os.path.join(root, "arrow.tga"), arrow_pixel)
    write_tga(os.path.join(root, "pin.tga"), pin_pixel)
    write_tga(os.path.join(root, "icon.tga"), icon_pixel)


if __name__ == "__main__":
    main()
