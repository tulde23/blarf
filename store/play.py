"""Renders the Google Play listing art: the 512×512 icon and the 1024×500 feature graphic.

    python store/play.py

Writes store/out/play/ (gitignored). The icon is the iPhone's, resized: a full square, because Play
rounds the corners itself. The feature graphic is drawn like product_page.py's header, at three
times the size and then shrunk, so the stickers and outlines stay crisp. Play wants both without
see-through parts.
"""
import tempfile

from PIL import Image

from product_page import page
from render import ICON, OUT, icon_html, render

DEST = OUT / "play"
SCALE = 3
W, H = 1024, 500
# Where the key art goes. Play covers the middle with a play button only if there's a video, and
# crops a little off the edges in places, so the art keeps well inside.
SAFE = (172, 85, 690, 330)
STICKER = 58


def main() -> None:
    DEST.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as profile:
        big_icon = render(icon_html(), "play-icon", ICON, ICON, profile)
        html = page(W * SCALE, H * SCALE, tuple(v * SCALE for v in SAFE), True, STICKER * SCALE)
        big_feature = render(html, "play-feature", W * SCALE, H * SCALE, profile)
        for source, name, size in ((big_icon, "icon-512.png", (512, 512)), (big_feature, "feature-1024x500.png", (W, H))):
            with Image.open(source) as image:
                image.convert("RGB").resize(size, Image.LANCZOS).save(DEST / name, optimize=True)
            source.unlink()
            print(f"{name:22} {size[0]}x{size[1]}  {(DEST / name).stat().st_size / 1024:.0f} KB  {DEST / name}")


if __name__ == "__main__":
    main()
