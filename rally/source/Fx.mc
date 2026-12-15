import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

// Win animations. A game or set win plays one scene from a pool of 10, in random order
// (a shuffled bag: every scene once before any repeat, never the same one twice in a row).
// A won match plays the trophy scene, then confetti on the result screen.
// Scenes never block input: a new point or an undo replaces or stops them.

const SC_SMASH = 0;       // racket smash, the ball hits the glass of the screen and bursts
const SC_SIGNATURE = 1;   // padel: back glass bounce · badminton: feather rain · volleyball: spike into sand
const SC_NETCORD = 2;     // ball clips the net tape, wobbles, drops over
const SC_RALLY = 3;       // top-down court, fast rally, winner at the end
const SC_LOB = 4;         // high lob with a shadow, lands with dust
const SC_BOUNCE = 5;      // three bounces, a ring at each
const SC_ZOOM = 6;        // ball spins toward the eye, then bursts into pieces
const SC_COMET = 7;       // ball runs once around the bezel with a tail
const SC_SPIN = 8;        // racket (volleyball: ball) spins with sparks
const SC_FIREWORKS = 9;   // three rockets with the sport's ball as head
const SC_COUNT = 10;      // size of the random pool
const SC_TROPHY = 10;     // won match only

const SCENE_MS = [1300, 1500, 1300, 1500, 1300, 1300, 1200, 1300, 1300, 1600, 1500];
const CONFETTI_MS = 3000;
const FRAME_MS = 50;

const SX = 227;   // screen center
const SY = 227;

// ---- easing and helpers (pure, unit tested) ----

function clamp01(t as Numeric) as Float {
    var f = t.toFloat();
    return f < 0.0 ? 0.0 : (f > 1.0 ? 1.0 : f);
}

// Progress of a sub-phase [a, b] of t, 0..1.
function seg(t as Numeric, a as Numeric, b as Numeric) as Float {
    return clamp01((t - a) / (b - a).toFloat());
}

function easeOut(t as Float) as Float {
    var u = 1.0 - t;
    return 1.0 - u * u * u;
}

function easeIn(t as Float) as Float {
    return t * t * t;
}

function easeInOut(t as Float) as Float {
    if (t < 0.5) {
        return 4.0 * t * t * t;
    }
    var u = -2.0 * t + 2.0;
    return 1.0 - u * u * u / 2.0;
}

// Goes a little past 1, then settles (overshoot).
function easeBack(t as Float) as Float {
    var u = t - 1.0;
    return 1.0 + 2.70158 * u * u * u + 1.70158 * u * u;
}

// Repeatable random number 0..1 for particle i of an animation with this seed.
function rnd(seed as Number, i as Number) as Float {
    var x = (seed * 7919 + i * 104729 + 12345) & 0x7FFFFFFF;
    x = ((x >> 13) ^ x) & 0x7FFFFFFF;
    x = (x * 1103515245 + 12345) & 0x7FFFFFFF;
    return ((x >> 8) & 0xFFFF) / 65535.0;
}

function absF(v as Numeric) as Numeric {
    return v < 0 ? -v : v;
}

// ---- setting: animations on / off (pause menu), stored ----

var gAnim as Boolean? = null;

function animEnabled() as Boolean {
    if (gAnim == null) {
        gAnim = true;
        try {
            var v = Application.Storage.getValue("anim");
            if (v instanceof Boolean) {
                gAnim = v;
            }
        } catch (e) {
            dbg("anim setting read failed");
        }
    }
    return gAnim as Boolean;
}

function setAnimEnabled(on as Boolean) as Void {
    gAnim = on;
    try {
        Application.Storage.setValue("anim", on);
    } catch (e) {
        dbg("anim setting write failed");
    }
}

class Fx {
    var scene as Number = -1;
    var at as Number = 0;
    var dur as Number = 0;
    var side as Number = US;
    var sport as Number = SPORT_PADEL;
    var seed as Number = 1;
    var confettiAt as Number = 0;
    var confettiUntil as Number = 0;
    hidden var _bag as Array<Number> = [] as Array<Number>;
    hidden var _last as Number = -1;
    hidden var _col as Number = C_US;

    function initialize(s as Number) {
        sport = s;
        Math.srand(System.getTimer());
    }

    // Next scene of the shuffled bag.
    function nextScene() as Number {
        if (_bag.size() == 0) {
            for (var i = 0; i < SC_COUNT; i++) {
                _bag.add(i);
            }
            for (var i = SC_COUNT - 1; i > 0; i--) {
                var j = Math.rand() % (i + 1);
                var tmp = _bag[i];
                _bag[i] = _bag[j];
                _bag[j] = tmp;
            }
            if (_bag[0] == _last) {
                _bag[0] = _bag[SC_COUNT - 1];
                _bag[SC_COUNT - 1] = _last;
            }
        }
        var s = _bag[0];
        _bag = _bag.slice(1, null);
        _last = s;
        return s;
    }

    // Starts the scene for a game, set or match win. Returns its length in ms (0: animations off).
    function play(ev as Number, winner as Number, now as Number) as Number {
        stop();
        if (!animEnabled()) {
            return 0;
        }
        side = winner;
        at = now;
        seed = Math.rand() % 10000 + 1;
        if (ev == EV_MATCH && winner == US) {
            scene = SC_TROPHY;
        } else {
            scene = nextScene();
        }
        dur = SCENE_MS[scene];
        if (scene == SC_TROPHY) {
            confettiAt = now + dur;
            confettiUntil = confettiAt + CONFETTI_MS;
        }
        dbg("fx scene " + scene);
        return dur;
    }

    function stop() as Void {
        scene = -1;
        confettiUntil = 0;
    }

    function active(now as Number) as Boolean {
        return scene >= 0 && now >= at && now - at < dur;
    }

    function confetti(now as Number) as Boolean {
        return now >= confettiAt && now < confettiUntil;
    }

    function busy(now as Number) as Boolean {
        return active(now) || (confettiUntil > 0 && now < confettiUntil);
    }

    // ---- drawing ----

    function draw(dc as Graphics.Dc, now as Number) as Void {
        var t = clamp01((now - at) / dur.toFloat());
        _col = side == US ? C_US : C_THEM;
        if (scene == SC_SMASH) {
            smash(dc, t);
        } else if (scene == SC_SIGNATURE) {
            if (sport == SPORT_BADMINTON) {
                featherRain(dc, t);
            } else if (sport == SPORT_VOLLEY) {
                spike(dc, t);
            } else {
                glass(dc, t);
            }
        } else if (scene == SC_NETCORD) {
            netcord(dc, t);
        } else if (scene == SC_RALLY) {
            rally(dc, t);
        } else if (scene == SC_LOB) {
            lob(dc, t);
        } else if (scene == SC_BOUNCE) {
            bounce(dc, t);
        } else if (scene == SC_ZOOM) {
            zoom(dc, t);
        } else if (scene == SC_COMET) {
            comet(dc, t);
        } else if (scene == SC_SPIN) {
            spin(dc, t);
        } else if (scene == SC_FIREWORKS) {
            fireworks(dc, t);
        } else if (scene == SC_TROPHY) {
            trophy(dc, t);
        }
    }

    // Falling confetti over the result screen.
    function drawConfetti(dc as Graphics.Dc, now as Number) as Void {
        var k = clamp01((now - confettiAt) / CONFETTI_MS.toFloat());
        var colors = [C_US, C_THEM, C_GOLD, C_WHITE, sportColor(sport)];
        var out = seg(k, 0.75, 1.0);
        for (var i = 0; i < 40; i++) {
            var fall = 520 + 380 * rnd(seed, i + 100);
            var y = -20 - 240 * rnd(seed, i + 50) + fall * k;
            if (y < -12 || y > 470) {
                continue;
            }
            var x = 20 + 414 * rnd(seed, i) + Math.sin(k * 7.0 + i) * 18;
            var ang = k * 9.0 * (rnd(seed, i + 150) - 0.5) * 2.0 + i;
            // The piece turns over while it falls: its width goes through zero.
            var flip = 0.15 + absF(Math.cos(k * 14.0 + i * 1.7)) * 0.85;
            var piece = [[-7 * flip, -3.5], [7 * flip, -3.5], [7 * flip, 3.5], [-7 * flip, 3.5]] as Array<Array<Numeric>>;
            dc.setColor(fade(colors[i % 5] as Number, out), Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(xform(piece, x, y, 1.0, ang.toFloat()));
        }
    }

    // ---- shared effects ----

    hidden function ball(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, spinA as Float, ang as Float) as Void {
        drawBall(dc, sport, x, y, r, spinA, ang);
    }

    // Fading dots behind a moving ball, in the winner's color. pts: older first.
    hidden function trail(dc as Graphics.Dc, pts as Array<Array<Numeric>>, r as Numeric) as Void {
        var n = pts.size();
        for (var i = 0; i < n; i++) {
            var k = (i + 1).toFloat() / (n + 1);
            dc.setColor(fade(_col, 0.85 - 0.6 * k), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(toN(pts[i][0]), toN(pts[i][1]), toN(r * (0.35 + 0.5 * k)));
        }
    }

    hidden function ring(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, k as Float, color as Number, pen as Number) as Void {
        if (k >= 1.0 || r < 1) {
            return;
        }
        dc.setColor(fade(color, k), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen);
        dc.drawCircle(toN(x), toN(y), toN(r));
        dc.setPenWidth(1);
    }

    // Flat ring on the ground (landing spot).
    hidden function groundRing(dc as Graphics.Dc, x as Numeric, y as Numeric, k as Float, size as Number) as Void {
        if (k <= 0.0 || k >= 1.0) {
            return;
        }
        var e = easeOut(k);
        dc.setColor(fade(_col, k), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawEllipse(toN(x), toN(y), toN(8 + size * e), toN(3 + size * 0.28 * e));
        dc.setPenWidth(1);
    }

    // Lines going out from a center.
    hidden function rays(dc as Graphics.Dc, x as Numeric, y as Numeric, k as Float, n as Number, r0 as Numeric, r1 as Numeric, color as Number) as Void {
        var e = easeOut(k);
        dc.setColor(fade(color, k), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        for (var i = 0; i < n; i++) {
            var a = 2.0 * PI_F * i / n + rnd(seed, i + 300) * 0.3;
            var inner = r0 + (r1 - r0) * e * 0.55;
            var outer = r0 + (r1 - r0) * e;
            dc.drawLine(toN(x + inner * Math.cos(a)), toN(y + inner * Math.sin(a)),
                toN(x + outer * Math.cos(a)), toN(y + outer * Math.sin(a)));
        }
        dc.setPenWidth(1);
    }

    // Pieces flying out from (x, y) with gravity. colors: picked in turn.
    hidden function pieces(dc as Graphics.Dc, x as Numeric, y as Numeric, k as Float, n as Number,
            speed as Numeric, gravity as Numeric, colors as Array<Number>, size as Numeric) as Void {
        if (k <= 0.0 || k >= 1.0) {
            return;
        }
        var e = easeOut(k);
        for (var i = 0; i < n; i++) {
            var a = 2.0 * PI_F * i / n + rnd(seed, i + 400) * 0.5;
            var sp = speed * (0.55 + 0.45 * rnd(seed, i + 450));
            var px = x + Math.cos(a) * sp * e;
            var py = y + Math.sin(a) * sp * e + gravity * k * k;
            dc.setColor(fade(colors[i % colors.size()], k * k), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(toN(px), toN(py), toN(size * (1.0 - k * 0.7) + 1));
        }
    }

    // Soft shadow on the ground under a ball that is h px high.
    hidden function shadow(dc as Graphics.Dc, x as Numeric, gy as Number, h as Numeric) as Void {
        var k = clamp01(h / 260.0);
        dc.setColor(mix(0x30343B, C_BG, k * 0.6), Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(toN(x), gy + 3, toN(18 - 9 * k), toN(5 - 2 * k));
    }

    hidden function ground(dc as Graphics.Dc, y as Number, k as Float) as Void {
        dc.setColor(fade(C_CHROME, k), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawLine(48, y, 406, y);
        dc.setPenWidth(1);
    }

    // Side view net at x, from top to the ground y.
    hidden function sideNet(dc as Graphics.Dc, x as Number, top as Number, y as Number, k as Float, shake as Numeric) as Void {
        dc.setColor(fade(C_CHROME, k), Graphics.COLOR_TRANSPARENT);
        for (var yy = top + 8; yy < y; yy += 9) {
            dc.drawLine(x - 7, yy, x + 7, yy);
        }
        dc.drawLine(x - 7, top, x - 7, y);
        dc.drawLine(x + 7, top, x + 7, y);
        dc.setColor(fade(C_WHITE, k), Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x - 10, toN(top - 3 + shake), 20, 6, 2);
    }

    // The end fade of a scene: 0 before `from`, 1 at the end.
    hidden function outro(t as Float, from as Float) as Float {
        return seg(t, from, 1.0);
    }

    // Flight direction (radians) between two points, for the shuttle.
    hidden function dir(x0 as Numeric, y0 as Numeric, x1 as Numeric, y1 as Numeric) as Float {
        if (x1 == x0 && y1 == y0) {
            return 0.0;
        }
        return Math.atan2(y1 - y0, x1 - x0).toFloat();
    }

    // ---- scene 0: smash, the ball hits the screen ----

    hidden function smash(dc as Graphics.Dc, t as Float) as Void {
        var k1 = easeIn(seg(t, 0.0, 0.3));
        var gone = seg(t, 0.3, 0.45);
        if (t < 0.45) {
            if (sport == SPORT_VOLLEY) {
                // Arm swing: three white arcs.
                dc.setColor(fade(C_WHITE, gone), Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(4);
                for (var i = 0; i < 3; i++) {
                    var a1 = toN(120 + 60 * k1 - i * 14);
                    dc.drawArc(160, 200, 60 + i * 16, Graphics.ARC_CLOCKWISE, a1 + 40, a1);
                }
                dc.setPenWidth(1);
            } else {
                drawRacket(dc, sport, 118 + 70 * k1, 150 + 34 * k1, 1.6, -1.3 + 2.0 * k1, fade(C_WHITE, gone));
            }
        }
        if (t >= 0.22 && t < 0.64) {
            var hist = [] as Array<Array<Numeric>>;
            for (var g = 4; g >= 1; g--) {
                var kg = easeIn(seg(t - g * 0.035, 0.22, 0.6));
                if (t - g * 0.035 > 0.22) {
                    hist.add([196 + 31 * kg, 166 + 61 * kg]);
                }
            }
            var k = easeIn(seg(t, 0.22, 0.6));
            var r = 9 + 58 * k;
            trail(dc, hist, r * 0.6);
            ball(dc, 196 + 31 * k, 166 + 61 * k, r, t * 18.0, dir(196, 166, 227, 227));
        }
        if (t >= 0.6) {
            var k = seg(t, 0.6, 1.0);
            if (k < 0.15) {
                dc.setColor(fade(C_WHITE, k / 0.15), Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(SX, SY, toN(70 + 40 * k));
            }
            // Cracks in the glass.
            var grow = easeOut(seg(k, 0.0, 0.35));
            dc.setColor(fade(C_SOFT, k * k), Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            for (var i = 0; i < 7; i++) {
                var a0 = 2.0 * PI_F * i / 7 + rnd(seed, i) * 0.6;
                var len = (110 + 80 * rnd(seed, i + 20)) * grow;
                var px = SX;
                var py = SY;
                for (var j = 1; j <= 4; j++) {
                    var rr = len * j / 4.0;
                    var aj = a0 + (rnd(seed, i * 7 + j + 40) - 0.5) * 0.45;
                    var nx = SX + rr * Math.cos(aj);
                    var ny = SY + rr * Math.sin(aj);
                    dc.drawLine(toN(px), toN(py), toN(nx), toN(ny));
                    px = nx;
                    py = ny;
                }
            }
            dc.setPenWidth(1);
            rays(dc, SX, SY, k, 14, 50, 210, C_WHITE);
            ring(dc, SX, SY, 60 + 150 * easeOut(k), k, _col, 6);
            if (sport == SPORT_BADMINTON) {
                featherBurst(dc, SX, SY, k, 10);
            } else {
                var c = sport == SPORT_VOLLEY ? [C_WHITE, C_VB_BLUE, C_GOLD] : [C_PADEL_BALL, C_PADEL_HI, C_WHITE];
                pieces(dc, SX, SY, k, 14, 190, 120, c as Array<Number>, 7);
            }
        }
    }

    // Feathers flying out and drifting down.
    hidden function featherBurst(dc as Graphics.Dc, x as Numeric, y as Numeric, k as Float, n as Number) as Void {
        if (k <= 0.0 || k >= 1.0) {
            return;
        }
        var e = easeOut(k);
        for (var i = 0; i < n; i++) {
            var a = 2.0 * PI_F * i / n + rnd(seed, i + 500) * 0.4;
            var sp = 120 + 70 * rnd(seed, i + 520);
            var px = x + Math.cos(a) * sp * e + Math.sin(k * 9.0 + i) * 10;
            var py = y + Math.sin(a) * sp * e + 90 * k * k;
            var ang = a + Math.sin(k * 10.0 + i) * 0.9;
            drawFeather(dc, px, py, 1.2, ang.toFloat(), fade(C_WHITE, k * k));
        }
    }

    // ---- scene 1 (padel): ball bounces off the back glass ----

    hidden function glass(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.85);
        ground(dc, 330, o);
        sideNet(dc, 200, 296, 330, o, 0);
        // Back glass with shine.
        var hit = seg(t, 0.5, 0.75);
        var gColor = hit > 0.0 && hit < 1.0 ? mix(C_WHITE, C_CHROME, hit) : C_CHROME;
        dc.setColor(fade(0x0E1A22, o), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(372, 130, 30, 200);
        dc.setColor(fade(gColor, o), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawLine(372, 130, 372, 330);
        dc.setPenWidth(2);
        dc.setColor(fade(C_LINE, o), Graphics.COLOR_TRANSPARENT);
        dc.drawLine(354, 170, 366, 150);
        dc.drawLine(350, 200, 366, 174);
        dc.setPenWidth(1);
        if (hit > 0.0 && hit < 1.0) {
            dc.setColor(fade(_col, hit), Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(3);
            for (var i = 0; i < 3; i++) {
                var r = toN(12 + 50 * easeOut(hit) - i * 12);
                if (r > 2) {
                    dc.drawArc(372, 236, r, Graphics.ARC_COUNTER_CLOCKWISE, 100, 260);
                }
            }
            dc.setPenWidth(1);
        }
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 4; g >= 1; g--) {
            var tg = t - g * 0.03;
            if (tg > 0.0) {
                hist.add(glassPos(tg));
            }
        }
        trail(dc, hist, 13);
        if (t < 0.97) {
            var p = glassPos(t);
            var q = glassPos(t + 0.01);
            shadow(dc, p[0], 330, 330 - (p[1] as Numeric));
            ball(dc, p[0], p[1], 17 - 4 * seg(t, 0.55, 1.0), t * 16.0, dir(p[0], p[1], q[0], q[1]));
        }
        // Bounce mark on the ground.
        groundRing(dc, 300, 330, seg(t, 0.32, 0.65), 40);
    }

    hidden function glassPos(t as Float) as Array<Numeric> {
        if (t < 0.32) {
            // Down to the ground behind the net.
            var k = t / 0.32;
            return [90 + 210 * k, 170 + 160 * k * k];
        }
        if (t < 0.5) {
            // Up into the glass.
            var k = (t - 0.32) / 0.18;
            return [300 + 60 * k, 330 - 94 * easeOut(k)];
        }
        // Back over the net, high.
        var k = easeOut((t - 0.5) / 0.5);
        return [360 - 230 * k, 236 - 150 * k + 40 * k * k];
    }

    // ---- scene 1 (badminton): smash, the shuttle breaks into falling feathers ----

    hidden function featherRain(dc as Graphics.Dc, t as Float) as Void {
        if (t < 0.3) {
            var k = easeIn(t / 0.3);
            var x = 360 - 130 * k;
            var y = 120 + 120 * k;
            var hist = [] as Array<Array<Numeric>>;
            for (var g = 4; g >= 1; g--) {
                var kg = easeIn(clamp01((t - g * 0.025) / 0.3));
                hist.add([360 - 130 * kg, 120 + 120 * kg]);
            }
            trail(dc, hist, 8);
            ball(dc, x, y, 26 + 10 * k, 0.0, dir(360, 120, 230, 240));
            return;
        }
        var k = seg(t, 0.3, 1.0);
        if (k < 0.12) {
            dc.setColor(fade(C_WHITE, k / 0.12), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(230, 240, 46);
        }
        ring(dc, 230, 240, 30 + 140 * easeOut(k), k, _col, 5);
        // Cork drops down.
        dc.setColor(fade(C_CORK, seg(k, 0.6, 1.0)), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(230, toN(240 + 140 * k * k), 9);
        // Feathers: thrown up, then sway down.
        for (var i = 0; i < 12; i++) {
            var a = -PI_F / 2 + (rnd(seed, i) - 0.5) * 2.6;
            var sp = 90 + 80 * rnd(seed, i + 30);
            var e = easeOut(seg(k, 0.0, 0.35));
            var fall = seg(k, 0.15, 1.0);
            var px = 230 + Math.cos(a) * sp * e + Math.sin(fall * 7.0 + i * 1.3) * 22 * fall;
            var py = 240 + Math.sin(a) * sp * e + 170 * fall * fall;
            var ang = PI_F / 2 + Math.sin(fall * 7.0 + i * 1.3) * 0.9 + a * 0.3;
            drawFeather(dc, px, py, 1.3, ang.toFloat(), fade(C_WHITE, seg(k, 0.65, 1.0)));
        }
    }

    // ---- scene 1 (volleyball): set, spike, sand flies ----

    hidden function spike(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.85);
        ground(dc, 330, o);
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 4; g >= 1; g--) {
            var tg = t - g * 0.025;
            if (tg > 0.3 && tg < 0.5) {
                hist.add(spikePos(tg));
            }
        }
        if (t < 0.5) {
            var p = spikePos(t);
            if (t > 0.3) {
                // Speed lines behind the spiked ball.
                dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                for (var i = -1; i <= 1; i++) {
                    dc.drawLine(toN(p[0] - 50 + i * 8), toN(p[1] - 80 - i * 6), toN(p[0] - 14 + i * 8), toN(p[1] - 22 - i * 6));
                }
                dc.setPenWidth(1);
                trail(dc, hist, 14);
            }
            ball(dc, p[0], p[1], 22, t * 14.0, 0.0);
        }
        var k = seg(t, 0.5, 1.0);
        if (k > 0.0) {
            groundRing(dc, 320, 330, k, 70);
            // Sand: up and down again.
            for (var i = 0; i < 18; i++) {
                var a = -PI_F / 2 + (rnd(seed, i) - 0.5) * 2.4;
                var sp = 70 + 90 * rnd(seed, i + 30);
                var px = 320 + Math.cos(a) * sp * k;
                var py = 330 + Math.sin(a) * sp * k + 260 * k * k;
                if (py <= 332) {
                    dc.setColor(fade(i % 3 == 0 ? C_WHITE : C_GOLD, k), Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(toN(px), toN(py), toN(4 - 2 * k));
                }
            }
            // Ball bounces away.
            var bx = 320 - 160 * easeOut(k);
            var by = 330 - 190 * easeOut(k) + 120 * k * k;
            ball(dc, bx, by, 22 - 8 * k, 14.0 + k * 8.0, 0.0);
        }
    }

    hidden function spikePos(t as Float) as Array<Numeric> {
        if (t < 0.3) {
            var k = easeOut(t / 0.3);
            return [180, 330 - 210 * k];
        }
        var k = easeIn(seg(t, 0.3, 0.5));
        return [180 + 140 * k, 120 + 210 * k];
    }

    // ---- scene 2: net cord ----

    hidden function netcord(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.88);
        ground(dc, 330, o);
        var wob = seg(t, 0.4, 0.62);
        var shake = wob > 0.0 && wob < 1.0 ? Math.sin(wob * PI_F * 4) * 5 * (1.0 - wob) : 0;
        sideNet(dc, SX, 226, 330, o, shake);
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 4; g >= 1; g--) {
            var tg = t - g * 0.03;
            if (tg > 0.0 && (tg < 0.4 || tg > 0.62)) {
                hist.add(netPos(tg));
            }
        }
        trail(dc, hist, 13);
        if (t < 0.95) {
            var p = netPos(t);
            var q = netPos(t + 0.01);
            shadow(dc, p[0], 330, 330 - (p[1] as Numeric));
            ball(dc, p[0], p[1], 16, t * 10.0, dir(p[0], p[1], q[0], q[1]));
        }
        if (wob > 0.0 && wob < 1.0) {
            drawSparkle(dc, SX + 22, 200, 12 * Math.sin(wob * PI_F), _col);
        }
        groundRing(dc, 268, 330, seg(t, 0.82, 1.0), 36);
    }

    hidden function netPos(t as Float) as Array<Numeric> {
        if (t < 0.4) {
            var k = t / 0.4;
            return [70 + 157 * k, 280 - 206 * k + 134 * k * k];
        }
        if (t < 0.62) {
            var w = (t - 0.4) / 0.22;
            return [SX + Math.sin(w * PI_F * 3) * 9 * (1.0 - w), 208 - absF(Math.sin(w * PI_F * 2)) * 10 * (1.0 - w)];
        }
        var k = (t - 0.62) / 0.2;
        if (k > 1.0) {
            // Small hop after the landing.
            var h = (k - 1.0) / 0.9;
            return [268 + 30 * h, 314 - 30 * Math.sin(clamp01(h) * PI_F)];
        }
        return [SX + 41 * k, 208 + 106 * k * k];
    }

    // ---- scene 3: rally on a top-down court ----

    hidden function rally(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.9);
        var cl = fade(C_CHROME, o);
        dc.setColor(cl, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRoundedRectangle(152, 118, 150, 218, 8);
        dc.setPenWidth(1);
        dc.drawLine(152, 162, 302, 162);
        dc.drawLine(152, 292, 302, 292);
        dc.drawLine(SX, 162, SX, 292);
        dc.setColor(fade(C_WHITE, o), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawLine(140, SY, 314, SY);
        dc.setPenWidth(1);
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 5; g >= 1; g--) {
            var tg = t - g * 0.018;
            if (tg > 0.0) {
                var q = rallyPos(tg);
                hist.add([q[0], q[1]]);
            }
        }
        trail(dc, hist, 9);
        var p = rallyPos(t);
        // Racket flash at each hit.
        var hitAt = [0.0, 0.3, 0.55, 0.75];
        var hitPts = [[190, 318], [262, 136], [182, 316], [272, 140]];
        for (var i = 0; i < 4; i++) {
            var hk = seg(t, hitAt[i], hitAt[i] + 0.14);
            if (hk > 0.0 && hk < 1.0) {
                var hp = hitPts[i];
                ring(dc, hp[0], hp[1], 10 + 24 * easeOut(hk), hk, C_WHITE, 3);
                rays(dc, hp[0], hp[1], hk, 6, 12, 34, C_SOFT);
            }
        }
        // Shadow, then the ball, a bit bigger high in the air.
        var h = p[2] as Float;
        dc.setColor(fade(C_LINE, o), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(toN(p[0]), toN(p[1] + 8 * h), 7);
        if (t < 0.94) {
            ball(dc, p[0], p[1], 9 + 5 * h, t * 20.0, dir(0, 0, p[3] as Numeric, p[4] as Numeric));
        }
        var land = seg(t, 0.9, 1.0);
        if (land > 0.0) {
            var fin = rallyPos(0.9);
            ring(dc, fin[0], fin[1], 10 + 50 * easeOut(land), land, _col, 4);
            rays(dc, fin[0], fin[1], land, 8, 14, 60, _col);
        }
    }

    // [x, y, height 0..1, dx, dy] at time t.
    hidden function rallyPos(t as Float) as Array<Numeric> {
        // The winner's last shot lands on the other half: US is the top row of the score screen,
        // so a US win ends at the bottom.
        var endY = side == US ? 308 : 146;
        var pts = [[190, 318], [262, 136], [182, 316], [272, 140], [214, endY]];
        var times = [0.0, 0.3, 0.55, 0.75, 0.9];
        var i = 0;
        while (i < 3 && t > times[i + 1]) {
            i++;
        }
        var a = pts[i];
        var b = pts[i + 1];
        var k = seg(t, times[i], times[i + 1]);
        var x = a[0] + (b[0] - a[0]) * k;
        var y = a[1] + (b[1] - a[1]) * k;
        return [x, y, Math.sin(k * PI_F).toFloat(), b[0] - a[0], b[1] - a[1]];
    }

    // ---- scene 4: high lob with a shadow ----

    hidden function lob(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.88);
        ground(dc, 330, o);
        sideNet(dc, SX, 290, 330, o, 0);
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 5; g >= 1; g--) {
            var tg = t - g * 0.03;
            if (tg > 0.0 && tg < 0.8) {
                hist.add(lobPos(tg));
            }
        }
        trail(dc, hist, 13);
        if (t < 0.8) {
            var p = lobPos(t);
            var q = lobPos(t + 0.01);
            var hgt = (330 - (p[1] as Numeric)) / 250.0;
            dc.setColor(fade(C_LINE, o), Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(toN(p[0]), 332, toN(14 - 8 * hgt), toN(4 - 2 * hgt));
            ball(dc, p[0], p[1], 16, t * 12.0, dir(p[0], p[1], q[0], q[1]));
        }
        var k = seg(t, 0.8, 1.0);
        groundRing(dc, 370, 330, k, 50);
        if (k > 0.0) {
            for (var i = 0; i < 12; i++) {
                var a = -PI_F / 2 + (rnd(seed, i) - 0.5) * 2.2;
                var sp = 40 + 50 * rnd(seed, i + 30);
                var py = 330 + Math.sin(a) * sp * k + 120 * k * k;
                if (py <= 332) {
                    dc.setColor(fade(C_SOFT, k), Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(toN(370 + Math.cos(a) * sp * k), toN(py), 3);
                }
            }
            drawSparkle(dc, 370, 290, 16 * Math.sin(k * PI_F), _col);
        }
    }

    hidden function lobPos(t as Float) as Array<Numeric> {
        var k = easeInOut(clamp01(t / 0.8));
        var x = 70 + 300 * k;
        var y = 318 - 196 * 4.0 * k * (1.0 - k) + 12 * k;
        return [x, y];
    }

    // ---- scene 5: three bounces ----

    hidden function bounce(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.88);
        ground(dc, 330, o);
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 4; g >= 1; g--) {
            var tg = t - g * 0.025;
            if (tg > 0.0) {
                hist.add(bouncePos(tg));
            }
        }
        trail(dc, hist, 13);
        var p = bouncePos(t);
        var q = bouncePos(t + 0.01);
        if ((p[0] as Numeric) < 420) {
            shadow(dc, p[0], 330, 330 - (p[1] as Numeric));
            ball(dc, p[0], p[1], 16, t * 14.0, dir(p[0], p[1], q[0], q[1]));
        }
        var hits = [0.3, 0.55, 0.75];
        var xs = [150, 255, 330];
        for (var i = 0; i < 3; i++) {
            groundRing(dc, xs[i], 330, seg(t, hits[i], hits[i] + 0.3), 44 - i * 10);
        }
    }

    hidden function bouncePos(t as Float) as Array<Numeric> {
        var times = [0.0, 0.3, 0.55, 0.75, 1.0];
        var xs = [40, 150, 255, 330, 430];
        var hs = [190, 150, 90, 50];
        var i = 0;
        while (i < 3 && t > times[i + 1]) {
            i++;
        }
        var k = seg(t, times[i], times[i + 1]);
        var x = xs[i] + (xs[i + 1] - xs[i]) * k;
        var y = 0.0;
        if (i == 0) {
            // First part: falling from the left top.
            y = 316 - hs[0] * (1.0 - k * k);
        } else {
            y = 316 - hs[i] * 4.0 * k * (1.0 - k);
        }
        return [x, y];
    }

    // ---- scene 6: zoom toward the eye, then burst ----

    hidden function zoom(dc as Graphics.Dc, t as Float) as Void {
        if (t < 0.6) {
            var k = easeIn(t / 0.6);
            var r = 10 + 150 * k;
            ring(dc, SX, SY, r + 18, 0.6, _col, 3);
            ball(dc, SX, SY, r, t * 22.0, -PI_F / 2 + t * 6.0);
            return;
        }
        var k = seg(t, 0.6, 1.0);
        var c = sport == SPORT_VOLLEY ? [C_WHITE, C_VB_BLUE, C_GOLD]
            : (sport == SPORT_BADMINTON ? [C_WHITE, C_CORK, C_SOFT] : [C_PADEL_BALL, C_PADEL_HI, C_WHITE]);
        pieces(dc, SX, SY, k, 28, 200, 60, c as Array<Number>, 11);
        ring(dc, SX, SY, 160 + 60 * easeOut(k), k, _col, 6);
        if (sport == SPORT_BADMINTON) {
            featherBurst(dc, SX, SY, k, 8);
        }
    }

    // ---- scene 7: comet around the bezel ----

    hidden function comet(dc as Graphics.Dc, t as Float) as Void {
        var start = (side == US ? ANG_UP : ANG_DOWN) * PI_F / 180.0;
        if (t < 0.8) {
            var hist = [] as Array<Array<Numeric>>;
            for (var g = 14; g >= 1; g--) {
                var tg = t - g * 0.012;
                if (tg > 0.0) {
                    hist.add(cometPos(tg, start));
                }
            }
            trail(dc, hist, 18);
            var p = cometPos(t, start);
            var q = cometPos(t + 0.01, start);
            ball(dc, p[0], p[1], 16, t * 20.0, dir(p[0], p[1], q[0], q[1]));
            return;
        }
        var k = seg(t, 0.8, 1.0);
        var p = cometPos(0.8, start);
        var e = easeIn(k);
        var x = (p[0] as Numeric) + (SX - (p[0] as Numeric)) * e;
        var y = (p[1] as Numeric) + (SY - (p[1] as Numeric)) * e;
        if (k < 0.8) {
            ball(dc, x, y, 14 + 20 * e, k * 10.0, dir(p[0], p[1], SX, SY));
        } else {
            var f = seg(k, 0.8, 1.0);
            ring(dc, SX, SY, 30 + 120 * f, f, _col, 6);
            rays(dc, SX, SY, f, 12, 30, 150, C_WHITE);
        }
    }

    hidden function cometPos(t as Float, start as Float) as Array<Numeric> {
        // Clockwise on the screen: angle goes down.
        var a = start - 2.0 * PI_F * easeInOut(clamp01(t / 0.8));
        return [SX + 198 * Math.cos(a), SY - 198 * Math.sin(a)];
    }

    // ---- scene 8: racket spin with sparks ----

    hidden function spin(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.85);
        // Sparks: each starts at its own time and flies out.
        for (var i = 0; i < 20; i++) {
            var b = rnd(seed, i) * 0.6;
            var k = seg(t, b, b + 0.35);
            if (k <= 0.0 || k >= 1.0) {
                continue;
            }
            var a = 2.0 * PI_F * rnd(seed, i + 40);
            var r0 = 50 + 140 * easeOut(k);
            var r1 = r0 + 16 * (1.0 - k);
            var c = i % 3 == 0 ? C_WHITE : (i % 3 == 1 ? _col : C_GOLD);
            dc.setColor(fade(c, k), Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(4);
            dc.drawLine(toN(SX + r0 * Math.cos(a)), toN(SY + r0 * Math.sin(a)), toN(SX + r1 * Math.cos(a)), toN(SY + r1 * Math.sin(a)));
            dc.setPenWidth(1);
        }
        var turn = 4.0 * PI_F * easeOut(seg(t, 0.0, 0.8));
        var grow = easeBack(seg(t, 0.0, 0.35));
        if (sport == SPORT_VOLLEY) {
            ball(dc, SX, SY, 70 * grow * (1.0 - 0.3 * o), turn, 0.0);
        } else {
            drawRacket(dc, sport, SX, SY - 20, 1.9 * grow * (1.0 - 0.3 * o), turn.toFloat(), fade(C_WHITE, o * 0.8));
            // The ball orbits the racket head.
            var ba = turn * 1.5;
            ball(dc, SX + 90 * Math.cos(ba), SY - 20 + 90 * Math.sin(ba), 11, turn, (ba + PI_F / 2).toFloat());
        }
    }

    // ---- scene 9: fireworks ----

    hidden function fireworks(dc as Graphics.Dc, t as Float) as Void {
        var xs = [140, 314, SX];
        var tops = [150, 140, 196];
        var starts = [0.0, 0.16, 0.32];
        var colors = [_col, C_WHITE, sportColor(sport)];
        for (var i = 0; i < 3; i++) {
            var k = seg(t, starts[i], starts[i] + 0.26);
            if (k > 0.0 && k < 1.0) {
                var e = easeOut(k);
                var y = 400 - (400 - (tops[i] as Number)) * e;
                // Sparkling tail under the rocket.
                for (var j = 1; j <= 6; j++) {
                    dc.setColor(fade(mix(C_GOLD, C_WHITE, 0.3), 0.25 + j * 0.12), Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(toN((xs[i] as Number) + (rnd(seed, j + i * 9) - 0.5) * 6), toN(y + 12 + j * 9), toN(4 - j * 0.5));
                }
                ball(dc, xs[i] as Number, y, 11, t * 10.0, -PI_F / 2);
            }
            var b = seg(t, starts[i] + 0.26, starts[i] + 0.68);
            if (b > 0.0 && b < 1.0) {
                var e = easeOut(b);
                var cx = xs[i] as Number;
                var cy = tops[i] as Number;
                if (b < 0.18) {
                    // Flash at the burst.
                    dc.setColor(fade(C_WHITE, b / 0.18), Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(cx, cy, toN(14 + 30 * b));
                }
                var n = 22;
                var col = colors[i] as Number;
                for (var j = 0; j < n; j++) {
                    var a = 2.0 * PI_F * j / n + rnd(seed, i * 40 + j) * 0.2;
                    var r = (78 + 30 * rnd(seed, i * 40 + j + 20)) * e;
                    var sag = 46 * b * b;
                    var px = cx + r * Math.cos(a);
                    var py = cy + r * Math.sin(a) + sag;
                    // Streak from the inside: looks like a burning spark.
                    var r2 = r * 0.72;
                    dc.setColor(fade(col, 0.35 + 0.65 * b), Graphics.COLOR_TRANSPARENT);
                    dc.setPenWidth(3);
                    dc.drawLine(toN(cx + r2 * Math.cos(a)), toN(cy + r2 * Math.sin(a) + sag * 0.7), toN(px), toN(py));
                    dc.setPenWidth(1);
                    dc.setColor(fade(mix(col, C_WHITE, 0.4), b * b), Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(toN(px), toN(py), toN(5 - 3 * b));
                    if (j % 5 == 0) {
                        drawSparkle(dc, px, py + 6, 10 * (1.0 - b), fade(C_WHITE, b));
                    }
                }
            }
        }
    }

    // ---- won match: trophy with turning light rays ----

    hidden function trophy(dc as Graphics.Dc, t as Float) as Void {
        var cy = 222;
        var grow = easeOut(seg(t, 0.0, 0.3));
        // Light rays behind.
        var dim = mix(C_GOLD, C_BG, 0.72);
        dc.setColor(dim, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 12; i++) {
            var a = 2.0 * PI_F * i / 12 + t * 1.2;
            var r = 200 * grow;
            var w = 0.11;
            dc.fillPolygon([[SX, cy],
                [toN(SX + r * Math.cos(a - w)), toN(cy + r * Math.sin(a - w))],
                [toN(SX + r * Math.cos(a + w)), toN(cy + r * Math.sin(a + w))]]);
        }
        var s = 1.7 * easeBack(seg(t, 0.1, 0.5));
        var y = cy + 90 * (1.0 - easeOut(seg(t, 0.1, 0.5)));
        if (s > 0.05) {
            drawTrophy(dc, SX, y, s.toFloat());
        }
        // Sparkles pop one after another.
        var spots = [[150, 130], [310, 150], [130, 270], [320, 290], [230, 96], [190, 330]];
        for (var i = 0; i < spots.size(); i++) {
            var k = seg(t, 0.35 + i * 0.08, 0.6 + i * 0.08);
            if (k > 0.0 && k < 1.0) {
                drawSparkle(dc, spots[i][0], spots[i][1], 16 * Math.sin(k * PI_F), i % 2 == 0 ? C_WHITE : C_GOLD);
            }
        }
        // The ball of the sport rests at the foot of the cup.
        var bk = seg(t, 0.5, 0.75);
        if (bk > 0.0) {
            var bx = 330 - 60 * easeOut(bk);
            ball(dc, bx, cy + 68, 13, (1.0 - bk) * 8.0, PI_F);
        }
    }
}
