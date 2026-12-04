"""Draw the white alpha masks of the beacon (Shared/Media/Beacon*.tga); the module tints them.

Run again after changing a shape: python3 tools/beacon_textures.py
"""
import math
import struct
from pathlib import Path

MEDIA = Path(__file__).resolve().parent.parent / "Shared" / "Media"


def clamp(value):
    return max(0.0, min(1.0, value))


def save(name, width, height, alpha):
    # Uncompressed 32-bit TGA, rows stored top to bottom (descriptor bit 5), 8 alpha bits.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    pixels = bytearray()
    for y in range(height):
        for x in range(width):
            a = round(clamp(alpha(x + .5, y + .5)) * 255)
            pixels += bytes((255, 255, 255, a))
    (MEDIA / name).write_bytes(header + bytes(pixels))


def smooth(edge0, edge1, value):
    t = clamp((value - edge0) / (edge1 - edge0))
    return t * t * (3 - 2 * t)


def beam(x, y):
    # Soft column of light: bright core, wide falloff, fading out towards the top.
    dx = abs(x - 32) / 32
    across = math.exp(-(dx / .30) ** 2) * .75 + math.exp(-(dx / .07) ** 2) * .25
    height = (256 - y) / 256  # 0 at the pin (bottom row), 1 at the top
    along = (1 - smooth(0, .95, height)) ** 1.3 * smooth(0, .03, 1 - height)
    return across * along


def glow(x, y):
    r = math.hypot(x - 64, y - 64) / 64
    return (1 - smooth(0, 1, r)) ** 2


def ring(x, y):
    r = math.hypot(x - 64, y - 64)
    return 1 - smooth(2.2, 3.6, abs(r - 56))


def diamond(x, y):
    d = (abs(x - 32) + abs(y - 32)) / 32
    return 1 - smooth(.90, .97, d)


def diamond_edge(x, y):
    d = (abs(x - 32) + abs(y - 32)) / 32
    return (1 - smooth(.90, .97, d)) * smooth(.74, .81, d)


def chevron(x, y):
    # Upward pointing chevron: two strokes meeting at the top.
    px, py = (x - 32) / 32, (y - 32) / 32
    stroke = abs(py + .25 - abs(px) * 1.1) * 32
    inside = 1 - smooth(.62, .70, abs(px))
    return (1 - smooth(4.0, 5.5, stroke)) * inside


if __name__ == "__main__":
    save("BeaconBeam.tga", 64, 256, beam)
    save("BeaconGlow.tga", 128, 128, glow)
    save("BeaconRing.tga", 128, 128, ring)
    save("BeaconDiamond.tga", 64, 64, diamond)
    save("BeaconDiamondEdge.tga", 64, 64, diamond_edge)
    save("BeaconChevron.tga", 64, 64, chevron)
