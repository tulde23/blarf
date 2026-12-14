"""Drawn stand-ins for real phone captures, for the App Store screenshots until real ones exist.

Each one is Blarf's camera screen as the app lays it out (ContentView: the filter's name tag, the
carousel with the filter in the middle, the shutter; the "Saved to Photos" toast on one), over a
cartoon kid wearing that screen's filter in a softly blurred room. Drawn on the app's 390×844 point
screen and rendered at 1320×2868, a 6.9" iPhone's pixels.

render.py uses a mockup for any screen without a real capture in store/captures/; a capture always
wins. A face filter app's screenshots should show the real thing, so replace these with captures
when you can (see the note in render.py).
"""

W, H = 390, 844          # the app's screen, in points
PX_W, PX_H = 1320, 2868  # rendered size
SCALE = PX_W / W

INK = "#2a1846"
RAINBOW = ["#ff4d6d", "#ff8c42", "#ffd23f", "#3ccf91", "#4d9fff", "#9b5de5"]

# The carousel's order (FilterCatalog.all), name and icon; only what the mockups show.
PICKER = [("plain", "Plain", "🙂"), ("dog", "Pup", "🐶"), ("blarf", "Blarf", "🌈"),
          ("googly", "Googly", "👀"), ("bunny", "Bunny", "🐰"), ("kitty", "Kitty", "🐱"),
          ("piggy", "Piggy", "🐷"), ("froggy", "Froggy", "🐸"), ("alien", "Alien", "👽"),
          ("hearts", "Hearts", "😍"), ("clown", "Clown", "🤡"), ("fancy", "Fancy", "🎩")]

# Per screenshot (screens.json "file"): which filter, and who's wearing it.
KIDS = {
    "1-blarf":  dict(filter="blarf", skin="#f5c6a5", hair="#4a2c1d", style="long", shirt="#ff8c42", wall="#f2d7c4", mouth="wide"),
    "2-pup":    dict(filter="dog", skin="#a86b47", hair="#1d1410", style="puffs", shirt="#3ccf91", wall="#cfe3f5", mouth="tongue"),
    "3-alien":  dict(filter="alien", skin="#8fe07a", hair="#2a1a10", style="short", shirt="#4d9fff", wall="#e6dcf7", mouth="o", brows="up"),
    "4-hearts": dict(filter="hearts", skin="#f3d2b8", hair="#e0b04a", style="long", shirt="#9b5de5", wall="#fbe0ea", mouth="smile", toast="Saved to Photos"),
    "5-free":   dict(filter="googly", skin="#e0a77f", hair="#b3471d", style="short", shirt="#ffd23f", wall="#d9f0e2", mouth="smile"),
}

# Where the face sits on the screen.
CX, CY, RX, RY = 195, 400, 104, 128
EYE_L, EYE_R, EYE_Y = 156, 234, 398


def room(wall: str) -> str:
    """A bedroom wall behind the kid, blurred like the front camera's background."""
    return f"""<g filter="url(#soft)">
  <rect width="{W}" height="{H}" fill="{wall}"/>
  <rect x="236" y="80" width="130" height="190" rx="10" fill="#ffffff" opacity=".75"/>
  <rect x="246" y="90" width="110" height="170" rx="6" fill="#bfe6ff"/>
  <path d="M246 210 Q 290 170 356 200 V260 H246 Z" fill="#9ed8a8"/>
  <rect x="0" y="250" width="120" height="10" rx="4" fill="#b98a62"/>
  <rect x="14" y="214" width="22" height="36" rx="3" fill="#ff7eb6"/>
  <rect x="40" y="222" width="18" height="28" rx="3" fill="#4d9fff"/>
  <circle cx="86" cy="234" r="16" fill="#ffd23f"/>
  <path d="M20 120 l8 -16 l8 16 l17 2 l-12 12 l3 17 l-16 -8 l-16 8 l3 -17 l-12 -12 z" fill="#ffffff" opacity=".7"/>
</g>"""


def hair_back(kid: dict) -> str:
    c = kid["hair"]
    if kid["style"] == "long":
        return f'<path d="M84 390 C 70 260, 140 250, 195 250 C 252 250, 322 262, 306 390 L 322 560 Q 306 598 276 584 Q 240 606 210 590 Q 180 606 146 588 Q 110 604 90 572 Q 70 580 68 560 Z" fill="{c}"/>'
    if kid["style"] == "puffs":
        return f'<circle cx="96" cy="300" r="52" fill="{c}"/><circle cx="294" cy="300" r="52" fill="{c}"/>'
    return ""


def hair_front(kid: dict) -> str:
    c = kid["hair"]
    if kid["style"] == "short":
        return f'<path d="M90 380 C 80 280, 140 262, 195 262 C 262 262, 314 290, 302 380 C 290 330, 260 312, 230 320 C 205 300, 160 322, 140 318 C 112 330, 96 350, 90 380 Z" fill="{c}"/>'
    return f'<path d="M90 392 C 82 286, 140 264, 195 264 C 260 264, 312 292, 300 392 C 288 336, 250 316, 195 320 C 140 316, 102 336, 90 392 Z" fill="{c}"/>'


def mouth(kind: str) -> str:
    y = CY + 95
    if kind == "wide":
        return (f'<ellipse cx="{CX}" cy="{y}" rx="30" ry="36" fill="#5a1f2e"/>'
                f'<ellipse cx="{CX}" cy="{y + 20}" rx="18" ry="11" fill="#ff5c86"/>')
    if kind == "tongue":
        return (f'<ellipse cx="{CX}" cy="{y - 6}" rx="30" ry="20" fill="#5a1f2e"/>'
                f'<ellipse cx="{CX}" cy="{y + 26}" rx="20" ry="32" fill="#ff5c86"/>'
                f'<line x1="{CX}" y1="{y + 8}" x2="{CX}" y2="{y + 46}" stroke="#d63c66" stroke-width="3" stroke-linecap="round"/>')
    if kind == "o":
        return f'<ellipse cx="{CX}" cy="{y}" rx="14" ry="18" fill="#5a1f2e"/>'
    # smile
    return (f'<path d="M155 {y - 14} Q {CX} {y + 40} 235 {y - 14} Z" fill="#5a1f2e"/>'
            f'<path d="M162 {y - 11} Q {CX} {y} 228 {y - 11} L 225 {y - 3} Q {CX} {y + 8} 165 {y - 3} Z" fill="#ffffff"/>')


def heart(cx: float, cy: float, s: float, fill: str, extra: str = "") -> str:
    return (f'<path d="M{cx} {cy + 24 * s} C {cx - 40 * s} {cy - 2 * s}, {cx - 30 * s} {cy - 36 * s}, {cx} {cy - 14 * s} '
            f'C {cx + 30 * s} {cy - 36 * s}, {cx + 40 * s} {cy - 2 * s}, {cx} {cy + 24 * s} Z" fill="{fill}" {extra}/>')


def kid_face(kid: dict) -> str:
    skin = kid["skin"]
    f = kid["filter"]
    brow_y = 352 if kid.get("brows") == "up" else 368
    parts = [
        f'<ellipse cx="{CX}" cy="900" rx="200" ry="230" fill="{kid["shirt"]}"/>',
        f'<rect x="162" y="500" width="66" height="130" rx="30" fill="{skin}"/>',
        f'<rect x="162" y="560" width="66" height="40" fill="#000" opacity=".12"/>',
        hair_back(kid),
        f'<ellipse cx="{CX - RX}" cy="{CY + 10}" rx="16" ry="24" fill="{skin}"/>',
        f'<ellipse cx="{CX + RX}" cy="{CY + 10}" rx="16" ry="24" fill="{skin}"/>',
        f'<ellipse cx="{CX}" cy="{CY}" rx="{RX}" ry="{RY}" fill="{skin}"/>',
        hair_front(kid),
    ]
    # Ears, antennae: behind the hair line but on the head.
    if f == "dog":
        parts += [
            '<ellipse cx="98" cy="330" rx="32" ry="70" fill="#8c5a33" transform="rotate(22 98 330)"/>',
            '<ellipse cx="292" cy="330" rx="32" ry="70" fill="#8c5a33" transform="rotate(-22 292 330)"/>',
            '<ellipse cx="101" cy="334" rx="17" ry="46" fill="#ffa3b8" transform="rotate(22 101 334)"/>',
            '<ellipse cx="289" cy="334" rx="17" ry="46" fill="#ffa3b8" transform="rotate(-22 289 334)"/>',
        ]
    if f == "alien":
        parts += [
            f'<path d="M165 284 C 150 240, 175 220, 150 190 C 130 166, 140 150, 128 136" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>',
            f'<path d="M225 284 C 240 240, 215 220, 240 190 C 260 166, 250 150, 264 132" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>',
            f'<circle cx="128" cy="130" r="15" fill="#c6ff4d" stroke="{INK}" stroke-width="4"/>',
            f'<circle cx="264" cy="126" r="15" fill="#c6ff4d" stroke="{INK}" stroke-width="4"/>',
            '<circle cx="123" cy="125" r="4" fill="#fff" opacity=".8"/><circle cx="259" cy="121" r="4" fill="#fff" opacity=".8"/>',
            '<g fill="#5bbf4d" opacity=".55"><circle cx="150" cy="340" r="7"/><circle cx="246" cy="332" r="5"/><circle cx="262" cy="470" r="6"/></g>',
        ]
    brow = kid["hair"] if kid["hair"] != "#e0b04a" else "#a8782a"
    parts += [
        f'<path d="M138 {brow_y + 6} Q 156 {brow_y - 6} 174 {brow_y + 6}" fill="none" stroke="{brow}" stroke-width="5" stroke-linecap="round"/>',
        f'<path d="M216 {brow_y + 6} Q 234 {brow_y - 6} 252 {brow_y + 6}" fill="none" stroke="{brow}" stroke-width="5" stroke-linecap="round"/>',
    ]
    if f != "googly":
        for x in (EYE_L, EYE_R):
            parts.append(f'<ellipse cx="{x}" cy="{EYE_Y + 6}" rx="10" ry="12" fill="{INK}"/>'
                         f'<circle cx="{x + 3}" cy="{EYE_Y + 2}" r="3.2" fill="#fff"/>')
    parts += [
        f'<ellipse cx="124" cy="{CY + 54}" rx="18" ry="10" fill="#ff7e9c" opacity=".45"/>',
        f'<ellipse cx="266" cy="{CY + 54}" rx="18" ry="10" fill="#ff7e9c" opacity=".45"/>',
        f'<path d="M188 {CY + 50} Q 195 {CY + 58} 202 {CY + 50}" fill="none" stroke="#000" stroke-opacity=".25" stroke-width="4" stroke-linecap="round"/>',
    ]

    if f == "blarf":
        streams = []
        for i, c in enumerate(RAINBOW):
            y0 = CY + 80 + i * 6
            streams.append(f'<path d="M{CX} {y0} C {270 + i * 4} {y0 - 6}, {350 - i * 10} {560 + i * 8}, {372 - i * 15} 900" '
                           f'stroke="{c}" stroke-width="13" fill="none" stroke-linecap="round"/>')
        parts.append("".join(streams))
        parts.append(mouth("wide"))
        parts.append('<g fill="#fff"><path d="M330 470 l5 -12 l5 12 l12 5 l-12 5 l-5 12 l-5 -12 l-12 -5 z"/>'
                     '<path d="M262 600 l4 -9 l4 9 l9 4 l-9 4 l-4 9 l-4 -9 l-9 -4 z"/>'
                     '<circle cx="372" cy="560" r="5"/><circle cx="300" cy="510" r="3.5"/></g>')
    else:
        parts.append(mouth(kid["mouth"]))

    if f == "dog":
        parts += [f'<ellipse cx="{CX}" cy="{CY + 46}" rx="26" ry="18" fill="#1a1a1a"/>',
                  f'<ellipse cx="{CX - 8}" cy="{CY + 40}" rx="8" ry="4.5" fill="#fff" opacity=".6"/>']
    if f == "hearts":
        lens = 'stroke="#2a1846" stroke-width="3" opacity=".94"'
        parts += [
            f'<path d="M104 {EYE_Y - 4} L 92 {EYE_Y - 10} M286 {EYE_Y - 4} L 298 {EYE_Y - 10}" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>',
            f'<path d="M183 {EYE_Y - 4} Q 195 {EYE_Y - 14} 207 {EYE_Y - 4}" fill="none" stroke="{INK}" stroke-width="5"/>',
            heart(EYE_L - 4, EYE_Y + 4, 1.55, "#ff4d8d", lens),
            heart(EYE_R + 4, EYE_Y + 4, 1.55, "#ff4d8d", lens),
            f'<ellipse cx="{EYE_L - 22}" cy="{EYE_Y - 12}" rx="9" ry="5" fill="#fff" opacity=".6" transform="rotate(-30 {EYE_L - 22} {EYE_Y - 12})"/>',
            f'<ellipse cx="{EYE_R - 14}" cy="{EYE_Y - 12}" rx="9" ry="5" fill="#fff" opacity=".6" transform="rotate(-30 {EYE_R - 14} {EYE_Y - 12})"/>',
            heart(64, 250, 0.7, "#ff4d8d", 'opacity=".85"'), heart(330, 200, 0.55, "#ff7eb6", 'opacity=".85"'),
            heart(342, 330, 0.85, "#ff4d6d", 'opacity=".8"'), heart(40, 380, 0.5, "#ff7eb6", 'opacity=".8"'),
        ]
    if f == "googly":
        for x, (px, py) in ((EYE_L - 4, (-12, 14)), (EYE_R + 4, (10, -12))):
            parts.append(f'<circle cx="{x}" cy="{EYE_Y}" r="38" fill="#fff" stroke="{INK}" stroke-width="4"/>'
                         f'<circle cx="{x + px}" cy="{EYE_Y + py}" r="17" fill="{INK}"/>'
                         f'<ellipse cx="{x - 14}" cy="{EYE_Y - 18}" rx="9" ry="5" fill="#000" opacity=".08"/>')
    return "\n".join(parts)


def picker(selected: str) -> str:
    """The name tag and the carousel, as FilterPicker draws them: the selected filter centred."""
    i = next(n for n, p in enumerate(PICKER) if p[0] == selected)
    name = PICKER[i][1]
    items = []
    for offset in (-2, -1, 0, 1, 2):
        j = i + offset
        if not 0 <= j < len(PICKER):
            continue
        on = offset == 0
        d = 64 * (1.12 if on else 0.88)
        x = 195 + offset * 78 - d / 2
        ring = "box-shadow:0 0 0 3px #ffd60a;" if on else ""
        items.append(f'<div class="item" style="left:{x:.1f}px;top:{(73.6 - d) / 2:.1f}px;width:{d:.1f}px;height:{d:.1f}px;'
                     f'font-size:{34 * d / 64:.1f}px;opacity:{1 if on else .8};{ring}">{PICKER[j][2]}</div>')
    return (f'<div class="tag" style="top:598px">{name}</div>'
            f'<div class="row" style="top:634px">{"".join(items)}</div>')


def mockup_html(file: str) -> str:
    kid = KIDS[file]
    toast = f'<div class="toast">{kid["toast"]}</div>' if kid.get("toast") else ""
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
html, body {{ margin: 0; width: {PX_W}px; height: {PX_H}px; overflow: hidden; background: #000; }}
.screen {{ position: absolute; left: 0; top: 0; width: {W}px; height: {H}px; transform: scale({SCALE}); transform-origin: 0 0;
  font-family: -apple-system, 'SF Pro Rounded', 'Segoe UI', sans-serif; color: #fff; }}
.scene {{ position: absolute; inset: 0; }}
.status {{ position: absolute; top: 18px; left: 0; right: 0; height: 20px; font: 600 16px/20px -apple-system, 'Segoe UI', sans-serif; text-shadow: 0 0 6px rgba(0,0,0,.35); }}
.status .time {{ position: absolute; left: 50px; }}
.status .right {{ position: absolute; right: 30px; top: 3px; display: flex; gap: 6px; align-items: center; }}
.island {{ position: absolute; top: 11px; left: 132px; width: 126px; height: 37px; border-radius: 20px; background: #000; }}
.scrim {{ position: absolute; left: 0; right: 0; bottom: 0; height: 300px; background: linear-gradient(transparent, rgba(0,0,0,.35)); }}
.toast {{ position: absolute; top: 62px; left: 50%; transform: translateX(-50%); padding: 8px 16px; border-radius: 999px;
  background: rgba(40,40,46,.55); backdrop-filter: blur(14px); font: 600 17px/22px -apple-system, 'Segoe UI', sans-serif; white-space: nowrap; }}
.tag {{ position: absolute; left: 50%; transform: translateX(-50%); background: #ffd60a; color: #000; border-radius: 999px;
  padding: 4px 14px; font: 700 17px/22px ui-rounded, 'SF Pro Rounded', 'Segoe UI', sans-serif; }}
.row {{ position: absolute; left: 0; width: {W}px; height: 73.6px; }}
.item {{ position: absolute; border-radius: 50%; background: rgba(120,120,128,.38); backdrop-filter: blur(14px);
  display: flex; align-items: center; justify-content: center; font-family: 'Segoe UI Emoji', 'Apple Color Emoji', sans-serif; }}
.shutter {{ position: absolute; left: 156px; top: 724px; width: 78px; height: 78px; }}
.home {{ position: absolute; bottom: 8px; left: 128px; width: 134px; height: 5px; border-radius: 3px; background: #fff; }}
</style></head><body><div class="screen">
<svg class="scene" width="{W}" height="{H}" viewBox="0 0 {W} {H}" xmlns="http://www.w3.org/2000/svg">
  <defs><filter id="soft" x="-5%" y="-5%" width="110%" height="110%"><feGaussianBlur stdDeviation="3.5"/></filter></defs>
  {room(kid["wall"])}
  {kid_face(kid)}
</svg>
<div class="scrim"></div>
<div class="island"></div>
<div class="status"><span class="time">9:41</span><span class="right">
  <svg width="18" height="12" viewBox="0 0 18 12"><rect x="0" y="8" width="3" height="4" rx="1" fill="#fff"/><rect x="5" y="5.5" width="3" height="6.5" rx="1" fill="#fff"/><rect x="10" y="3" width="3" height="9" rx="1" fill="#fff"/><rect x="15" y="0" width="3" height="12" rx="1" fill="#fff"/></svg>
  <svg width="27" height="13" viewBox="0 0 27 13"><rect x=".5" y=".5" width="23" height="12" rx="3.5" fill="none" stroke="#fff" opacity=".5"/><rect x="2" y="2" width="18" height="9" rx="2" fill="#fff"/><rect x="24.5" y="4.5" width="1.6" height="4" rx=".8" fill="#fff" opacity=".5"/></svg>
</span></div>
{toast}
{picker(kid["filter"])}
<svg class="shutter" viewBox="0 0 78 78"><circle cx="39" cy="39" r="36.5" fill="none" stroke="#fff" stroke-width="5"/><circle cx="39" cy="39" r="32" fill="#fff"/></svg>
<div class="home"></div>
</div></body></html>"""
