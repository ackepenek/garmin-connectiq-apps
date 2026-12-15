"""Draw README illustrations of the Rally screens (layout from ScoreView.mc / RallyApp.mc)."""
import math, os, sys

# Usage: python3 rally/docs/make_svgs.py rally/docs
OUT = sys.argv[1]
US, THEM, WHITE, SOFT, GRAY, CHROME, LINE = "#56B4E9", "#E69F00", "#FFFFFF", "#C8CDD4", "#8A919C", "#5A606A", "#262A31"
PADEL, HEART = "#C8F560", "#FF5A5F"
FONT = "Roboto Condensed, Arial Narrow, Helvetica, sans-serif"
W, H = 640, 540
CX, CY, R = 320, 270, 227   # screen center; screen coords x+93, y+43 from the watch (227,227)


def P(x, y):
    """Watch screen coords (0..454) -> canvas."""
    return x + CX - 227, y + CY - 227


def pt(a, r):
    return CX + r * math.cos(math.radians(a)), CY - r * math.sin(math.radians(a))


def text(x, y, s, size, color, weight="bold", anchor="middle"):
    x, y = P(x, y)
    return (f'<text x="{x:.0f}" y="{y:.0f}" font-family="{FONT}" font-size="{size}" font-weight="{weight}" '
            f'fill="{color}" text-anchor="{anchor}" dominant-baseline="central">{s}</text>')


def arc(a, color, r=R - 5, half=11, width=8):
    x1, y1 = pt(a - half, r)
    x2, y2 = pt(a + half, r)
    return (f'<path d="M{x1:.1f},{y1:.1f} A{r},{r} 0 0 0 {x2:.1f},{y2:.1f}" stroke="{color}" '
            f'stroke-width="{width}" fill="none" stroke-linecap="round"/>')


_ids = [0]


def radial(a, s, color):
    # Text along the bezel, like dc.drawRadialText: clockwise, or counter-clockwise at the bottom (upright).
    if not s:
        return ""
    _ids[0] += 1
    r = R - 26
    # BACK and DOWN (bottom) read left to right: angle goes up. The others read clockwise: angle goes down.
    a1, a2 = (a - 40, a + 40) if a in (220, 320) else (a + 40, a - 40)
    pts = [pt(a1 + (a2 - a1) * i / 40, r) for i in range(41)]
    d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    r_dy = "0.35em"
    pid = f"rp{_ids[0]}"
    return (f'<path id="{pid}" d="{d}" fill="none"/><text font-family="{FONT}" font-size="20" font-weight="bold" '
            f'fill="{color}" dy="{r_dy}"><textPath href="#{pid}" startOffset="50%" text-anchor="middle">{s}</textPath></text>')


def text_w(s, size):
    """Width estimate of bold condensed text (wide caps, narrow lower case and dots)."""
    w = 0.0
    for ch in s:
        if ch in " ·.,:":
            w += 0.28
        elif ch.isupper() or ch.isdigit():
            w += 0.62
        else:
            w += 0.52
    return w * size


def pill(x, y, s, color, filled, w=None):
    w = w or max(120, round(text_w(s, 24)) + 44)
    px, py = P(x - w / 2, y - 23)
    if filled:
        box = f'<rect x="{px:.0f}" y="{py:.0f}" width="{w}" height="46" rx="23" fill="{color}"/>'
        return box + text(x, y, s, 24, "#000000")
    box = f'<rect x="{px:.0f}" y="{py:.0f}" width="{w}" height="46" rx="23" fill="none" stroke="{color}" stroke-width="2"/>'
    return box + text(x, y, s, 24, color)


def watch(body, hints=("+1", "+1", "UNDO", "MENU"), labels=True):
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">',
             f'<rect width="{W}" height="{H}" fill="#0d0f12"/>']
    # Case and buttons.
    parts.append(f'<circle cx="{CX}" cy="{CY}" r="{R + 30}" fill="#1f2227" stroke="#3a3f47" stroke-width="3"/>')
    buttons = [(150, "LIGHT"), (180, "UP"), (220, "DOWN"), (32, "START"), (320, "BACK")]
    for a, name in buttons:
        x, y = pt(a, R + 38)
        parts.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="11" fill="#4a505a"/>')
        if labels:
            lx, ly = pt(a, R + 66)
            anchor = "end" if math.cos(math.radians(a)) < -0.2 else ("start" if math.cos(math.radians(a)) > 0.2 else "middle")
            parts.append(f'<text x="{lx:.0f}" y="{ly:.0f}" font-family="{FONT}" font-size="16" fill="{GRAY}" '
                         f'text-anchor="{anchor}" dominant-baseline="central">{name}</text>')
    parts.append(f'<circle cx="{CX}" cy="{CY}" r="{R}" fill="#000000"/>')
    if hints:
        up, down, back, menu = hints
        if up:
            parts += [arc(180, US), radial(180, up, US)]
        if down:
            parts += [arc(220, THEM), radial(220, down, THEM)]
        parts += [arc(320, CHROME, half=11), radial(320, back, CHROME), arc(32, CHROME), radial(32, menu, CHROME)]
    parts += body
    parts.append("</svg>")
    return "\n".join(parts)


def heart(x, y, s):
    return text(x, y, "♥ " + s, 22, SOFT, weight="normal")


def score_rows(us_pts, them_pts, us_games, them_games, serve_us=True, side="R"):
    b = []
    b.append(text(111, 180, "US", 20, US))
    b.append(text(111, 302, "THEM", 20, THEM))
    sx = 99 if side else 111
    b.append(f'<circle cx="{P(sx, 218 if serve_us else 340)[0]}" cy="{P(sx, 218 if serve_us else 340)[1]}" r="8" '
             f'fill="{US if serve_us else THEM}"/>')
    if side:
        b.append(text(125, 218 if serve_us else 340, side, 18, WHITE))
    b.append(text(235, 200, us_pts, 100, US))
    b.append(text(235, 322, them_pts, 100, THEM))
    b.append(text(355, 200, us_games, 48, SOFT))
    b.append(text(355, 322, them_games, 48, SOFT))
    x1, y1 = P(77, 260)
    b.append(f'<rect x="{x1}" y="{y1}" width="236" height="3" rx="1" fill="{LINE}"/>')
    b.append(text(355, 261, "games", 16, GRAY, weight="normal"))
    return b


def screens():
    s = {}
    # 1. Normal point.
    b = [text(227, 54, "PADEL · SET 2", 20, PADEL), text(227, 86, "6-4", 26, SOFT, weight="normal")]
    b += [pill(227, 130, "GAME POINT · US", US, False)]
    b += score_rows("40", "15", "3", "2")
    b.append(heart(227, 404, "152   41:20"))
    s["screen-score"] = watch(b)
    # 2. Tiebreak and set point.
    b = [text(227, 54, "PADEL · SET 1", 20, PADEL), text(227, 86, "TIEBREAK · first to 7", 20, WHITE)]
    b += [pill(227, 130, "SET POINT · US", US, True)]
    b += score_rows("6", "5", "6", "6", serve_us=False, side="L")
    b.append(heart(227, 404, "164   38:02"))
    s["screen-setpoint"] = watch(b)
    # 3. Game won card.
    b = []
    x, y = P(62, 122)
    b.append(f'<rect x="{x}" y="{y}" width="330" height="228" rx="36" fill="none" stroke="{US}" stroke-width="3"/>')
    b += [text(227, 160, "GAME · US", 38, US), text(200, 238, "4", 92, US, anchor="end"), text(227, 238, "–", 56, CHROME),
          text(254, 238, "2", 92, THEM, anchor="start"), pill(227, 316, "CHANGE ENDS", WHITE, True)]
    b.append(heart(227, 404, "158"))
    s["screen-game"] = watch(b, hints=None)
    # 4. Match over.
    b = [text(227, 52, "PADEL · M4", 20, PADEL), text(227, 104, "YOU WON", 48, US), text(227, 168, "6-4  7-6", 50, WHITE)]
    games = [0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 1, 1, 0, 0]
    x0 = 227 - (len(games) * 12 - 4) / 2
    for i, g in enumerate(games):
        h = 12 if g else 26
        x, y = P(x0 + i * 12, 246 - h)
        b.append(f'<rect x="{x:.0f}" y="{y:.0f}" width="8" height="{h}" rx="2" fill="{THEM if g else US}"/>')
    b += [text(227, 274, "MATCHES TODAY", 16, GRAY, weight="normal"), text(205, 314, "3", 50, US, anchor="end"),
          text(227, 314, "–", 34, CHROME), text(249, 314, "1", 50, THEM, anchor="start"),
          pill(227, 368, "START · new match", PADEL, True), text(227, 410, "BACK · undo", 16, GRAY, weight="normal")]
    s["screen-result"] = watch(b, hints=(None, None, "", ""))
    # 5. Who serves first.
    b = [text(227, 60, "PADEL", 20, PADEL), text(227, 112, "Who serves first?", 30, WHITE)]
    for y, name, c in [(206, "US", US), (316, "THEM", THEM)]:
        x, yy = P(77, y - 38)
        b.append(f'<rect x="{x}" y="{yy}" width="300" height="76" rx="38" fill="none" stroke="{c}" stroke-width="3"/>')
        b.append(text(227, y, name, 34, c))
    b.append(text(227, 400, "UP = us · DOWN = them", 18, GRAY, weight="normal"))
    s["screen-serve"] = watch(b, hints=("", "", None, None)) if False else watch(
        b + [arc(180, US), arc(220, THEM)], hints=None)
    return s


os.makedirs(OUT, exist_ok=True)
for name, svg in screens().items():
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write(svg)
print("ok", len(screens()))
