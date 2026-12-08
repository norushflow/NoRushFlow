#!/usr/bin/env python3
"""Draws the shape textures of Aurora Kompakt (own work, no foreign art):

  Cut-Corner.tga    64x64    top left corner tile of a plate with a cut corner (solid where the plate is)
  Octagon-Mask.tga  128x128  octagon mask for item icons (alpha only matters)
  Octagon-Ring.tga  128x128  one-pixel-ish octagon outline, tinted in code
  Glyph-<name>.tga  128x128  the chat symbols (bubble, channels, contacts, mic, headset, up, down, bottom, close):
                             white on transparent, round caps and joins, smooth edges; tinted in code. The lines
                             come from Shape.GLYPHS in Retail/Modules/Kompakt/Shape.lua (24 x 24 unit button,
                             x right, y up from the centre), so the drawing stays the single source.

White with an alpha channel, 32 bit uncompressed TGA, anti-aliased (shapes by 4x4 supersampling, glyphs drawn
at 8x and reduced). Needs Pillow for the glyphs. Run from the repository root:  python3 tools/make-shapes.py
"""
import re
import struct
from pathlib import Path

OUT = Path("Retail/Media")
SS = 4
GLYPH_PX = 128
GLYPH_UNITS = 24.0
GLYPH_WIDTH = 2.1   # line width in units of the 24 unit button
GLYPH_SCALE = 1.35  # the drawing lists are small; the texture draws them larger
SMOOTH = {"bubble", "contacts", "headset", "mic"}  # rounded corners (Chaikin), the rest stays sharp


def tga(path, size, alpha_at):
    rows = []
    for y in range(size):
        row = bytearray()
        for x in range(size):
            hit = 0
            for sy in range(SS):
                for sx in range(SS):
                    if alpha_at((x + (sx + .5) / SS) / size, (y + (sy + .5) / SS) / size):
                        hit += 1
            a = round(255 * hit / (SS * SS))
            row += bytes((255, 255, 255, a))  # B G R A
        rows.append(bytes(row))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)  # top-left origin, 8 alpha bits
    path.write_bytes(header + b"".join(rows))


def write_tga(path, size, rgba):
    """rgba: bytes of size*size*4 (R, G, B, A), top row first."""
    rows = bytearray()
    for i in range(0, len(rgba), 4):
        r, g, b, a = rgba[i:i + 4]
        rows += bytes((b, g, r, a))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    path.write_bytes(header + bytes(rows))


def read_glyphs():
    """The line lists of Shape.GLYPHS: {name: [(x1, y1, x2, y2), ...]}."""
    text = Path("Retail/Modules/Kompakt/Shape.lua").read_text(encoding="utf-8")
    start = text.index("Shape.GLYPHS = {")
    depth, end = 0, start
    for index in range(text.index("{", start), len(text)):
        depth += text[index] == "{"
        depth -= text[index] == "}"
        if depth == 0:
            end = index
            break
    body = text[text.index("{", start) + 1:end]
    glyphs = {}
    position = 0
    while True:
        match = re.compile(r"^[ \t]*(\w+)\s*=\s*\{", re.M).search(body, position)
        if not match:
            break
        depth, index = 1, match.end()
        while depth:
            depth += body[index] == "{"
            depth -= body[index] == "}"
            index += 1
        block = body[match.end():index - 1]
        number = r"(-?[\d.]+)"
        found = re.findall(r"\{\s*" + number + r"\s*,\s*" + number + r"\s*,\s*" + number + r"\s*,\s*" + number + r"\s*\}", block)
        glyphs[match.group(1)] = [tuple(float(v) for v in line) for line in found]
        position = index
    return glyphs


def chains(lines):
    """Joins consecutive segments that share an end point into polylines."""
    result = []
    for x1, y1, x2, y2 in lines:
        if result and result[-1][-1] == (x1, y1):
            result[-1].append((x2, y2))
        else:
            result.append([(x1, y1), (x2, y2)])
    return result


def chaikin(points, rounds=3):
    closed = points[0] == points[-1]
    for _ in range(rounds):
        cut = []
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            cut += [(.75 * ax + .25 * bx, .75 * ay + .25 * by), (.25 * ax + .75 * bx, .25 * ay + .75 * by)]
        points = cut + [cut[0]] if closed else [points[0]] + cut + [points[-1]]
    return points


def draw_glyph(path, lines, smooth=False):
    from PIL import Image, ImageDraw
    if smooth:
        lines = [(a[0], a[1], b[0], b[1]) for chain in chains(lines) for a, b in zip(*(lambda c: (c, c[1:]))(chaikin(chain)))]
    big = 8
    side = GLYPH_PX * big
    unit = side / GLYPH_UNITS
    mask = Image.new("L", (side, side), 0)
    draw = ImageDraw.Draw(mask)
    width = GLYPH_WIDTH * unit
    radius = width / 2

    def point(x, y):
        return side / 2 + x * GLYPH_SCALE * unit, side / 2 - y * GLYPH_SCALE * unit

    for x1, y1, x2, y2 in lines:
        a, b = point(x1, y1), point(x2, y2)
        draw.line([a, b], fill=255, width=round(width))
        for cx, cy in (a, b):  # round caps and joins
            draw.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=255)
    small = mask.resize((GLYPH_PX, GLYPH_PX), Image.LANCZOS)
    alpha = small.tobytes()
    rgba = bytearray()
    for value in alpha:
        rgba += bytes((255, 255, 255, value))
    write_tga(path, GLYPH_PX, bytes(rgba))


def octagon(cut):
    def inside(u, v, shrink=0.0):
        # distance of the point to each cut edge, in the same units as u, v (0..1)
        c = cut + shrink * 1.4142
        return (u + v >= c + shrink * 0 and (1 - u) + v >= c and u + (1 - v) >= c and (1 - u) + (1 - v) >= c
                and shrink <= u <= 1 - shrink and shrink <= v <= 1 - shrink)
    return inside


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # Corner tile: the plate lies below/right of the line from (0,1) to (1,0).
    tga(OUT / "Cut-Corner.tga", 64, lambda u, v: u + v >= 1)
    cut = 0.20
    inside = octagon(cut)
    tga(OUT / "Octagon-Mask.tga", 128, lambda u, v: inside(u, v))
    thick = 0.03
    tga(OUT / "Octagon-Ring.tga", 128, lambda u, v: inside(u, v) and not inside(u, v, thick))
    for name, lines in read_glyphs().items():
        draw_glyph(OUT / f"Glyph-{name}.tga", lines, name in SMOOTH)


if __name__ == "__main__":
    main()
