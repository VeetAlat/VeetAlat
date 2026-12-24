#!/usr/bin/env python3
"""Generates the AI News launcher icon as per-size PNGs, in the shape of
Sailfish OS's own launcher icons: a badge edge to edge with a square
top-left corner and three round ones, an inset rim, soft gradients and one
bold symbol. The symbol is a speech bubble (a forum) holding three linked
dots (a tiny neural network having a thoughtful conversation). It uses
neither forum's logo.

Only Pillow is needed. Run:  python3 icons/make-icon.py
"""
import os

from PIL import Image, ImageDraw

NAME = "ainews"
SIZES = (86, 108, 128, 172)
SS = 6                                  # drawn this much larger, for smooth edges
S = 172 * SS
INSET = round(172 * 0.128) * SS
CORNERS = (False, True, True, True)     # top-left square, the rest round
RADIUS = int(S * 0.30)

RIM = ((0x6a, 0x4f, 0xd8), (0x2c, 0x1f, 0x7a))
PANEL = ((0x8a, 0x70, 0xf0), (0x4b, 0x37, 0xb4))
BUBBLE = (0xfb, 0xf6, 0xe8)
LINK = (0x7d, 0x66, 0xd8)
DOT = (0x3a, 0x2a, 0x96)
SPARK = (0xf0, 0xa8, 0x30)


def gradient(top, bottom):
    strip = Image.new("RGB", (1, S))
    for y in range(S):
        t = y / (S - 1)
        strip.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return strip.resize((S, S))


def badge(inset, radius):
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [inset, inset, S - 1 - inset, S - 1 - inset], radius=radius, fill=255, corners=CORNERS)
    return mask


def build():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    img.paste(gradient(*RIM), (0, 0), badge(0, RADIUS))
    img.paste(gradient(*PANEL), (0, 0), badge(INSET, max(RADIUS - INSET, int(S * 0.04))))
    d = ImageDraw.Draw(img)

    def at(x, y):
        return int(S * x), int(S * y)

    # The bubble and its tail.
    d.rounded_rectangle([*at(0.21, 0.235), *at(0.79, 0.665)], radius=int(S * 0.11), fill=BUBBLE)
    d.polygon([at(0.33, 0.62), at(0.52, 0.62), at(0.335, 0.80)], fill=BUBBLE)

    # Three dots, linked.
    dots = [(0.345, 0.525, 0.052, DOT), (0.50, 0.355, 0.060, SPARK), (0.655, 0.525, 0.052, DOT)]
    for i in range(3):
        a, b = dots[i], dots[(i + 1) % 3]
        d.line([at(a[0], a[1]), at(b[0], b[1])], fill=LINK, width=int(S * 0.026))
    for x, y, r, colour in dots:
        d.ellipse([*at(x - r, y - r), *at(x + r, y + r)], fill=colour)
    return img


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    master = build()
    for n in SIZES:
        folder = os.path.join(here, f"{n}x{n}")
        os.makedirs(folder, exist_ok=True)
        master.resize((n, n), Image.LANCZOS).save(os.path.join(folder, f"{NAME}.png"))
