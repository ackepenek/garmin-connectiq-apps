import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Vector art for the animations: balls, rackets, shuttle, feather, trophy.
// Only Dc primitives, no bitmaps. Angles are in radians, screen y goes down.

const C_PADEL_BALL = 0xD8F03A;
const C_PADEL_HI = 0xF3FFA8;
const C_PADEL_DARK = 0x8FA617;
const C_VB_SHADE = 0xA9B4C2;
const C_SEAM = 0xFFFFFF;
const C_VB_BLUE = 0x2F6FD6;
const C_GOLD = 0xFFC93C;
const C_GOLD_DARK = 0xB8860B;
const C_CORK = 0xE8D9B8;
const C_STRING = 0x9AA3AE;

const PI_F = 3.14159265;

function toN(v as Numeric) as Number {
    return v.toNumber();
}

// Blend of color a into color b; k = 0 gives a, k = 1 gives b.
function mix(a as Number, b as Number, k as Float) as Number {
    if (k <= 0.0) {
        return a;
    }
    if (k >= 1.0) {
        return b;
    }
    var ra = (a >> 16) & 0xFF;
    var ga = (a >> 8) & 0xFF;
    var ba = a & 0xFF;
    var r = ra + (((b >> 16) & 0xFF) - ra) * k;
    var g = ga + (((b >> 8) & 0xFF) - ga) * k;
    var bl = ba + ((b & 0xFF) - ba) * k;
    return (r.toNumber() << 16) | (g.toNumber() << 8) | bl.toNumber();
}

// Fades a color to the black background (k = 1: gone).
function fade(c as Number, k as Float) as Number {
    return mix(c, 0x000000, k);
}

// Local points: scale by s, rotate by ang, move to (x, y).
function xform(pts as Array<Array<Numeric>>, x as Numeric, y as Numeric, s as Float, ang as Float) as Array<[Numeric, Numeric]> {
    var c = Math.cos(ang);
    var sn = Math.sin(ang);
    var out = [] as Array<[Numeric, Numeric]>;
    for (var i = 0; i < pts.size(); i++) {
        var px = pts[i][0] * s;
        var py = pts[i][1] * s;
        out.add([toN(x + px * c - py * sn), toN(y + px * sn + py * c)]);
    }
    return out;
}

// One local point, transformed.
function xp(px as Numeric, py as Numeric, x as Numeric, y as Numeric, s as Float, ang as Float) as Array<Number> {
    var c = Math.cos(ang);
    var sn = Math.sin(ang);
    return [toN(x + (px * c - py * sn) * s), toN(y + (px * sn + py * c) * s)];
}

// Ellipse outline as local points (n points).
function ellipsePts(cx as Numeric, cy as Numeric, rx as Numeric, ry as Numeric, n as Number) as Array<Array<Numeric>> {
    var out = [] as Array<Array<Numeric>>;
    for (var i = 0; i < n; i++) {
        var a = 2.0 * PI_F * i / n;
        out.add([cx + rx * Math.cos(a), cy + ry * Math.sin(a)]);
    }
    return out;
}

function polyline(dc as Graphics.Dc, p as Array<[Numeric, Numeric]>, closed as Boolean) as Void {
    var n = p.size();
    for (var i = 0; i < n - 1; i++) {
        dc.drawLine(p[i][0], p[i][1], p[i + 1][0], p[i + 1][1]);
    }
    if (closed && n > 2) {
        dc.drawLine(p[n - 1][0], p[n - 1][1], p[0][0], p[0][1]);
    }
}

// ---- balls ----

// The ball of a sport. r is the radius (for the shuttle: about half its length).
// spin turns the seam or panels; ang is the flight direction (used by the shuttle).
function drawBall(dc as Graphics.Dc, sport as Number, x as Numeric, y as Numeric, r as Numeric, spin as Float, ang as Float) as Void {
    if (r < 1) {
        return;
    }
    if (sport == SPORT_BADMINTON) {
        drawShuttle(dc, x, y, (r / 15.0).toFloat(), ang);
    } else if (sport == SPORT_VOLLEY) {
        drawVolleyball(dc, x, y, r, spin);
    } else {
        drawPadelBall(dc, x, y, r, spin);
    }
}

function drawPadelBall(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spin as Float) as Void {
    // Light from the top left: dark base, lit body shifted up-left, then a highlight.
    dc.setColor(C_PADEL_DARK, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(toN(x), toN(y), toN(r));
    dc.setColor(C_PADEL_BALL, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(toN(x - r * 0.1), toN(y - r * 0.1), toN(r * 0.88));
    if (r >= 6) {
        dc.setColor(C_PADEL_HI, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(toN(x - r * 0.35), toN(y - r * 0.35), toN(r * 0.28));
    }
    if (r >= 5) {
        // Seam: an S curve across the ball.
        var pts = [] as Array<Array<Numeric>>;
        var steps = r >= 24 ? 16 : 8;
        for (var i = 0; i <= steps; i++) {
            var u = -1.0 + 2.0 * i / steps;
            pts.add([u * 0.8, Math.sin(u * PI_F) * 0.34]);
        }
        dc.setColor(C_SEAM, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(r >= 12 ? toN(r / 9.0 + 1) : 2);
        polyline(dc, xform(pts, x, y, r.toFloat(), spin), false);
        dc.setPenWidth(1);
    }
}

function drawVolleyball(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spin as Float) as Void {
    dc.setColor(C_VB_SHADE, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(toN(x), toN(y), toN(r));
    dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(toN(x - r * 0.1), toN(y - r * 0.1), toN(r * 0.88));
    if (r < 5) {
        return;
    }
    // Three curved panel lines from the center.
    dc.setColor(C_VB_BLUE, Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(r >= 30 ? 5 : (r >= 12 ? 3 : 2));
    for (var k = 0; k < 3; k++) {
        var pts = [] as Array<Array<Numeric>>;
        for (var i = 0; i <= 5; i++) {
            var u = i / 5.0;
            pts.add([u * 0.97, Math.sin(u * PI_F) * 0.32]);
        }
        polyline(dc, xform(pts, x, y, r.toFloat(), spin + k * 2.0 * PI_F / 3.0), false);
    }
    dc.setColor(C_GOLD, Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(r >= 20 ? 3 : 2);
    dc.drawCircle(toN(x), toN(y), toN(r));
    dc.setPenWidth(1);
}

// Shuttle with the cork at the front: ang is the flight direction.
function drawShuttle(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float) as Void {
    var skirt = [[-3, -5], [-3, 5], [-26, 13], [-26, -13]] as Array<Array<Numeric>>;
    dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(xform(skirt, x, y, s, ang));
    if (s >= 0.5) {
        dc.setColor(C_STRING, Graphics.COLOR_TRANSPARENT);
        var lines = [[[-3, 0], [-26, 0]], [[-3, -3], [-26, -8]], [[-3, 3], [-26, 8]]];
        for (var i = 0; i < lines.size(); i++) {
            var a = xp(lines[i][0][0], lines[i][0][1], x, y, s, ang);
            var b = xp(lines[i][1][0], lines[i][1][1], x, y, s, ang);
            dc.drawLine(a[0], a[1], b[0], b[1]);
        }
        // Band around the skirt.
        var b1 = xp(-12, -8, x, y, s, ang);
        var b2 = xp(-12, 8, x, y, s, ang);
        dc.drawLine(b1[0], b1[1], b2[0], b2[1]);
    }
    var cork = xp(1, 0, x, y, s, ang);
    dc.setColor(C_CORK, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(cork[0], cork[1], toN(6 * s + 1));
}

// One feather, pointing along ang.
function drawFeather(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    var shape = [[0, 0], [6, -4], [18, -4], [25, 0], [18, 4], [6, 4]] as Array<Array<Numeric>>;
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(xform(shape, x, y, s, ang));
    var a = xp(-6, 0, x, y, s, ang);
    var b = xp(25, 0, x, y, s, ang);
    dc.setColor(C_STRING, Graphics.COLOR_TRANSPARENT);
    dc.drawLine(a[0], a[1], b[0], b[1]);
}

// ---- rackets ----

// Racket of a sport; (x, y) is the head center, the handle points along ang + 90°.
// Volleyball has no racket: nothing is drawn.
function drawRacket(dc as Graphics.Dc, sport as Number, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    if (sport == SPORT_BADMINTON) {
        drawBadmintonRacket(dc, x, y, s, ang, color);
    } else if (sport == SPORT_PADEL) {
        drawPadelRacket(dc, x, y, s, ang, color);
    }
}

function drawPadelRacket(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    // Handle and throat first, the head covers their top.
    var handle = [[-5, 40], [5, 40], [5, 74], [-5, 74]] as Array<Array<Numeric>>;
    dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(xform(handle, x, y, s, ang));
    var throat = [[-14, 22], [14, 22], [5, 42], [-5, 42]] as Array<Array<Numeric>>;
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(xform(throat, x, y, s, ang));
    dc.fillPolygon(xform(ellipsePts(0, -2, 24, 28, 20), x, y, s, ang));
    // Holes of the face.
    if (s >= 0.6) {
        dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
        var hr = toN(2.2 * s + 0.5);
        for (var row = -2; row <= 2; row++) {
            for (var col = -2; col <= 2; col++) {
                var px = col * 8 + (row % 2 == 0 ? 0 : 4);
                var py = row * 8 - 2;
                if ((px * px) / 400.0 + (py * py) / 576.0 < 0.75) {
                    var p = xp(px, py, x, y, s, ang);
                    dc.fillCircle(p[0], p[1], hr);
                }
            }
        }
    }
    // Grip tape lines.
    dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
    for (var i = 0; i < 3; i++) {
        var a = xp(-5, 50 + i * 8, x, y, s, ang);
        var b = xp(5, 54 + i * 8, x, y, s, ang);
        dc.drawLine(a[0], a[1], b[0], b[1]);
    }
}

function drawBadmintonRacket(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    var rx = 19;
    var ry = 25;
    // Strings: chords inside the head.
    dc.setColor(C_STRING, Graphics.COLOR_TRANSPARENT);
    for (var k = -2; k <= 2; k++) {
        var vx = k * 6.5;
        var vy = ry * Math.sqrt(1.0 - (vx * vx) / (rx * rx));
        var a = xp(vx, -vy, x, y, s, ang);
        var b = xp(vx, vy, x, y, s, ang);
        dc.drawLine(a[0], a[1], b[0], b[1]);
    }
    for (var k = -3; k <= 3; k++) {
        var hy = k * 6.5;
        var hx = rx * Math.sqrt(1.0 - (hy * hy) / (ry * ry));
        var a = xp(-hx, hy, x, y, s, ang);
        var b = xp(hx, hy, x, y, s, ang);
        dc.drawLine(a[0], a[1], b[0], b[1]);
    }
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(s >= 1.5 ? 4 : (s >= 0.7 ? 3 : 2));
    polyline(dc, xform(ellipsePts(0, 0, rx, ry, 20), x, y, s, ang), true);
    var a = xp(0, ry, x, y, s, ang);
    var b = xp(0, 62, x, y, s, ang);
    dc.drawLine(a[0], a[1], b[0], b[1]);
    dc.setPenWidth(1);
    var handle = [[-4, 62], [4, 62], [4, 88], [-4, 88]] as Array<Array<Numeric>>;
    dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(xform(handle, x, y, s, ang));
}

// ---- trophy ----

function drawTrophy(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float) as Void {
    var cup = [[-30, -40], [30, -40], [26, -12], [14, 6], [-14, 6], [-26, -12]] as Array<Array<Numeric>>;
    dc.setColor(C_GOLD, Graphics.COLOR_TRANSPARENT);
    if (dc has :drawArc) {
        dc.setPenWidth(toN(6 * s + 1));
        dc.drawArc(toN(x - 30 * s), toN(y - 26 * s), toN(13 * s), Graphics.ARC_COUNTER_CLOCKWISE, 90, 270);
        dc.drawArc(toN(x + 30 * s), toN(y - 26 * s), toN(13 * s), Graphics.ARC_CLOCKWISE, 90, 270);
        dc.setPenWidth(1);
    }
    dc.fillPolygon(xform(cup, x, y, s, 0.0));
    var stem = [[-5, 6], [5, 6], [8, 24], [-8, 24]] as Array<Array<Numeric>>;
    dc.fillPolygon(xform(stem, x, y, s, 0.0));
    var base = [[-22, 24], [22, 24], [22, 34], [-22, 34]] as Array<Array<Numeric>>;
    dc.setColor(C_GOLD_DARK, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(xform(base, x, y, s, 0.0));
    // Shine.
    dc.setColor(0xFFF1B8, Graphics.COLOR_TRANSPARENT);
    var shine = [[-20, -36], [-12, -36], [-14, -14], [-19, -18]] as Array<Array<Numeric>>;
    dc.fillPolygon(xform(shine, x, y, s, 0.0));
}

// Four point star (sparkle).
function drawSparkle(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, color as Number) as Void {
    if (r < 2) {
        return;
    }
    var w = r * 0.28;
    var pts = [[x, y - r], [x + w, y - w], [x + r, y], [x + w, y + w], [x, y + r], [x - w, y + w], [x - r, y], [x - w, y - w]];
    var out = [] as Array<[Numeric, Numeric]>;
    for (var i = 0; i < pts.size(); i++) {
        out.add([toN(pts[i][0]), toN(pts[i][1])]);
    }
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(out);
}
