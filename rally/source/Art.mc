import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Vector art for the animations: balls, rackets, shuttle, feather, trophy.
// Drawn with Dc primitives. The volleyball and the rackets are drawn once into cached
// bitmaps (sprites), then turned and scaled each frame. Angles are in radians, screen y goes down.

const C_PADEL_BALL = 0xD8F03A;
const C_PADEL_HI = 0xF3FFA8;
const C_PADEL_DARK = 0x8FA617;
const C_SEAM = 0xFFFFFF;
const C_TENNIS_BALL = 0xD8E83A;
const C_TENNIS_HI = 0xF1F8A6;
const C_TENNIS_DARK = 0x8E9C16;
const C_SQUASH_BALL = 0x26292F;
const C_SQUASH_HI = 0x454A54;
const C_SQUASH_RIM = 0x737A86;
const C_SQUASH_DOT = 0xFFD21F;
const C_VB_BLUE = 0x1D56C9;
const C_VB_YELLOW = 0xF6C42E;
const C_VB_WHITE = 0xF2F4F8;
const C_VB_RIM = 0x0E2350;
const C_VB_SEAM = 0x16203A;
const C_GOLD = 0xFFC93C;
const C_GOLD_DARK = 0xB8860B;
const C_CORK = 0xE8D9B8;
const C_STRING = 0x9AA3AE;
const C_STRING_HI = 0xC9D0D8;
const C_CARBON = 0x22252B;
const C_CARBON_HI = 0x40454E;
const C_GRIP = 0x2B2E34;
const C_GRIP_LINE = 0x4C525C;
const C_GUARD = 0x3A3D44;
const C_SHAFT = 0xBFC5CD;

// Strip colors of a volleyball, outer-middle-outer, for the panels on the x, y and z axes.
const VB_STRIPS = [[C_VB_YELLOW, C_VB_BLUE, C_VB_YELLOW], [C_VB_BLUE, C_VB_WHITE, C_VB_BLUE],
    [C_VB_YELLOW, C_VB_WHITE, C_VB_YELLOW]];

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
        dc.drawLine(S(p[i][0]), S(p[i][1]), S(p[i + 1][0]), S(p[i + 1][1]));
    }
    if (closed && n > 2) {
        dc.drawLine(S(p[n - 1][0]), S(p[n - 1][1]), S(p[0][0]), S(p[0][1]));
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
    } else if (sport == SPORT_TENNIS) {
        drawTennisBall(dc, x, y, r, spin);
    } else if (sport == SPORT_SQUASH) {
        drawSquashBall(dc, x, y, r, spin);
    } else {
        drawPadelBall(dc, x, y, r, spin);
    }
}

// Flat main color of a ball, for a squashed ball on contact (the shuttle has none: white).
// The squash ball is black on a black screen: its light rim color is used.
function ballColor(sport as Number) as Number {
    if (sport == SPORT_PADEL) {
        return C_PADEL_BALL;
    } else if (sport == SPORT_TENNIS) {
        return C_TENNIS_BALL;
    } else if (sport == SPORT_SQUASH) {
        return C_SQUASH_RIM;
    }
    return C_WHITE;
}

function drawPadelBall(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spin as Float) as Void {
    // Light from the top left: dark base, lit body shifted up-left, then a highlight.
    dc.setColor(C_PADEL_DARK, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(x), S(y), S(r));
    dc.setColor(C_PADEL_BALL, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(x - r * 0.1), S(y - r * 0.1), S(r * 0.88));
    if (r >= 6) {
        dc.setColor(C_PADEL_HI, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x - r * 0.35), S(y - r * 0.35), S(r * 0.28));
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
        dc.setPenWidth(S(r >= 12 ? toN(r / 9.0 + 1) : 2));
        polyline(dc, xform(pts, x, y, r.toFloat(), spin), false);
        dc.setPenWidth(S(1));
    }
}

// Tennis ball: yellow-green felt, lit from the top left, with the white seam as two curves
// that bend in from the left and the right side. Cheap like the padel ball: no sprite needed.
function drawTennisBall(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spin as Float) as Void {
    dc.setColor(C_TENNIS_DARK, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(x), S(y), S(r));
    dc.setColor(C_TENNIS_BALL, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(x - r * 0.1), S(y - r * 0.1), S(r * 0.88));
    if (r >= 6) {
        dc.setColor(C_TENNIS_HI, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x - r * 0.35), S(y - r * 0.35), S(r * 0.24));
    }
    if (r >= 5) {
        var steps = r >= 24 ? 10 : 6;
        var left = [] as Array<Array<Numeric>>;
        var right = [] as Array<Array<Numeric>>;
        for (var i = 0; i <= steps; i++) {
            var t = -0.75 + 1.5 * i / steps;
            var px = 1.0 * Math.cos(t) - 1.42;
            var py = 1.0 * Math.sin(t);
            left.add([px, py]);
            right.add([-px, py]);
        }
        dc.setColor(C_SEAM, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(S(r >= 12 ? toN(r / 10.0 + 1) : 1));
        polyline(dc, xform(left, x, y, r.toFloat(), spin), false);
        polyline(dc, xform(right, x, y, r.toFloat(), spin), false);
        dc.setPenWidth(S(1));
    }
}

// Squash ball: small and black, with two yellow dots. A light rim keeps it seen on the
// black screen. spin turns the dots.
function drawSquashBall(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spin as Float) as Void {
    dc.setColor(C_SQUASH_RIM, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(x), S(y), S(r));
    var ri = r >= 8 ? r - 1.5 : r - 1;
    dc.setColor(C_SQUASH_BALL, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(x + r * 0.04), S(y + r * 0.04), S(ri));
    if (r >= 6) {
        dc.setColor(C_SQUASH_HI, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x - r * 0.34), S(y - r * 0.34), S(r * 0.26));
    }
    if (r >= 4) {
        dc.setColor(C_SQUASH_DOT, Graphics.COLOR_TRANSPARENT);
        var dr = toN(r * 0.13 + 0.6);
        var a = xp(-0.28, 0.06, x, y, r.toFloat(), spin);
        var b = xp(0.28, 0.06, x, y, r.toFloat(), spin);
        dc.fillCircle(S(a[0]), S(a[1]), S(dr));
        dc.fillCircle(S(b[0]), S(b[1]), S(dr));
    }
}

// Volleyball as a real sphere: 6 panels of 3 strips each (a cube blown up to a sphere).
// Next panels have their strips at right angles, like a real ball. spin turns the ball in 3D;
// each strip part is lit from the top left, so the ball looks round.
// The vector ball is too slow for every frame (watchdog), so a frame draws two cached
// pictures: the panels, turned by spin, then the light from the top left, not turned:
// a shade picture multiplied in and a shine picture added (half size, they are smooth).
function drawVolleyball(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spin as Float) as Void {
    var rf = r.toFloat();
    if (rf < 7) {
        dc.setColor(C_VB_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x), S(y), S(r));
        dc.setColor(C_VB_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x - r * 0.3), S(y - r * 0.3), S(r * 0.75));
        return;
    }
    var ref = rf <= 12 ? 12 : (rf <= 24 ? 24 : (rf <= 44 ? 44 : 76));
    var w = ref * 2 + 4;
    var c = w / 2.0;
    var panels = sprite("vb" + ref, w, w, SPR_VOLLEY, ref, 0, c, c);
    if (panels == null && gSprDefer) {
        // For the one frame until the picture is there: a flat ball, no deep vector code.
        dc.setColor(C_VB_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x), S(y), S(r));
        return;
    }
    if (panels == null) {
        drawVolleyballVec(dc, x, y, r, spin, false);
        return;
    }
    drawSprite(dc, panels, c, c, x, y, rf / ref, spin, null);
    var lr = ref / 2;
    var lw = lr * 2 + 4;
    var lc = lw / 2.0;
    var shade = dc has :setBlendMode ? sprite("vs" + ref, lw, lw, SPR_SHADE, lr, 0, lc, lc) : null;
    var shine = shade != null ? sprite("vh" + ref, lw, lw, SPR_SHINE, lr, 0, lc, lc) : null;
    if (shade == null || shine == null) {
        if (rf >= 14) {
            dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(S(x - rf * 0.36), S(y - rf * 0.44), S(rf * 0.09 + 0.5));
        }
        return;
    }
    dc.setBlendMode(Graphics.BLEND_MODE_MULTIPLY);
    drawSprite(dc, shade, lc, lc, x, y, rf / lr, 0.0, null);
    dc.setBlendMode(Graphics.BLEND_MODE_ADDITIVE);
    drawSprite(dc, shine, lc, lc, x, y, rf / lr, 0.0, null);
    dc.setBlendMode(Graphics.BLEND_MODE_DEFAULT);
}

// The ball with vectors; the sphere points are made once per detail level (vbMesh).
// flat: no light from the top left (for the cached picture: the light is drawn on top).
function drawVolleyballVec(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spin as Float, flat as Boolean) as Void {
    var rf = r.toFloat();
    if (rf < 7) {
        return;
    }
    var level = rf >= 30 ? 2 : (rf >= 14 ? 1 : 0);
    var segs = VB_SEGS[level];
    var n = VB_PTS[level];
    var cols = segs * n + 1;
    var mesh = vbMesh(level);
    var verts = mesh[0];
    var norms = mesh[1];
    // Turn: around the vertical axis (spin), a fixed tilt toward the viewer, a slow roll.
    var ca = Math.cos(spin * 0.7);
    var sa = Math.sin(spin * 0.7);
    var cb = 0.8525;   // cos 0.55
    var sb = 0.5227;   // sin 0.55
    var cc = Math.cos(spin * 0.25);
    var sc = Math.sin(spin * 0.25);
    var nv = verts.size() / 3;
    var pts = new Array<[Numeric, Numeric]>[nv];
    var zs = new Array<Float>[nv];
    for (var i = 0; i < nv; i++) {
        var vx = verts[3 * i];
        var vz = verts[3 * i + 2];
        var x1 = vx * ca + vz * sa;
        var z1 = vz * ca - vx * sa;
        var vy = verts[3 * i + 1];
        var y1 = vy * cb - z1 * sb;
        var z2 = vy * sb + z1 * cb;
        var qx = x1 * cc - y1 * sc;
        var qy = x1 * sc + y1 * cc;
        if (z2 < 0.0) {
            // Behind the edge: put it on the outline of the ball.
            var l = Math.sqrt(qx * qx + qy * qy);
            if (l > 0.0) {
                qx = qx / l;
                qy = qy / l;
            }
        }
        pts[i] = [x + rf * qx, y + rf * qy];
        zs[i] = z2.toFloat();
    }
    dc.setColor(C_VB_RIM, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(x), S(y), S(r));
    var k = 0;
    for (var f = 0; f < 6; f++) {
        var strips = VB_STRIPS[f / 2] as Array<Number>;
        var base = f * 4 * cols;
        for (var j = 0; j < 3; j++) {
            for (var m = 0; m < segs; m++) {
                var vx = norms[k];
                var vy = norms[k + 1];
                var vz = norms[k + 2];
                k += 3;
                var x1 = vx * ca + vz * sa;
                var z1 = vz * ca - vx * sa;
                var y1 = vy * cb - z1 * sb;
                var z2 = vy * sb + z1 * cb;
                if (z2 < -0.45) {
                    continue;
                }
                var nx = x1 * cc - y1 * sc;
                var ny = x1 * sc + y1 * cc;
                var poly = new Array<[Numeric, Numeric]>[2 * n + 2];
                var a0 = base + j * cols + m * n;
                var a1 = base + (j + 1) * cols + m * n;
                for (var i = 0; i <= n; i++) {
                    poly[i] = pts[a0 + i];
                    poly[2 * n + 1 - i] = pts[a1 + i];
                }
                // Light from the top left, toward the viewer.
                var lam = flat ? 0.8 + 0.2 * z2 : -0.42 * nx - 0.52 * ny + 0.74 * z2;
                var col = mix(strips[j], 0x000000, (0.7 - 0.7 * (lam > 0.0 ? lam : 0.0)).toFloat());
                if (lam > 0.88 && !flat) {
                    col = mix(col, 0xFFFFFF, ((lam - 0.88) * 3.0).toFloat());
                }
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(SP(poly));
            }
        }
    }
    if (rf >= 9) {
        // Seams: the 4 lines of each panel along its strips. Together they cover every edge once.
        dc.setColor(C_VB_SEAM, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(S(rf >= 44 ? 2 : 1));
        for (var f = 0; f < 6; f++) {
            for (var e = 0; e < 4; e++) {
                var b = f * 4 * cols + e * cols;
                for (var i = 0; i < cols - 1; i++) {
                    if (zs[b + i] > -0.05 || zs[b + i + 1] > -0.05) {
                        var p = pts[b + i];
                        var q = pts[b + i + 1];
                        dc.drawLine(S(p[0]), S(p[1]), S(q[0]), S(q[1]));
                    }
                }
            }
        }
        dc.setPenWidth(S(1));
    }
    if (rf >= 14 && !flat) {
        dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x - rf * 0.36), S(y - rf * 0.44), S(rf * 0.09 + 0.5));
    }
}

// Strip parts and points per part edge, for the detail levels small, middle, large.
const VB_SEGS = [1, 1, 3];
const VB_PTS = [3, 4, 2];

var gVbMesh as Array<Array<Array<Float>>?> = [null, null, null] as Array<Array<Array<Float>>?>;

// Sphere points of a volleyball for one detail level: [verts, normals], flat x, y, z lists.
// verts: per panel f (x-, x+, y-, y+, z-, z+), per line e (4, between and around the
// 3 strips), points along the strips. normals: per panel, strip and strip part, its middle.
function vbMesh(level as Number) as Array<Array<Float>> {
    var cached = gVbMesh[level];
    if (cached != null) {
        return cached;
    }
    var segs = VB_SEGS[level];
    var n = VB_PTS[level];
    var cols = segs * n + 1;
    var verts = [] as Array<Float>;
    var norms = [] as Array<Float>;
    for (var f = 0; f < 6; f++) {
        var a = f / 2;
        var sg = f % 2 == 0 ? -1.0 : 1.0;
        for (var e = 0; e < 4; e++) {
            for (var i = 0; i < cols; i++) {
                verts.addAll(vbSphere(a, sg, -1.0 + 2.0 * i / (cols - 1), -1.0 + e * 2.0 / 3.0));
            }
        }
        for (var j = 0; j < 3; j++) {
            for (var m = 0; m < segs; m++) {
                norms.addAll(vbSphere(a, sg, -1.0 + (2.0 * m + 1.0) / segs, -1.0 + (2.0 * j + 1.0) / 3.0));
            }
        }
    }
    var mesh = [verts, norms] as Array<Array<Float>>;
    gVbMesh[level] = mesh;
    return mesh;
}

// Cube face a (side sg), strip coordinates dv (along the strips) and ev (across), both -1..1,
// to a point on the unit sphere [x, y, z]. Strips of face a run along axis (a + 1) % 3.
function vbSphere(a as Number, sg as Float, dv as Float, ev as Float) as Array<Float> {
    var p = [0.0, 0.0, 0.0] as Array<Float>;
    p[a] = sg;
    p[(a + 1) % 3] = dv;
    p[(a + 2) % 3] = ev;
    var x2 = p[0] * p[0];
    var y2 = p[1] * p[1];
    var z2 = p[2] * p[2];
    // Cube to sphere with even panel sizes.
    return [p[0] * Math.sqrt(1.0 - y2 / 2.0 - z2 / 2.0 + y2 * z2 / 3.0),
        p[1] * Math.sqrt(1.0 - z2 / 2.0 - x2 / 2.0 + z2 * x2 / 3.0),
        p[2] * Math.sqrt(1.0 - x2 / 2.0 - y2 / 2.0 + x2 * y2 / 3.0)] as Array<Float>;
}

// Shuttle with the cork at the front: ang is the flight direction.
function drawShuttle(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float) as Void {
    var skirt = [[-3, -5], [-3, 5], [-26, 13], [-26, -13]] as Array<Array<Numeric>>;
    dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(xform(skirt, x, y, s, ang)));
    if (s >= 0.5) {
        dc.setColor(C_STRING, Graphics.COLOR_TRANSPARENT);
        var lines = [[[-3, 0], [-26, 0]], [[-3, -3], [-26, -8]], [[-3, 3], [-26, 8]]];
        for (var i = 0; i < lines.size(); i++) {
            var a = xp(lines[i][0][0], lines[i][0][1], x, y, s, ang);
            var b = xp(lines[i][1][0], lines[i][1][1], x, y, s, ang);
            dc.drawLine(S(a[0]), S(a[1]), S(b[0]), S(b[1]));
        }
        // Band around the skirt.
        var b1 = xp(-12, -8, x, y, s, ang);
        var b2 = xp(-12, 8, x, y, s, ang);
        dc.drawLine(S(b1[0]), S(b1[1]), S(b2[0]), S(b2[1]));
    }
    var cork = xp(1, 0, x, y, s, ang);
    dc.setColor(C_CORK, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(S(cork[0]), S(cork[1]), S(6 * s + 1));
}

// One feather, pointing along ang.
function drawFeather(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    var shape = [[0, 0], [6, -4], [18, -4], [25, 0], [18, 4], [6, 4]] as Array<Array<Numeric>>;
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(xform(shape, x, y, s, ang)));
    var a = xp(-6, 0, x, y, s, ang);
    var b = xp(25, 0, x, y, s, ang);
    dc.setColor(C_STRING, Graphics.COLOR_TRANSPARENT);
    dc.drawLine(S(a[0]), S(a[1]), S(b[0]), S(b[1]));
}

// ---- rackets ----

// Racket of a sport (padel, badminton, tennis, squash); (x, y) is the head center, the handle points along ang + 90°.
// Volleyball has no racket: nothing is drawn.
// From s = 0.3 the racket is a cached picture, turned and scaled: made in the brightest form
// of the color, then darkened with a tint to the given color.
function drawRacket(dc as Graphics.Dc, sport as Number, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    drawRacketFaded(dc, sport, x, y, s, ang, color, 0.0);
}

// drawRacket of color faded by k to the background (k = 1: gone). The picture is keyed on the
// unfaded color and the fade is only the tint: a fading racket keeps one cached picture.
function drawRacketFaded(dc as Graphics.Dc, sport as Number, x as Numeric, y as Numeric, s as Float, ang as Float,
        color as Number, k as Float) as Void {
    var kind = racketKind(sport);
    if (kind < 0) {
        return;
    }
    if (s >= 0.3 || (gSprDefer && s > 0.02)) {
        var r = (color >> 16) & 0xFF;
        var g = (color >> 8) & 0xFF;
        var b = color & 0xFF;
        var m0 = r > g ? r : g;
        m0 = m0 > b ? m0 : b;
        // Brightest channel of the faded color, the same way as fade() computes it.
        var m = k <= 0.0 ? m0 : (k >= 1.0 ? 0 : toN(m0 - m0 * k));
        if (m < 6) {
            return;
        }
        // Brightest form of the color, in steps of 8.
        var base = (brightCh(r, m0) << 16) | (brightCh(g, m0) << 8) | brightCh(b, m0);
        var ref = s >= 1.2 ? 2.0 : 1.0;
        // Picture size per racket (local units): [width, head center from the top, height].
        var box = RACKET_BOX[kind - SPR_PADEL] as Array<Number>;
        var w = toN(box[0] * ref);
        var top = box[1] * ref;
        var h = toN(box[2] * ref);
        var bmp = sprite(RACKET_KEY[kind - SPR_PADEL] + ref + "/" + base, w, h, kind,
            ref, base, w / 2.0, top.toFloat());
        if (bmp != null) {
            drawSprite(dc, bmp, w / 2.0, top.toFloat(), x, y, s / ref, ang, m >= 250 ? null : (m << 16) | (m << 8) | m);
            return;
        }
    }
    if (gSprDefer) {
        // Not on the score pages: the vector racket needs too much stack there. It comes with the next frame.
        return;
    }
    drawRacketVec(dc, kind, x, y, s, ang, k > 0.0 ? fade(color, k) : color);
}

// Builds the cached pictures a scene needs first (white racket, small volleyball) before the
// first scene, so its first frame does not pay for them. Also forgets old failures: memory may be free now.
function prebuildSprites(sport as Number) as Void {
    gSprFail = {} as Dictionary<String, Boolean>;
    var kind = racketKind(sport);
    if (kind >= 0) {
        var box = RACKET_BOX[kind - SPR_PADEL] as Array<Number>;
        var w = box[0] * 2;
        sprite(RACKET_KEY[kind - SPR_PADEL] + 2.0 + "/" + 0xFFFFFF, w, box[2] * 2, kind,
            2.0, 0xFFFFFF, w / 2.0, (box[1] * 2).toFloat());
    } else if (sport == SPORT_VOLLEY) {
        var w = 12 * 2 + 4;
        sprite("vb12", w, w, SPR_VOLLEY, 12, 0, w / 2.0, w / 2.0);
    }
}

// Sprite kind of the racket of a sport; -1: no racket (volleyball).
function racketKind(sport as Number) as Number {
    if (sport == SPORT_PADEL) {
        return SPR_PADEL;
    } else if (sport == SPORT_BADMINTON) {
        return SPR_BADMINTON;
    } else if (sport == SPORT_TENNIS) {
        return SPR_TENNIS;
    } else if (sport == SPORT_SQUASH) {
        return SPR_SQUASH;
    }
    return -1;
}

function drawRacketVec(dc as Graphics.Dc, kind as Number, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    if (kind == SPR_PADEL) {
        drawPadelRacketVec(dc, x, y, s, ang, color);
    } else if (kind == SPR_BADMINTON) {
        drawBadmintonRacketVec(dc, x, y, s, ang, color);
    } else if (kind == SPR_TENNIS) {
        drawTennisRacketVec(dc, x, y, s, ang, color);
    } else if (kind == SPR_SQUASH) {
        drawSquashRacketVec(dc, x, y, s, ang, color);
    }
}

// Per racket sprite kind, from SPR_PADEL to SPR_SQUASH (in this order): picture box and cache key.
const RACKET_BOX = [[58, 35, 116], [48, 30, 126], [56, 31, 126], [44, 31, 128]];
const RACKET_KEY = ["p", "b", "t", "q"];

function brightCh(c as Number, m as Number) as Number {
    var v = (c * 255 / m + 4) / 8 * 8;
    return v > 255 ? 255 : v;
}

// ---- cached pictures (sprites) ----

const SPR_VOLLEY = 0;
const SPR_SHADE = 1;
const SPR_PADEL = 2;
const SPR_BADMINTON = 3;
const SPR_TENNIS = 4;
const SPR_SQUASH = 5;
const SPR_SHINE = 6;

var gSprites as Dictionary<String, Graphics.BufferedBitmapReference> = {} as Dictionary<String, Graphics.BufferedBitmapReference>;
// Keys of pictures that could not be made: not tried again on every frame (cleared by prebuildSprites).
var gSprFail as Dictionary<String, Boolean> = {} as Dictionary<String, Boolean>;

// The stack of a watch app is small, and a stack overflow can not be caught. The score pages draw deep in
// the call tree, so they do not make pictures there: sprite() only notes what is missing (gSprDefer),
// and buildWantedSprite() makes it at the start of the next frame, where the stack is almost empty.
var gSprDefer as Boolean = false;
var gSprWant as Dictionary<String, Array> = {} as Dictionary<String, Array>;

// Makes one missing picture. One per frame, so no frame gets slow.
function buildWantedSprite() as Void {
    var keys = gSprWant.keys();
    if (keys.size() == 0) {
        return;
    }
    var q = gSprWant.get(keys[0]) as Array;
    gSprWant.remove(keys[0]);
    gSprDefer = false;
    sprite(q[0] as String, q[1] as Number, q[2] as Number, q[3] as Number, q[4] as Numeric, q[5] as Number,
        q[6] as Float, q[7] as Float);
}

// A picture made once with the vector code on a clear background, then reused.
// (px, py) is the center of the art in it; a is its size (ball radius or racket scale).
// null when the device has no room or no drawBitmap2: the caller uses vectors then.
function sprite(key as String, w as Number, h as Number, kind as Number, a as Numeric, color as Number,
        px as Float, py as Float) as Graphics.BufferedBitmap? {
    var ref = gSprites.get(key);
    if (ref != null) {
        var b = ref.get();
        if (b instanceof Graphics.BufferedBitmap) {
            return b;
        }
        gSprites.remove(key);
    }
    if (!(Graphics has :createBufferedBitmap) || !(Graphics has :AffineTransform) || gSprFail.hasKey(key)) {
        return null;
    }
    if (gSprDefer) {
        if (gSprWant.size() < 8) {
            gSprWant.put(key, [key, w, h, kind, a, color, px, py]);
        }
        return null;
    }
    try {
        if (gSprites.size() >= 16) {
            gSprites = {} as Dictionary<String, Graphics.BufferedBitmapReference>;
        }
        var nr = Graphics.createBufferedBitmap({ :width => S(w) + 1, :height => S(h) + 1,
            :alphaBlending => Graphics.ALPHA_BLENDING_FULL });
        var bmp = nr.get();
        if (!(bmp instanceof Graphics.BufferedBitmap)) {
            gSprFail.put(key, true);
            return null;
        }
        var bdc = bmp.getDc();
        bdc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_TRANSPARENT);
        bdc.clear();
        if (bdc has :setAntiAlias) {
            bdc.setAntiAlias(true);
        }
        if (kind == SPR_VOLLEY) {
            drawVolleyballVec(bdc, px, py, a, 0.6, true);
        } else if (kind == SPR_SHADE) {
            drawBallShade(bdc, px, py, a);
        } else if (kind == SPR_SHINE) {
            drawBallShine(bdc, px, py, a);
        } else {
            drawRacketVec(bdc, kind, px, py, a.toFloat(), 0.0, color);
        }
        gSprites.put(key, nr);
        return bmp;
    } catch (e) {
        gSprFail.put(key, true);
        return null;
    }
}

// Draws a sprite with its point (px, py) at (x, y), scaled by k and turned by ang.
function drawSprite(dc as Graphics.Dc, bmp as Graphics.BufferedBitmap, px as Float, py as Float,
        x as Numeric, y as Numeric, k as Float, ang as Float, tint as Number?) as Void {
    var t = new Graphics.AffineTransform();
    t.translate(x * gK, y * gK);   // design pixels, like the art drawn into the sprite
    if (ang != 0.0) {
        t.rotate(ang);
    }
    t.scale(k, k);
    t.translate(-px * gK, -py * gK);
    var opts = { :transform => t, :filterMode => Graphics.FILTER_MODE_BILINEAR };
    if (tint != null) {
        opts[:tintColor] = tint;
    }
    dc.drawBitmap2(0, 0, bmp, opts);
}

// Shade of a ball lit from the top left, to multiply in: white (no change) around the
// ball and at the lit spot, darker toward the bottom right edge. Later circles cover earlier ones.
function drawBallShade(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric) as Void {
    var rf = r.toFloat();
    dc.setColor(0xFFFFFF, 0xFFFFFF);
    dc.clear();
    var n = 10;
    for (var i = 0; i < n; i++) {
        var k = i / (n - 1.0);
        var g = toN(255 * (0.4 + 0.6 * Math.pow(k, 0.6)));
        dc.setColor((g << 16) | (g << 8) | g, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x - rf * 0.26 * k), S(y - rf * 0.32 * k), S(rf * (1.0 - 0.6 * k)));
    }
}

// Shine of a ball, to add: black (no change) except a soft bright spot at the top left.
function drawBallShine(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric) as Void {
    var rf = r.toFloat();
    dc.setColor(0x000000, 0x000000);
    dc.clear();
    var n = 6;
    for (var i = 0; i < n; i++) {
        var k = i / (n - 1.0);
        var g = toN(255 * (0.06 + 0.64 * Math.pow(k, 1.6)));
        dc.setColor((g << 16) | (g << 8) | g, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(S(x - rf * 0.36), S(y - rf * 0.42), S(rf * (0.36 - 0.3 * k) + 0.5));
    }
}

// How much a racket color is faded to the background: 1.0 = full, less = dimmer.
// The fixed parts (carbon, grip, strings) fade the same way as the frame color.
function colorDim(c as Number) as Float {
    var r = (c >> 16) & 0xFF;
    var g = (c >> 8) & 0xFF;
    var b = c & 0xFF;
    var m = r > g ? r : g;
    m = m > b ? m : b;
    var k = m / 204.0;
    return k >= 1.0 ? 1.0 : k;
}

function dimC(c as Number, dim as Float) as Number {
    return dim >= 1.0 ? c : mix(c, 0x000000, 1.0 - dim);
}

// Screen points moved by (dx, dy): a fixed light, whatever the racket angle.
function shiftPts(p as Array<[Numeric, Numeric]>, dx as Numeric, dy as Numeric) as Array<[Numeric, Numeric]> {
    var out = [] as Array<[Numeric, Numeric]>;
    for (var i = 0; i < p.size(); i++) {
        out.add([p[i][0] + dx, p[i][1] + dy]);
    }
    return out;
}

// Grip with overgrip wrap and a butt cap, from y0 to y1 (local units), w = half width.
function drawGrip(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float,
        y0 as Numeric, y1 as Numeric, w as Numeric, color as Number, dim as Float) as Void {
    dc.setColor(dimC(C_GRIP, dim), Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(xform([[-w, y0], [w, y0], [w + 0.6, y1], [-w - 0.6, y1]], x, y, s, ang)));
    if (s >= 0.5) {
        dc.setColor(dimC(C_GRIP_LINE, dim), Graphics.COLOR_TRANSPARENT);
        for (var gy = y0 + 3; gy + 4 < y1; gy += 5) {
            var a = xp(-w, gy, x, y, s, ang);
            var b = xp(w, gy + 4, x, y, s, ang);
            dc.drawLine(S(a[0]), S(a[1]), S(b[0]), S(b[1]));
        }
    }
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(xform([[-w - 1.5, y1], [w + 1.5, y1], [w + 1, y1 + 4], [-w - 1, y1 + 4]], x, y, s, ang)));
}

// Padel head outline: a teardrop around (0, -2), k = size (1 = outer edge of the frame).
function padelHead(k as Float, n as Number) as Array<Array<Numeric>> {
    var pts = [] as Array<Array<Numeric>>;
    for (var i = 0; i < n; i++) {
        var t = 2.0 * PI_F * i / n;
        var c = Math.cos(t);
        var low = (1.0 - c) / 2.0;
        pts.add([k * 24.0 * Math.sin(t) * (1.0 - 0.26 * low * low), -2.0 - k * 28.0 * c]);
    }
    return pts;
}

// Padel racket: frame with a top guard, carbon face with holes, open throat, wrapped grip.
// (x, y) is the head center, the handle points along ang + 90°. color is the frame color;
// a faded color fades the whole racket.
function drawPadelRacketVec(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    var dim = colorDim(color);
    var sh = 1.3 * s + 0.4;
    var n = s >= 1.0 ? 32 : 20;
    drawGrip(dc, x, y, s, ang, 42, 72, 5, color, dim);
    // Frame: a dark copy to the bottom right gives the edge its depth.
    var throat = xform([[-15, 16], [15, 16], [6, 44], [-6, 44]], x, y, s, ang);
    var outer = xform(padelHead(1.0, n), x, y, s, ang);
    dc.setColor(mix(color, 0x000000, 0.55), Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(shiftPts(throat, sh, sh)));
    dc.fillPolygon(SP(shiftPts(outer, sh, sh)));
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(throat));
    dc.fillPolygon(SP(outer));
    // Open throat.
    dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(xform([[-6, 28], [6, 28], [1.5, 38], [-1.5, 38]], x, y, s, ang)));
    // Carbon face: a lighter edge at the top left, the dark face on it.
    dc.setColor(dimC(C_CARBON_HI, dim), Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(xform(padelHead(0.84, n), x, y, s, ang)));
    dc.setColor(dimC(C_CARBON, dim), Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(shiftPts(xform(padelHead(0.8, n), x, y, s, ang), 0.6 * s, 0.6 * s)));
    if (s >= 0.5) {
        dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
        var hr = toN(1.5 * s + 0.3);
        for (var row = -3; row <= 3; row++) {
            for (var col = -3; col <= 3; col++) {
                var px = col * 6.5 + (row % 2 == 0 ? 0 : 3.25);
                var py = row * 6.5;
                // Inside the face, a bit away from its edge.
                if ((px * px) / 289.0 + ((py + 2) * (py + 2)) / 441.0 < 0.9) {
                    var p = xp(px, py - 2, x, y, s, ang);
                    dc.fillCircle(S(p[0]), S(p[1]), S(hr));
                }
            }
        }
    }
    // Top guard and a light line on the left of the frame.
    var pen = toN(3.2 * s + 0.5);
    var top = [] as Array<Array<Numeric>>;
    for (var i = -4; i <= 4; i++) {
        var t = i * 0.2;
        top.add([24.0 * Math.sin(t), -2.0 - 28.0 * Math.cos(t)]);
    }
    dc.setColor(dimC(C_GUARD, dim), Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(S(pen > 1 ? pen : 1));
    polyline(dc, xform(top, x, y, s, ang), false);
    if (s >= 0.8) {
        var left = [] as Array<Array<Numeric>>;
        for (var i = 0; i <= 8; i++) {
            var t = 3.6 + i * 0.25;
            var c = Math.cos(t);
            var low = (1.0 - c) / 2.0;
            left.add([22.5 * Math.sin(t) * (1.0 - 0.26 * low * low), -2.0 - 26.5 * c]);
        }
        dc.setPenWidth(S(1));
        dc.setColor(mix(color, 0xFFFFFF, 0.45), Graphics.COLOR_TRANSPARENT);
        polyline(dc, xform(left, x, y, s, ang), false);
    }
    dc.setPenWidth(S(1));
}

// Badminton head: an isometric (square-ish) oval, a bit narrower at the bottom.
function badmintonHead(rx as Float, ry as Float, n as Number) as Array<Array<Numeric>> {
    var pts = [] as Array<Array<Numeric>>;
    for (var i = 0; i < n; i++) {
        var t = 2.0 * PI_F * i / n;
        var sn = Math.sin(t);
        var c = Math.cos(t);
        var px = (sn < 0 ? -1 : 1) * rx * Math.pow(sn < 0 ? -sn : sn, 0.8);
        var py = (c < 0 ? 1 : -1) * ry * Math.pow(c < 0 ? -c : c, 0.8);
        if (py > 0) {
            px = px * (1.0 - 0.16 * py / ry);
        }
        pts.add([px, py]);
    }
    return pts;
}

// Half width of the badminton head (inner edge) at height py: for the string ends.
function badmintonHalfW(rx as Float, ry as Float, py as Float) as Float {
    var v = (py < 0 ? -py : py) / ry;
    if (v >= 1.0) {
        return 0.0;
    }
    var w = rx * Math.pow(1.0 - Math.pow(v, 2.5), 0.4);
    return (py > 0 ? w * (1.0 - 0.16 * py / ry) : w).toFloat();
}

// Badminton racket: isometric head with dense strings, T-joint, thin shaft, wrapped grip.
function drawBadmintonRacketVec(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    var dim = colorDim(color);
    var rx = 19.0;
    var ry = 25.0;
    drawGrip(dc, x, y, s, ang, 60, 86, 4, color, dim);
    // Shaft.
    var a = xp(0, ry, x, y, s, ang);
    var b = xp(0, 61, x, y, s, ang);
    var sw = toN(2.0 * s + 0.4);
    dc.setPenWidth(S(sw > 1 ? sw : 1));
    dc.setColor(dimC(C_SHAFT, dim), Graphics.COLOR_TRANSPARENT);
    dc.drawLine(S(a[0]), S(a[1]), S(b[0]), S(b[1]));
    // Strings: mains and crosses inside the frame.
    dc.setPenWidth(S(1));
    dc.setColor(dimC(C_STRING_HI, dim), Graphics.COLOR_TRANSPARENT);
    var sp = s >= 1.2 ? 3.4 : (s >= 0.7 ? 4.6 : 6.5);
    var irx = rx - 1.5;
    var iry = ry - 1.5;
    for (var vx = -irx + sp / 2.0; vx < irx; vx += sp) {
        var top = -iry * Math.pow(1.0 - Math.pow((vx < 0 ? -vx : vx) / irx, 2.5), 0.4);
        var bot = -top * (1.0 - 0.12 * (vx < 0 ? -vx : vx) / irx);
        var p = xp(vx, top, x, y, s, ang);
        var q = xp(vx, bot, x, y, s, ang);
        dc.drawLine(S(p[0]), S(p[1]), S(q[0]), S(q[1]));
    }
    for (var hy = -iry + sp / 2.0; hy < iry; hy += sp) {
        var hw = badmintonHalfW(irx, iry, hy);
        var p = xp(-hw, hy, x, y, s, ang);
        var q = xp(hw, hy, x, y, s, ang);
        dc.drawLine(S(p[0]), S(p[1]), S(q[0]), S(q[1]));
    }
    // T-joint and frame, with a dark edge to the bottom right and a light line on the left.
    var n = s >= 1.0 ? 32 : 20;
    var head = xform(badmintonHead(rx, ry, n), x, y, s, ang);
    var fw = toN(2.0 * s + 0.8);
    fw = fw > 1 ? fw : 1;
    var sh = 0.9 * s + 0.3;
    dc.setColor(mix(color, 0x000000, 0.55), Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(S(fw));
    polyline(dc, shiftPts(head, sh, sh), true);
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    polyline(dc, head, true);
    dc.fillPolygon(SP(xform([[-4.5, ry - 2], [4.5, ry - 2], [1.2, ry + 7], [-1.2, ry + 7]], x, y, s, ang)));
    if (fw >= 3) {
        var left = [] as Array<Array<Numeric>>;
        var pts = badmintonHead(rx - 0.6, ry - 0.6, n);
        for (var i = n * 9 / 16; i <= n * 15 / 16; i++) {
            left.add(pts[i]);
        }
        dc.setPenWidth(S(1));
        dc.setColor(mix(color, 0xFFFFFF, 0.5), Graphics.COLOR_TRANSPARENT);
        polyline(dc, xform(left, x, y, s, ang), false);
    }
    dc.setPenWidth(S(1));
}

// Tennis racket: open oval head with strings, open throat (two beams), long wrapped grip.
function drawTennisRacketVec(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    var dim = colorDim(color);
    var rx = 21.0;
    var ry = 26.0;
    drawGrip(dc, x, y, s, ang, 56, 86, 4.5, color, dim);
    // Strings: mains and crosses inside the oval (not on small rackets: the frame reads better).
    if (s >= 0.6) {
        dc.setPenWidth(S(1));
        dc.setColor(dimC(C_STRING_HI, dim), Graphics.COLOR_TRANSPARENT);
        var sp = s >= 1.2 ? 4.0 : 5.5;
        var irx = rx - 1.5;
        var iry = ry - 1.5;
        for (var vx = -irx + sp / 2.0; vx < irx; vx += sp) {
            var hh = iry * Math.sqrt(1.0 - (vx * vx) / (irx * irx));
            var p = xp(vx, -hh, x, y, s, ang);
            var q = xp(vx, hh, x, y, s, ang);
            dc.drawLine(S(p[0]), S(p[1]), S(q[0]), S(q[1]));
        }
        for (var hy = -iry + sp / 2.0; hy < iry; hy += sp) {
            var hw = irx * Math.sqrt(1.0 - (hy * hy) / (iry * iry));
            var p = xp(-hw, hy, x, y, s, ang);
            var q = xp(hw, hy, x, y, s, ang);
            dc.drawLine(S(p[0]), S(p[1]), S(q[0]), S(q[1]));
        }
    }
    // Frame, throat beams and shaft, with a dark edge to the bottom right and a light line on the left.
    var n = s >= 1.0 ? 32 : 20;
    var head = xform(ellipsePts(0, 0, rx, ry, n), x, y, s, ang);
    var beams = [xp(-9, 23, x, y, s, ang), xp(-2.5, 50, x, y, s, ang), xp(9, 23, x, y, s, ang), xp(2.5, 50, x, y, s, ang)];
    var fw = toN(2.6 * s + 0.8);
    fw = fw > 1 ? fw : 1;
    var sh = 0.9 * s + 0.3;
    var shaft = xform([[-3, 48], [3, 48], [4.5, 57], [-4.5, 57]], x, y, s, ang);
    dc.setPenWidth(S(fw));
    dc.setColor(mix(color, 0x000000, 0.55), Graphics.COLOR_TRANSPARENT);
    polyline(dc, shiftPts(head, sh, sh), true);
    for (var i = 0; i < 4; i += 2) {
        dc.drawLine(S(beams[i][0] + sh), S(beams[i][1] + sh), S(beams[i + 1][0] + sh), S(beams[i + 1][1] + sh));
    }
    dc.fillPolygon(SP(shiftPts(shaft, sh, sh)));
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    polyline(dc, head, true);
    for (var i = 0; i < 4; i += 2) {
        dc.drawLine(S(beams[i][0]), S(beams[i][1]), S(beams[i + 1][0]), S(beams[i + 1][1]));
    }
    dc.fillPolygon(SP(shaft));
    if (fw >= 3) {
        var left = [] as Array<Array<Numeric>>;
        var pts = ellipsePts(0, 0, rx - 0.6, ry - 0.6, n);
        for (var i = n * 9 / 16; i <= n * 13 / 16; i++) {
            left.add(pts[i]);
        }
        dc.setPenWidth(S(1));
        dc.setColor(mix(color, 0xFFFFFF, 0.5), Graphics.COLOR_TRANSPARENT);
        polyline(dc, xform(left, x, y, s, ang), false);
    }
    dc.setPenWidth(S(1));
}

// Squash head: a narrow teardrop around (0, 2), the point at the bottom runs into the shaft.
// k = size (1 = middle of the frame line).
function squashHead(k as Float, n as Number) as Array<Array<Numeric>> {
    var pts = [] as Array<Array<Numeric>>;
    for (var i = 0; i < n; i++) {
        var t = 2.0 * PI_F * i / n;
        pts.add([squashX(k, t), 2.0 - k * 28.0 * Math.cos(t)]);
    }
    return pts;
}

function squashX(k as Float, t as Float) as Float {
    var low = (1.0 - Math.cos(t)) / 2.0;
    return (k * 16.0 * Math.sin(t) * (1.0 - 0.5 * low * low)).toFloat();
}

// Height where a main string at |vx| meets the head: the top end (upper) or the bottom end.
// x grows on the upper half and shrinks on the lower half, so a few halving steps find it.
function squashMainY(k as Float, vx as Float, upper as Boolean) as Float {
    var lo = upper ? 0.0 : PI_F / 2;
    var hi = upper ? PI_F / 2 : PI_F;
    for (var i = 0; i < 10; i++) {
        var mid = (lo + hi) / 2.0;
        var inside = squashX(k, mid) < vx;
        if (inside == upper) {
            lo = mid;
        } else {
            hi = mid;
        }
    }
    return (2.0 - k * 28.0 * Math.cos((lo + hi) / 2.0)).toFloat();
}

// Squash racket: narrow teardrop head with strings, thin long shaft, wrapped grip.
function drawSquashRacketVec(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, ang as Float, color as Number) as Void {
    var dim = colorDim(color);
    drawGrip(dc, x, y, s, ang, 62, 88, 3.5, color, dim);
    // Strings (not on small rackets).
    if (s >= 0.6) {
        dc.setPenWidth(S(1));
        dc.setColor(dimC(C_STRING_HI, dim), Graphics.COLOR_TRANSPARENT);
        var sp = s >= 1.2 ? 3.6 : 5.0;
        var ki = 0.9;
        for (var vx = -12.0 + sp / 2.0; vx < 12.0; vx += sp) {
            var ax = (vx < 0 ? -vx : vx).toFloat();
            var p = xp(vx, squashMainY(ki, ax, true), x, y, s, ang);
            var q = xp(vx, squashMainY(ki, ax, false), x, y, s, ang);
            dc.drawLine(S(p[0]), S(p[1]), S(q[0]), S(q[1]));
        }
        var top = 2.0 - ki * 28.0;
        var bot = 2.0 + ki * 28.0;
        for (var hy = top + sp / 2.0; hy < bot - 4.0; hy += sp) {
            var c = (2.0 - hy) / (ki * 28.0);
            var hw = squashX(ki, Math.acos(c > 1.0 ? 1.0 : (c < -1.0 ? -1.0 : c)).toFloat());
            var p = xp(-hw, hy, x, y, s, ang);
            var q = xp(hw, hy, x, y, s, ang);
            dc.drawLine(S(p[0]), S(p[1]), S(q[0]), S(q[1]));
        }
    }
    // Frame and shaft, with a dark edge to the bottom right and a light line on the left.
    var n = s >= 1.0 ? 32 : 20;
    var head = xform(squashHead(1.0, n), x, y, s, ang);
    var a = xp(0, 29, x, y, s, ang);
    var b = xp(0, 63, x, y, s, ang);
    var fw = toN(2.2 * s + 0.8);
    fw = fw > 1 ? fw : 1;
    var sw = toN(1.8 * s + 0.4);
    sw = sw > 1 ? sw : 1;
    var sh = 0.9 * s + 0.3;
    dc.setColor(mix(color, 0x000000, 0.55), Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(S(sw));
    dc.drawLine(S(a[0] + sh), S(a[1] + sh), S(b[0] + sh), S(b[1] + sh));
    dc.setPenWidth(S(fw));
    polyline(dc, shiftPts(head, sh, sh), true);
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    polyline(dc, head, true);
    dc.setPenWidth(S(sw));
    dc.drawLine(S(a[0]), S(a[1]), S(b[0]), S(b[1]));
    if (fw >= 3) {
        var left = [] as Array<Array<Numeric>>;
        var pts = squashHead(0.96, n);
        for (var i = n * 9 / 16; i <= n * 15 / 16; i++) {
            left.add(pts[i]);
        }
        dc.setPenWidth(S(1));
        dc.setColor(mix(color, 0xFFFFFF, 0.5), Graphics.COLOR_TRANSPARENT);
        polyline(dc, xform(left, x, y, s, ang), false);
    }
    dc.setPenWidth(S(1));
}

// ---- trophy ----

function drawTrophy(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float) as Void {
    var cup = [[-30, -40], [30, -40], [26, -12], [14, 6], [-14, 6], [-26, -12]] as Array<Array<Numeric>>;
    dc.setColor(C_GOLD, Graphics.COLOR_TRANSPARENT);
    if (dc has :drawArc) {
        dc.setPenWidth(S(6 * s + 1));
        dc.drawArc(S(x - 30 * s), S(y - 26 * s), S(13 * s), Graphics.ARC_COUNTER_CLOCKWISE, 90, 270);
        dc.drawArc(S(x + 30 * s), S(y - 26 * s), S(13 * s), Graphics.ARC_CLOCKWISE, 90, 270);
        dc.setPenWidth(S(1));
    }
    dc.fillPolygon(SP(xform(cup, x, y, s, 0.0)));
    var stem = [[-5, 6], [5, 6], [8, 24], [-8, 24]] as Array<Array<Numeric>>;
    dc.fillPolygon(SP(xform(stem, x, y, s, 0.0)));
    var base = [[-22, 24], [22, 24], [22, 34], [-22, 34]] as Array<Array<Numeric>>;
    dc.setColor(C_GOLD_DARK, Graphics.COLOR_TRANSPARENT);
    dc.fillPolygon(SP(xform(base, x, y, s, 0.0)));
    // Shine.
    dc.setColor(0xFFF1B8, Graphics.COLOR_TRANSPARENT);
    var shine = [[-20, -36], [-12, -36], [-14, -14], [-19, -18]] as Array<Array<Numeric>>;
    dc.fillPolygon(SP(xform(shine, x, y, s, 0.0)));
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
    dc.fillPolygon(SP(out));
}
