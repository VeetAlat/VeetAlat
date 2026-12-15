#!/usr/bin/env python3
"""Generates the SIM Reader launcher icon as per-size PNGs, following the
shape rules of Sailfish OS's own launcher icons:

- The badge fills the whole canvas, edge to edge.
- Circle-and-square corners: the top-left is nearly square, the other
  three are fully round (radius = half the icon). This is Jolla's own
  "circle and square" system.
- An inset rim: the same shape again, inset by ~12.8 %, concentric.
- Vertical gradients, a touch brighter at the top.
- One bold, flat symbol in the middle: a SIM card (with its cut corner)
  carrying a gold contact chip.

Only Pillow is needed (no SVG rasteriser on this box), so everything is
drawn directly and supersampled for clean edges.

Run:  python3 icons/make-icon.py
"""

from PIL import Image, ImageDraw

SIZES = (86, 108, 128, 172)
SS = 6                      # supersample factor for smooth edges
S = 172 * SS                # master canvas
INSET = round(172 * 0.128) * SS
CORNERS = (False, True, True, True)   # tl square, rest round
RADIUS = int(S * 0.30)   # generous round corners (drawable w/ mixed corners)

# -- palette ---------------------------------------------------------------
RIM_TOP   = (0x2f, 0x7a, 0xe6)   # bright blue
RIM_BOT   = (0x16, 0x3a, 0x8a)   # deep blue
PANEL_TOP = (0x4f, 0x97, 0xf0)   # lighter inner blue
PANEL_BOT = (0x27, 0x63, 0xc8)
CARD      = (0xfb, 0xf4, 0xe0)   # warm near-white SIM body
CARD_EDGE = (0xe4, 0xd8, 0xba)   # faint card outline
CHIP      = (0xe0, 0xa9, 0x3b)   # gold chip
CHIP_LINE = (0xfb, 0xf4, 0xe0)   # contact separators (= card colour)


def vgrad(w, h, top, bot):
    """A vertical gradient image, top colour at the top."""
    g = Image.new("RGB", (1, h))
    px = g.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        px[0, y] = tuple(round(top[i] + (bot[i] - top[i]) * t) for i in range(3))
    return g.resize((w, h))


def shape_mask(x, y, w, h, radius, corners):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle(
        [x, y, x + w, y + h], radius=radius, fill=255, corners=corners)
    return m


def build():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # outer badge
    outer = shape_mask(0, 0, S - 1, S - 1, RADIUS, CORNERS)
    img.paste(vgrad(S, S, RIM_TOP, RIM_BOT), (0, 0), outer)

    # inset rim (inner panel)
    inner_r = max(RADIUS - INSET, int(S * 0.04))
    inner = shape_mask(INSET, INSET, S - 1 - 2 * INSET, S - 1 - 2 * INSET,
                       inner_r, CORNERS)
    img.paste(vgrad(S, S, PANEL_TOP, PANEL_BOT), (0, 0), inner)

    d = ImageDraw.Draw(img)

    # --- SIM card -------------------------------------------------------
    cw, ch = int(S * 0.46), int(S * 0.58)
    cx = (S - cw) // 2
    cy = (S - ch) // 2
    cut = int(cw * 0.30)               # the SIM's cut corner
    crad = int(S * 0.035)

    card = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cd = ImageDraw.Draw(card)
    cd.rounded_rectangle([cx, cy, cx + cw, cy + ch], radius=crad, fill=CARD)
    # bevel the top-left corner by erasing a triangle (direct pixel write)
    cd.polygon([(cx - 1, cy - 1), (cx + cut, cy - 1), (cx - 1, cy + cut)],
               fill=(0, 0, 0, 0))
    # redraw the diagonal edge cleanly
    cd.line([(cx + cut, cy), (cx, cy + cut)], fill=CARD_EDGE, width=max(SS, 3))
    img.alpha_composite(card)

    # faint outline so the pale card reads on the blue panel
    d.line([(cx + cut, cy), (cx + cw - crad, cy)], fill=CARD_EDGE, width=SS)
    d.line([(cx, cy + cut), (cx, cy + ch - crad)], fill=CARD_EDGE, width=SS)

    # --- gold contact chip ---------------------------------------------
    chw, chh = int(cw * 0.56), int(ch * 0.42)
    chx = cx + (cw - chw) // 2
    chy = cy + int(ch * 0.34)
    chrad = int(S * 0.022)
    d.rounded_rectangle([chx, chy, chx + chw, chy + chh],
                        radius=chrad, fill=CHIP)
    lw = max(int(S * 0.012), SS)       # contact separator width
    # one horizontal + two vertical separators => 6 contact pads
    d.line([(chx, chy + chh // 2), (chx + chw, chy + chh // 2)],
           fill=CHIP_LINE, width=lw)
    d.line([(chx + chw // 3, chy), (chx + chw // 3, chy + chh)],
           fill=CHIP_LINE, width=lw)
    d.line([(chx + 2 * chw // 3, chy), (chx + 2 * chw // 3, chy + chh)],
           fill=CHIP_LINE, width=lw)

    return img


def main():
    master = build()
    for n in SIZES:
        out = master.resize((n, n), Image.LANCZOS)
        import os
        os.makedirs(f"icons/{n}x{n}", exist_ok=True)
        out.save(f"icons/{n}x{n}/simreader.png")
        print(f"wrote icons/{n}x{n}/simreader.png")


if __name__ == "__main__":
    main()
