"""Renders the App Store product page artwork: header, search results and universal.

Same sizes and safe areas as Keylo's (Keylo/mobile/store-art/make-product-page-art.py). The key
art (the blob blarfing its rainbow, the BLARF! wordmark, the tagline) stays inside Apple's safe
area for each size; filter stickers fill the rest, where the App Store may crop. --guides outlines
the safe area.

Usage:  python store/product_page.py [--guides]
Writes store/out/product-page/*.png. Uses render.py's Chrome and mascot.
"""
import math
import random
import sys
import tempfile

from render import FONT, INK, OUT, mascot, render

GUIDES = "--guides" in sys.argv
DEST = OUT / "product-page"

# name, canvas, safe area (x, y, w, h), with tagline
ASSETS = [
    ("universal-5244x2950", (5244, 2950), (1921, 660, 1402, 962), False),
    ("header-3840x1646", (3840, 1646), (1097, 493, 1646, 661), False),
    ("search-results-3840x2560", (3840, 2560), (836, 765, 2168, 1030), True),
]

STICKERS = ["🐶", "🌈", "👀", "🐰", "🐱", "🐷", "🐸", "👽", "😍", "🤡", "🎩", "🏴‍☠️", "👑",
            "🦄", "😈", "😇", "🐉", "🐟", "💕", "🤖", "🥳", "😴", "⛄", "🦌", "🎄"]
RAINBOW = ["#ff4d6d", "#ff8c42", "#ffd23f", "#3ccf91", "#4d9fff", "#9b5de5"]
WORD = [("B", -8, 0), ("L", 5, -8), ("A", -4, 0), ("R", 7, -6), ("F", -6, 0), ("!", 6, -10)]


def blob(height: float) -> str:
    """The mascot, its drawing (about 300×280 of its box) fitted to this height."""
    width = height * 300 / 280
    return (f'<svg width="{width:.0f}" height="{height:.0f}" viewBox="30 25 300 280" '
            f'style="flex:none;overflow:visible">{mascot("")}</svg>')


def wordmark(size: float) -> str:
    stops = ", ".join(f"{c} {i / 6 * 100:.2f}% {(i + 1) / 6 * 100:.2f}%" for i, c in enumerate(RAINBOW))
    letters = "".join(
        f'<span style="display:inline-block;transform:translateY({lift * size / 88:.1f}px) rotate({tilt}deg);'
        f'background:linear-gradient(180deg, {stops});-webkit-background-clip:text;background-clip:text;'
        f'color:transparent;-webkit-text-stroke:{size * 0.045:.1f}px {INK};paint-order:stroke fill;'
        f'filter:drop-shadow({size * 0.05:.1f}px {size * 0.05:.1f}px 0 {INK})">{ch}</span>'
        for ch, tilt, lift in WORD)
    return f'<div style="font:900 {size:.0f}px/1 {FONT};letter-spacing:-0.02em;white-space:nowrap">{letters}</div>'


def stickers(W: int, H: int, safe: tuple, size: float) -> str:
    """Filter stickers scattered over the canvas, never on the safe area, fading toward the edges."""
    sx, sy, sw, sh = safe
    pad = size * 0.35
    rng = random.Random(7)
    step = size * 1.55
    cx, cy = sx + sw / 2, sy + sh / 2
    reach = math.hypot(max(cx, W - cx), max(cy, H - cy))
    out, n = [], 0
    rows = int(H / step) + 2
    for r in range(-1, rows):
        for c in range(-1, int(W / step) + 2):
            x = c * step + (step / 2 if r % 2 else 0) + rng.uniform(-0.22, 0.22) * step
            y = r * step + rng.uniform(-0.22, 0.22) * step
            if x + size > sx - pad and x < sx + sw + pad and y + size > sy - pad and y < sy + sh + pad:
                continue
            fade = math.hypot(x + size / 2 - cx, y + size / 2 - cy) / reach
            opacity = max(0.25, 1 - fade * 0.95)
            emoji = STICKERS[n % len(STICKERS)]
            n += 1
            out.append(
                f'<div style="position:absolute;left:{x:.0f}px;top:{y:.0f}px;width:{size:.0f}px;height:{size:.0f}px;'
                f'border-radius:50%;background:#fff;border:{size * 0.045:.0f}px solid {INK};'
                f'box-shadow:{size * 0.05:.0f}px {size * 0.05:.0f}px 0 {INK};opacity:{opacity:.2f};'
                f'transform:rotate({rng.uniform(-14, 14):.0f}deg);display:flex;align-items:center;justify-content:center;'
                f"font:{size * 0.56:.0f}px/1 'Segoe UI Emoji','Apple Color Emoji',sans-serif\">{emoji}</div>")
    return "".join(out)


def page(W: int, H: int, safe: tuple, tagline: bool, sticker_size: float | None = None) -> str:
    sx, sy, sw, sh = safe
    if tagline:
        b = blob(sh * 0.92)
        word = wordmark(sh * 0.27)
        text = (f'<div style="display:flex;flex-direction:column;gap:{sh * 0.05:.0f}px">{word}'
                f'<div style="font:800 {sh * 0.085:.0f}px/1.15 {FONT};color:#fff;'
                f'text-shadow:{sh * 0.006:.0f}px {sh * 0.006:.0f}px 0 {INK}">Silly face filters.<br>Free. No ads, ever.</div></div>')
        inner = f'{b}{text}'
        gap = sw * 0.05
        sticker = sh * 0.24
    elif sw / sh < 2:
        # A squarish safe area (universal): the rainbow pours down onto the word, as in the splash.
        inner = (f'<div style="display:flex;flex-direction:column;align-items:center;gap:{sh * 0.01:.0f}px">'
                 f'{blob(sh * 0.62)}{wordmark(sh * 0.25)}</div>')
        gap = 0
        sticker = sh * 0.25
    else:
        b = blob(sh * 0.96)
        inner = f'{b}{wordmark(min(sh * 0.36, sw * 0.12))}'
        gap = sw * 0.03
        sticker = sh * 0.3
    guide = (f'<div style="position:absolute;left:{sx}px;top:{sy}px;width:{sw}px;height:{sh}px;'
             f'outline:8px dashed #ff0;z-index:9"></div>') if GUIDES else ""
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
html, body {{ margin: 0; width: {W}px; height: {H}px; overflow: hidden; }}
body {{ position: relative; background: radial-gradient(ellipse at 40% 35%, #8fd3ff 0%, #5b8dff 55%, #4a6ef0 100%); }}
</style></head><body>
{stickers(W, H, safe, sticker_size or sticker)}
<div style="position:absolute;left:{sx}px;top:{sy}px;width:{sw}px;height:{sh}px;display:flex;
  align-items:center;justify-content:center;gap:{gap:.0f}px">{inner}</div>
{guide}
</body></html>"""


def main() -> None:
    DEST.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as profile:
        for name, (W, H), safe, tagline in ASSETS:
            made = render(page(W, H, safe, tagline), name, W, H, profile)
            target = DEST / f"{name}.png"
            made.replace(target)
            print(f"{name:26} {target}")


if __name__ == "__main__":
    main()
