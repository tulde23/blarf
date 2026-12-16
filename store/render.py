"""Renders Blarf's store assets: the app icon, and the iPhone and Android screenshots.

    python store/render.py

Writes store/out/ (gitignored) and puts the icon into the app's asset catalog. Needs Google Chrome
(to draw the HTML at exact pixel sizes) and Pillow (to check the size and drop the alpha channel,
which App Store Connect rejects).

The screens inside the frames are the real app, photographed on a simulator by capture_ios.py and
capture_android.py into store/captures/ios/ and store/captures/android/, and named after each
screen's "file" in screens.json. A missing one gets a loud PLACEHOLDER so it can't be uploaded by
mistake.
"""
import html
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

STORE = Path(__file__).resolve().parent
ROOT = STORE.parent
OUT = STORE / "out"
BUILD = STORE / "build"
CAPTURES = STORE / "captures"
ICONSET = ROOT / "Blarf" / "Assets.xcassets" / "AppIcon.appiconset"
BLOBSET = ROOT / "Blarf" / "Assets.xcassets" / "LaunchBlob.imageset"

# The launch screen's blob: 147×153.67 points, drawn from the mascot's box (30, 25) 220×230.
# SplashView.swift starts from exactly this picture, so change the two together.
BLOB_3X = (441, 461)
BLOB_2X = (294, 307)

ICON = 1024
SHOT_W, SHOT_H = 1320, 2868  # App Store Connect's 6.9" iPhone size, portrait: drawn at this size
PLAY_H = 2347                 # the same width at 9:16, for Google Play (it refuses taller than 2:1)
PLAY = (1080, 1920)
# Written to out/screenshots/<folder>/, one folder per App Store Connect screenshot slot. Each slot
# takes only its own sizes, so drop each folder on its own slot (the same sizes as Keylo's).
SCREENSHOTS = OUT / "screenshots"
SCREEN_SIZES = {
    "iphone-6.9-inch": (1320, 2868),             # large display with Dynamic Island
    "iphone-6.3-inch": (1206, 2622),             # medium display with Dynamic Island (16 Pro, 17)
    "iphone-6.1-inch": (1179, 2556),             # medium display with Dynamic Island (15, 16)
    "iphone-6.5-inch": (1284, 2778),
}

CHROME_PATHS = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
]

INK = "#2a1846"
FONT = "'Segoe UI Black', 'SF Pro Rounded', ui-rounded, 'Arial Black', sans-serif"
SPRINKLES = """
  background-image:
    radial-gradient(circle at 20% 30%, rgba(255,255,255,.55) 0 9px, transparent 10px),
    radial-gradient(circle at 70% 80%, rgba(42,24,70,.25) 0 7px, transparent 8px),
    radial-gradient(circle at 85% 20%, rgba(255,255,255,.4) 0 11px, transparent 12px),
    radial-gradient(circle at 40% 65%, rgba(42,24,70,.18) 0 6px, transparent 7px);
  background-size: 300px 280px, 360px 330px, 270px 310px, 410px 380px;
"""


def chrome() -> str:
    for path in CHROME_PATHS:
        if Path(path).exists():
            return path
    found = shutil.which("chrome") or shutil.which("google-chrome")
    if not found:
        sys.exit("Google Chrome not found")
    return found


def mascot(transform: str) -> str:
    drawing = (STORE / "mascot.svg.txt").read_text(encoding="utf-8")
    body = drawing.split("-->", 1)[1]
    return f'<g transform="{transform}">{body}</g>'


def icon_html() -> str:
    # The mascot's drawing spans roughly x 36..325, y 30..297 of its box; scaled 2.9× and
    # nudged so it sits in the middle, its rainbow ending inside iOS's rounded corner.
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
html, body {{ margin: 0; width: {ICON}px; height: {ICON}px; overflow: hidden; }}
</style></head><body>
<svg xmlns="http://www.w3.org/2000/svg" width="{ICON}" height="{ICON}" viewBox="0 0 {ICON} {ICON}">
  <defs>
    <radialGradient id="sky" cx="35%" cy="30%" r="85%">
      <stop offset="0" stop-color="#8fd3ff"/>
      <stop offset="1" stop-color="#4d7bff"/>
    </radialGradient>
  </defs>
  <rect width="{ICON}" height="{ICON}" fill="url(#sky)"/>
  <g fill="#fff" opacity=".55">
    <circle cx="150" cy="170" r="16"/><circle cx="860" cy="150" r="12"/>
    <circle cx="120" cy="820" r="13"/><circle cx="780" cy="330" r="9"/>
    <circle cx="300" cy="900" r="9"/><circle cx="560" cy="120" r="10"/>
  </g>
  <g fill="#ffd23f"><circle cx="210" cy="300" r="10"/><circle cx="900" cy="560" r="11"/><circle cx="420" cy="930" r="8"/></g>
  {mascot("translate(-10 39) scale(2.9)")}
</svg></body></html>"""


def shot_html(screen: dict, capture: Path | None, folder: str, height: int, aspect: float) -> str:
    # The phone fills the width on an iPhone screenshot; Play's is shorter, so its phone is smaller.
    phone_h = min(2173, height - 620)
    phone_w = round((phone_h - 32) * aspect) + 32
    if capture:
        phone = f'<img src="{capture.as_uri()}" alt="">'
    else:
        phone = f"""<div class="placeholder">
  <div class="big">PLACEHOLDER</div>
  <div>📸 Put a capture here:</div>
  <div class="what">{html.escape(screen["capture"])}</div>
  <div class="path">store/captures/{folder}/{screen["file"]}.png</div>
</div>"""
    ink = screen["ink"]
    shadow = INK if ink.lower() == "#ffffff" else "rgba(255,255,255,.85)"
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
html, body {{ margin: 0; width: {SHOT_W}px; height: {height}px; overflow: hidden; }}
body {{
  background-color: {screen["bg"]}; {SPRINKLES}
  font-family: {FONT}; color: {ink}; position: relative;
}}
.head {{ position: absolute; left: 100px; right: 100px; top: 100px; }}
h1 {{
  margin: 0; font-size: 128px; line-height: 1.02; font-weight: 900; letter-spacing: -2px;
  rotate: -2deg; transform-origin: left; text-shadow: 7px 7px 0 {shadow};
}}
.sub {{
  display: inline-block; margin-top: 30px; font-size: 46px; font-weight: 800;
  background: #fff; color: {INK}; padding: 10px 30px; border-radius: 999px;
  border: 6px solid {INK}; box-shadow: 8px 8px 0 {INK}; rotate: 1.5deg;
}}
.phone {{
  position: absolute; left: {(SHOT_W - phone_w) // 2}px; width: {phone_w}px; height: {phone_h}px; bottom: 70px;
  border: 16px solid {INK}; border-radius: 110px; overflow: hidden; background: #fff;
  box-shadow: 26px 26px 0 {INK}; rotate: -1deg; box-sizing: border-box;
}}
.phone img {{ width: 100%; height: 100%; object-fit: cover; display: block; }}
.placeholder {{
  height: 100%; display: flex; flex-direction: column; justify-content: center; align-items: center;
  gap: 30px; text-align: center; padding: 80px; box-sizing: border-box; color: {INK};
  background: repeating-linear-gradient(45deg, #fff 0 40px, #f3edff 40px 80px);
  font-size: 54px; font-weight: 800;
}}
.placeholder .big {{ font-size: 110px; color: #ff4d6d; }}
.placeholder .what {{ font-size: 60px; }}
.placeholder .path {{ font: 40px Consolas, monospace; opacity: .7; }}
.blob {{ position: absolute; right: 24px; top: 560px; width: 270px; rotate: 12deg; }}
</style></head><body>
<div class="head"><h1>{screen["headline"]}</h1><div class="sub">{html.escape(screen["sub"])}</div></div>
<div class="phone">{phone}</div>
<svg class="blob" viewBox="30 25 300 280" xmlns="http://www.w3.org/2000/svg">{mascot("")}</svg>
</body></html>"""


def blob_html() -> str:
    """The blob alone, mouth open, no rainbow, on a transparent background."""
    drawing = (STORE / "mascot.svg.txt").read_text(encoding="utf-8").split("-->", 1)[1]
    body = "\n".join(line for line in drawing.splitlines()
                     if "stroke-linecap" not in line and "<path d=\"M196" not in line
                     and "</g>" not in line and "cx=\"318\"" not in line and "cx=\"250\"" not in line)
    w, h = BLOB_3X
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
html, body {{ margin: 0; width: {w}px; height: {h}px; overflow: hidden; background: transparent; }}
</style></head><body>
<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="30 25 220 230">{body}</svg>
</body></html>"""


def fit(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Scale to cover size, then trim the overflow evenly (a few pixels top and bottom)."""
    w, h = size
    scale = max(w / image.width, h / image.height)
    scaled = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    left, top = (scaled.width - w) // 2, (scaled.height - h) // 2
    return scaled.crop((left, top, left + w, top + h)).convert("RGB")


def render(page: str, name: str, width: int, height: int, profile: str, transparent: bool = False) -> Path:
    BUILD.mkdir(exist_ok=True)
    source = BUILD / f"{name}.html"
    source.write_text(page, encoding="utf-8")
    raw = BUILD / f"{name}.raw.png"
    subprocess.run(
        [
            chrome(), "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
            f"--user-data-dir={profile}", "--force-device-scale-factor=1",
            "--allow-file-access-from-files", f"--window-size={width},{height}",
            f"--screenshot={raw}", *(["--default-background-color=00000000"] if transparent else []),
            source.as_uri(),
        ],
        check=True, capture_output=True,
    )
    image = Image.open(raw)
    if image.size != (width, height):
        sys.exit(f"{name}: Chrome drew {image.size}, expected {(width, height)}")
    OUT.mkdir(exist_ok=True)
    final = OUT / f"{name}.png"
    if transparent:
        image.convert("RGBA").save(final, optimize=True)
    else:
        image.convert("RGB").save(final, optimize=True)  # RGB: no alpha channel
    return final


def main() -> None:
    screens = json.loads((STORE / "screens.json").read_text(encoding="utf-8"))
    with tempfile.TemporaryDirectory() as profile:  # never touch the real Chrome profile
        icon = render(icon_html(), "icon-1024", ICON, ICON, profile)
        shutil.copyfile(icon, ICONSET / "AppIcon.png")
        print(f"icon      {icon.relative_to(ROOT)}  (and Blarf/Assets.xcassets/AppIcon.appiconset/AppIcon.png)")

        blob = render(blob_html(), "launch-blob", *BLOB_3X, profile, transparent=True)
        BLOBSET.mkdir(exist_ok=True)
        shutil.copyfile(blob, BLOBSET / "LaunchBlob@3x.png")
        Image.open(blob).resize(BLOB_2X, Image.LANCZOS).save(BLOBSET / "LaunchBlob@2x.png", optimize=True)
        print("blob      Blarf/Assets.xcassets/LaunchBlob.imageset (@2x, @3x)")

        missing = []
        jobs = [("ios", SHOT_H, 1320 / 2868, SCREEN_SIZES), ("android", PLAY_H, 1080 / 2400, {"android-phone": PLAY})]
        for system, height, aspect, sizes in jobs:
            for screen in screens:
                capture = CAPTURES / system / f"{screen['file']}.png"
                if not capture.exists():
                    missing.append(f"{system}/{screen['file']}")
                    capture = None
                page = shot_html(screen, capture, system, height, aspect)
                shot = render(page, f"{system}-{screen['file']}", SHOT_W, height, profile)
                for folder, size in sizes.items():
                    dest = SCREENSHOTS / folder
                    dest.mkdir(parents=True, exist_ok=True)
                    fit(Image.open(shot), size).save(dest / f"{screen['file']}.png", optimize=True)
                shot.unlink()
                print(f"{'capture  ' if capture else 'PLACEHOLD'} {system} {screen['file']}.png  ({', '.join(sizes)})")

    shutil.rmtree(BUILD, ignore_errors=True)
    if missing:
        print(f"\n{len(missing)} screenshot(s) are placeholders, for want of a capture: {', '.join(missing)}")


if __name__ == "__main__":
    main()
