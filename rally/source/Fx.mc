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
const SC_DUEL = 10;       // top-down court with both players, the winner hits the last shot
const SC_SLOWMO = 11;     // slow motion hit on the racket: feathers float (badminton), fuzz and string wave (padel)
const SC_ARENA = 12;      // court in perspective with net and racket; padel: back glass, badminton: smash
const SC_SECOND = 13;     // padel: over the wall · tennis: drop shot · badminton: stack · squash: boast · volleyball: block
const SC_COUNT = 14;      // size of the random pool
const SC_TROPHY = 14;     // won match only
const SC_FINAL = 15;      // lost match: the ball rolls to a stop on the line, no party
const SC_COMEBACK = 16;   // special moments of our team, see specialMoment()
const SC_SAVED = 17;
const SC_RUN = 18;
// Scenes for a game or set that THEM won: a nice move, no fireworks.
const SC_CALM = [SC_NETCORD, SC_LOB, SC_BOUNCE, SC_RALLY, SC_DUEL];

// Slow and calm on purpose (user feedback: "a bit slower, more relaxing").
const SCENE_MS = [2700, 3100, 2700, 3200, 2800, 2700, 2600, 2800, 2700, 3200, 4400, 4600, 4200, 3000, 3100, 2800, 3400, 3200, 3400];
const CONFETTI_MS = 5000;
// Hit times of the duel scene (0..1): the winner hits 0, 2 and 4.
const DUEL_T = [0.10, 0.25, 0.40, 0.55, 0.70];
const DUEL_LAND = 0.83;
const FRAME_MS = 50;

const SX = 227;   // screen center
const SY = 227;

// Tennis and squash colors of the scenes (the balls and rackets come from Art.mc).
const C_FX_TN_BALL = 0xD8E83A;    // yellow-green felt
const C_FX_TN_DARK = 0x9AAA1E;
const C_FX_CLAY = 0xA8502E;       // clay court
const C_FX_CLAY_DUST = 0xD27A4E;
const C_FX_SQ_BALL = 0x111111;    // black squash ball
const C_FX_SQ_RIM = 0x4A4D55;     // edge of the black ball, so it shows on the black screen
const C_FX_SQ_DOT = 0xFFD400;     // yellow dot
const C_FX_SQ_FLOOR = 0xC8A06A;   // light maple wood
const C_FX_SQ_LINE = 0xD0262E;    // squash courts have red lines
const C_FX_SQ_WALL = 0xE6E6E0;    // white walls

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
    // Set before play(): the special moment of this win, its title, and the points in a row.
    var next as Number = MO_NONE;
    var nextTitle as String? = null;
    var moments as Number = 0;
    // Title of the running scene, null = the normal one.
    var title as String? = null;
    hidden var _bag as Array<Number> = [] as Array<Number>;
    hidden var _last as Number = -1;
    hidden var _col as Number = C_US;
    // Confetti: faded colors of this frame and the corners of one piece, reused each frame.
    hidden var _confCols as Array<Number> = [0, 0, 0, 0, 0] as Array<Number>;
    hidden var _confPts as Array<[Numeric, Numeric]> = [[0, 0], [0, 0], [0, 0], [0, 0]] as Array<[Numeric, Numeric]>;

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
        var mo = winner == US ? next : MO_NONE;
        next = MO_NONE;
        stop();
        if (!animEnabled()) {
            return 0;
        }
        side = winner;
        at = now;
        seed = Math.rand() % 10000 + 1;
        if (mo != MO_NONE) {
            scene = mo == MO_SAVED ? SC_SAVED : (mo == MO_COMEBACK ? SC_COMEBACK : SC_RUN);
            title = nextTitle;
        } else if (ev == EV_MATCH && winner == US) {
            scene = SC_TROPHY;
        } else if (ev == EV_MATCH) {
            scene = SC_FINAL;
        } else if (winner == THEM) {
            // Calm pool, never the same scene twice in a row.
            var i = Math.rand() % SC_CALM.size();
            if (SC_CALM[i] == _last) {
                i = (i + 1) % SC_CALM.size();
            }
            scene = SC_CALM[i] as Number;
            _last = scene;
        } else {
            scene = nextScene();
        }
        dur = SCENE_MS[scene];
        if (ev == EV_MATCH && winner == US) {
            confettiAt = now + dur;
            confettiUntil = confettiAt + CONFETTI_MS;
        }
        dbg("fx scene " + scene);
        return dur;
    }

    function stop() as Void {
        scene = -1;
        title = null;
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
            } else if (sport == SPORT_TENNIS) {
                ace(dc, t);
            } else {
                // Padel: back glass. Squash: the same shot on the front wall.
                glass(dc, t);
            }
        } else if (scene == SC_NETCORD) {
            if (sport == SPORT_SQUASH) {
                // Squash has no net: the ball dies in the nick of the front wall.
                nick(dc, t);
            } else {
                netcord(dc, t);
            }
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
        } else if (scene == SC_DUEL) {
            duel(dc, t);
        } else if (scene == SC_SLOWMO) {
            slowmo(dc, t);
        } else if (scene == SC_ARENA) {
            arena(dc, t);
        } else if (scene == SC_SECOND) {
            if (sport == SPORT_BADMINTON) {
                stack(dc, t);
            } else if (sport == SPORT_VOLLEY) {
                block(dc, t);
            } else if (sport == SPORT_TENNIS) {
                dropShot(dc, t);
            } else if (sport == SPORT_SQUASH) {
                boast(dc, t);
            } else {
                overWall(dc, t);
            }
        } else if (scene == SC_COMEBACK) {
            comeback(dc, t);
        } else if (scene == SC_SAVED) {
            saved(dc, t);
        } else if (scene == SC_RUN) {
            longRun(dc, t);
        } else if (scene == SC_TROPHY) {
            trophy(dc, t);
        } else if (scene == SC_FINAL) {
            final(dc, t);
        }
    }

    // Falling confetti over the result screen.
    function drawConfetti(dc as Graphics.Dc, now as Number) as Void {
        var k = clamp01((now - confettiAt) / CONFETTI_MS.toFloat());
        var out = seg(k, 0.75, 1.0);
        // 40 pieces per frame: colors faded once, one point array reused (no arrays per piece).
        var cols = _confCols;
        cols[0] = fade(C_US, out);
        cols[1] = fade(C_THEM, out);
        cols[2] = fade(C_GOLD, out);
        cols[3] = fade(C_WHITE, out);
        cols[4] = fade(sportColor(sport), out);
        var pts = _confPts;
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
            // A 14 x 7 piece turned by ang around (x, y), like xform() and SP() of its corners.
            var c = Math.cos(ang);
            var sn = Math.sin(ang);
            var hw = 7 * flip;
            for (var j = 0; j < 4; j++) {
                var px = j == 0 || j == 3 ? -hw : hw;
                var py = j < 2 ? -3.5 : 3.5;
                var p = pts[j] as Array<Numeric>;
                p[0] = toN(x + px * c - py * sn);
                p[1] = toN(y + px * sn + py * c);
                if (gK != 1.0) {
                    p[0] = p[0] * gK;
                    p[1] = p[1] * gK;
                }
            }
            dc.setColor(cols[i % 5], Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(pts);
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
            fCirc(dc, pts[i][0], pts[i][1], r * (0.35 + 0.5 * k));
        }
    }

    hidden function ring(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric, k as Float, color as Number, pen as Number) as Void {
        if (k >= 1.0 || r < 1) {
            return;
        }
        dc.setColor(fade(color, k), Graphics.COLOR_TRANSPARENT);
        pen(dc, pen);
        dCirc(dc, x, y, r);
        pen(dc, 1);
    }

    // Flat ring on the ground (landing spot).
    hidden function groundRing(dc as Graphics.Dc, x as Numeric, y as Numeric, k as Float, size as Number) as Void {
        if (k <= 0.0 || k >= 1.0) {
            return;
        }
        var e = easeOut(k);
        dc.setColor(fade(_col, k), Graphics.COLOR_TRANSPARENT);
        pen(dc, 3);
        dc.drawEllipse(S(x), S(y), S(8 + size * e), S(3 + size * 0.28 * e));
        pen(dc, 1);
    }

    // Lines going out from a center.
    hidden function rays(dc as Graphics.Dc, x as Numeric, y as Numeric, k as Float, n as Number, r0 as Numeric, r1 as Numeric, color as Number) as Void {
        fan(dc, x, y, k, n, r0, r1, color, 0.0, 2.0 * PI_F);
    }

    // Rays between the angles from and from + span.
    hidden function fan(dc as Graphics.Dc, x as Numeric, y as Numeric, k as Float, n as Number, r0 as Numeric, r1 as Numeric, color as Number,
            from as Float, span as Float) as Void {
        var e = easeOut(k);
        dc.setColor(fade(color, k), Graphics.COLOR_TRANSPARENT);
        pen(dc, 3);
        for (var i = 0; i < n; i++) {
            var a = from + span * i / n + rnd(seed, i + 300) * 0.3;
            var inner = r0 + (r1 - r0) * e * 0.55;
            var outer = r0 + (r1 - r0) * e;
            dLine(dc, x + inner * Math.cos(a), y + inner * Math.sin(a), x + outer * Math.cos(a), y + outer * Math.sin(a));
        }
        pen(dc, 1);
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
            fCirc(dc, px, py, size * (1.0 - k * 0.7) + 1);
        }
    }

    // Soft shadow on the ground under a ball that is h px high.
    hidden function shadow(dc as Graphics.Dc, x as Numeric, gy as Number, h as Numeric) as Void {
        var k = clamp01(h / 260.0);
        dc.setColor(mix(0x30343B, C_BG, k * 0.6), Graphics.COLOR_TRANSPARENT);
        fEll(dc, x, gy + 3, 18 - 9 * k, 5 - 2 * k);
    }

    hidden function ground(dc as Graphics.Dc, y as Number, k as Float) as Void {
        dc.setColor(fade(C_CHROME, k), Graphics.COLOR_TRANSPARENT);
        pen(dc, 3);
        dLine(dc, 48, y, 406, y);
        pen(dc, 1);
    }

    // Side view net at x, from top to the ground y.
    hidden function sideNet(dc as Graphics.Dc, x as Number, top as Number, y as Number, k as Float, shake as Numeric) as Void {
        dc.setColor(fade(C_CHROME, k), Graphics.COLOR_TRANSPARENT);
        for (var yy = top + 8; yy < y; yy += 9) {
            dLine(dc, x - 7, yy, x + 7, yy);
        }
        dLine(dc, x - 7, top, x - 7, y);
        dLine(dc, x + 7, top, x + 7, y);
        dc.setColor(fade(C_WHITE, k), Graphics.COLOR_TRANSPARENT);
        fRound(dc, x - 10, top - 3 + shake, 20, 6, 2);
    }

    // Colors of the pieces when the sport's ball bursts.
    hidden function burstColors() as Array<Number> {
        if (sport == SPORT_VOLLEY) {
            return [C_VB_WHITE, C_VB_BLUE, C_VB_YELLOW] as Array<Number>;
        }
        if (sport == SPORT_BADMINTON) {
            return [C_WHITE, C_CORK, C_SOFT] as Array<Number>;
        }
        if (sport == SPORT_TENNIS) {
            return [C_FX_TN_BALL, C_FX_TN_DARK, C_WHITE] as Array<Number>;
        }
        if (sport == SPORT_SQUASH) {
            // A black piece is lost on the black screen: gray edge, yellow dot, white.
            return [C_FX_SQ_RIM, C_FX_SQ_DOT, C_WHITE] as Array<Number>;
        }
        return [C_PADEL_BALL, C_PADEL_HI, C_WHITE] as Array<Number>;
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

    // ---- scene 10: duel, both players on a top-down court ----

    // US plays on the bottom half (the bottom row of the score screen), THEM on the top half.
    hidden function duelPlayerY(p as Number) as Number {
        return p == US ? 314 : 140;
    }

    hidden function duelHitY(p as Number) as Number {
        return p == US ? 300 : 154;
    }

    // Who hits shot i: the winner serves and hits the last shot.
    hidden function duelHitter(i as Number) as Number {
        return i % 2 == 0 ? side : 1 - side;
    }

    hidden function duelXs() as Array<Numeric> {
        var xs = [] as Array<Numeric>;
        for (var i = 0; i < 5; i++) {
            xs.add(150 + 154 * rnd(seed, i + 500));
        }
        return xs;
    }

    // The winning shot goes to the side away from the loser.
    hidden function duelTarget(xs as Array<Numeric>) as Array<Numeric> {
        var tx = xs[3] < SX ? 300 : 154;
        var ty = side == US ? 144 : 310;
        return [tx, ty];
    }

    // Player x at time t: walks to the next own hit, the loser chases the last shot and misses.
    hidden function duelX(p as Number, t as Float, xs as Array<Numeric>, tx as Numeric) as Numeric {
        var own = p == side ? [0, 2, 4] : [1, 3];
        var x = xs[own[0]];
        for (var k = 0; k < own.size() - 1; k++) {
            var a = own[k];
            var b = own[k + 1];
            var m = easeInOut(seg(t, DUEL_T[a] + 0.03, DUEL_T[b] - 0.03));
            if (m > 0.0) {
                x = xs[a] + (xs[b] - xs[a]) * m;
            }
        }
        if (p == side) {
            x = x + (SX - x) * 0.5 * easeInOut(seg(t, 0.74, 0.96));
        } else {
            x = x + (tx - x) * 0.55 * easeOut(seg(t, 0.72, 0.88));
        }
        return x;
    }

    // [x, y, height 0..1] of the ball at time t.
    hidden function duelBall(t as Float, xs as Array<Numeric>, tgt as Array<Numeric>) as Array<Numeric> {
        if (t < DUEL_T[0]) {
            var u0 = t / DUEL_T[0];
            return [xs[0], duelHitY(side), 0.6 * Math.sin(PI_F * u0)];
        }
        for (var i = 0; i < 4; i++) {
            if (t < DUEL_T[i + 1]) {
                var u = (t - DUEL_T[i]) / (DUEL_T[i + 1] - DUEL_T[i]);
                var y0 = duelHitY(duelHitter(i));
                var y1 = duelHitY(duelHitter(i + 1));
                return [xs[i] + (xs[i + 1] - xs[i]) * u, y0 + (y1 - y0) * u, Math.sin(PI_F * u)];
            }
        }
        if (t < DUEL_LAND) {
            var u4 = (t - DUEL_T[4]) / (DUEL_LAND - DUEL_T[4]);
            var y4 = duelHitY(side);
            return [xs[4] + (tgt[0] - xs[4]) * u4, y4 + (tgt[1] - y4) * u4, 0.7 * Math.sin(PI_F * u4)];
        }
        // After the bounce the ball runs on, past the loser.
        var u5 = seg(t, DUEL_LAND, 0.97);
        var ex = tgt[0] + (tgt[0] - xs[4]) * 0.3;
        var ey = side == US ? 82 : 372;
        return [tgt[0] + (ex - tgt[0]) * u5, tgt[1] + (ey - tgt[1]) * u5, 0.45 * Math.sin(PI_F * u5)];
    }

    // A player seen from above: shadow, body in the side color, racket toward the net.
    hidden function duelPlayer(dc as Graphics.Dc, p as Number, x as Numeric, swing as Float, g as Float) as Void {
        var y = duelPlayerY(p);
        var col = p == US ? C_US : C_THEM;
        dc.setColor(fade(C_LINE, g), Graphics.COLOR_TRANSPARENT);
        fEll(dc, x, y + 15, 15, 5);
        if (sport != SPORT_VOLLEY) {
            // The racket turns around the player on a hit.
            var base = p == US ? -0.9 : 0.9;
            var phi = base - (p == US ? -1.0 : 1.0) * swing * 1.3;
            var hx = x + 24 * Math.cos(phi);
            var hy = y + 24 * Math.sin(phi);
            // Faded by the tint, so it stays one cached white picture (no new picture per fade step).
            drawRacketFaded(dc, sport, hx, hy, 0.5, (phi + PI_F / 2).toFloat(), C_WHITE, g);
        }
        dc.setColor(fade(col, g), Graphics.COLOR_TRANSPARENT);
        fCirc(dc, x, y, 13);
        dc.setColor(fade(C_WHITE, g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        dCirc(dc, x, y, 13);
        pen(dc, 1);
    }

    // Swing of player p at time t: a short bump around each of its hits.
    hidden function duelSwing(p as Number, t as Float) as Float {
        var best = 0.0;
        for (var i = 0; i < 5; i++) {
            if (duelHitter(i) == p) {
                var k = seg(t, DUEL_T[i] - 0.05, DUEL_T[i] + 0.06);
                if (k > 0.0 && k < 1.0) {
                    var v = Math.sin(PI_F * k).toFloat();
                    if (v > best) {
                        best = v;
                    }
                }
            }
        }
        return best;
    }

    hidden function duel(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.9);
        // g: 1 = hidden, 0 = full color. The court fades in, then out at the end.
        var g = 1.0 - easeOut(seg(t, 0.0, 0.1));
        if (o > g) {
            g = o;
        }
        var xs = duelXs();
        var tgt = duelTarget(xs);
        var glow = easeOut(seg(t, DUEL_LAND, DUEL_LAND + 0.08));

        // Two halves in the side colors; the winner's half lights up after the last shot.
        var x0 = 122;
        var y0 = 110;
        var w = 210;
        var h = 236;
        var half = h / 2;
        var usK = 0.86 - (side == US ? 0.22 * glow : 0.0);
        var themK = 0.86 - (side == THEM ? 0.22 * glow : 0.0);
        dc.setColor(fade(mix(C_THEM, C_BG, themK), g), Graphics.COLOR_TRANSPARENT);
        fRect(dc, x0, y0, w, half);
        dc.setColor(fade(mix(C_US, C_BG, usK), g), Graphics.COLOR_TRANSPARENT);
        fRect(dc, x0, y0 + half, w, half);

        // Lines: outside, service lines, center line, net.
        dc.setColor(fade(C_SOFT, g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        dRect(dc, x0, y0, w, h);
        dLine(dc, x0, y0 + 56, x0 + w, y0 + 56);
        dLine(dc, x0, y0 + h - 56, x0 + w, y0 + h - 56);
        dLine(dc, SX, y0 + 56, SX, y0 + h - 56);
        if (sport == SPORT_SQUASH) {
            // No net in squash: a thin red line between the halves.
            dc.setColor(fade(C_FX_SQ_LINE, g), Graphics.COLOR_TRANSPARENT);
            dLine(dc, x0, SY, x0 + w, SY);
        } else {
            dc.setColor(fade(C_WHITE, g), Graphics.COLOR_TRANSPARENT);
            pen(dc, 4);
            dLine(dc, x0 - 12, SY, x0 + w + 12, SY);
        }
        pen(dc, 1);

        // Side names left of each half (the title and the score are drawn above and below the scene).
        var labels = [str(Rez.Strings.Us), str(Rez.Strings.Them)];
        for (var p = 0; p < 2; p++) {
            var lc = p == US ? C_US : C_THEM;
            var lit = p == side ? glow : 0.0;
            dc.setColor(fade(mix(lc, C_WHITE, lit * 0.5), g), Graphics.COLOR_TRANSPARENT);
            dText(dc, x0 - 10, p == US ? SY + 50 : SY - 50, lit > 0.5 ? Graphics.FONT_TINY : Graphics.FONT_XTINY, labels[p], Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Players.
        for (var p = 0; p < 2; p++) {
            duelPlayer(dc, p, duelX(p, t, xs, tgt[0]), duelSwing(p, t), g);
        }

        // Soft flash at each hit.
        for (var i = 0; i < 5; i++) {
            var hk = seg(t, DUEL_T[i], DUEL_T[i] + 0.1);
            if (hk > 0.0 && hk < 1.0) {
                ring(dc, xs[i], duelHitY(duelHitter(i)), 8 + 20 * easeOut(hk), hk, C_WHITE, 2);
            }
        }

        // Ball with a short trail and a shadow.
        if (t < 0.97) {
            var hist = [] as Array<Array<Numeric>>;
            for (var k = 4; k >= 1; k--) {
                var tk = t - k * 0.012;
                if (tk > DUEL_T[0]) {
                    var q = duelBall(tk, xs, tgt);
                    hist.add([q[0], q[1]]);
                }
            }
            if (t > DUEL_T[4]) {
                trail(dc, hist, 8);
            }
            var b = duelBall(t, xs, tgt);
            var bh = b[2] as Numeric;
            dc.setColor(fade(C_LINE, g), Graphics.COLOR_TRANSPARENT);
            fCirc(dc, b[0], b[1] + 8 * bh, 6);
            ball(dc, b[0], b[1], 8 + 5 * bh, t * 16.0, 0.0);
        }

        // The point lands in the loser's half.
        var land = seg(t, DUEL_LAND, 1.0);
        if (land > 0.0) {
            ring(dc, tgt[0], tgt[1], 10 + 46 * easeOut(land), land, _col, 4);
            rays(dc, tgt[0], tgt[1], land, 8, 14, 52, _col);
        }
    }

    // ---- scene 11: slow motion hit ----

    // Racket sports (padel, tennis, squash, badminton): the ball comes in from the right onto an upright racket,
    // time slows to a crawl, then the ball shoots away. Volleyball: the ball hits the sand.
    hidden function slowmo(dc as Graphics.Dc, t as Float) as Void {
        var hitT = 0.16;
        var slowEnd = 0.78;
        var volley = sport == SPORT_VOLLEY;
        var ix = volley ? SX : 214;
        var iy = volley ? 300 : 222;
        var sx = volley ? SX + 40 : 470;
        var sy = volley ? -30 : 196;
        var o = outro(t, 0.9);
        var sk = seg(t, hitT, slowEnd);
        var after = seg(t, slowEnd, 0.96);

        // Slow motion frame: two thin bars and the speed label.
        var bars = seg(t, hitT - 0.04, hitT + 0.04);
        var barsOut = seg(t, slowEnd - 0.02, slowEnd + 0.06);
        var bk = 1.0 - bars + barsOut;
        if (bk < 1.0) {
            dc.setColor(fade(C_CHROME, bk), Graphics.COLOR_TRANSPARENT);
            pen(dc, 2);
            dLine(dc, 80, 104, 374, 104);
            dLine(dc, 80, 352, 374, 352);
            pen(dc, 1);
            dc.setColor(fade(C_SOFT, bk), Graphics.COLOR_TRANSPARENT);
            dText(dc, 372, 128, Graphics.FONT_XTINY, "x0.25", Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        if (volley) {
            ground(dc, 330, o);
            // Sand grains rise slowly, then fall.
            var p = sk * 0.4 + after * 0.6;
            for (var i = 0; i < 26; i++) {
                if (p <= 0.0) {
                    break;
                }
                var a = -PI_F / 2 + (rnd(seed, i) - 0.5) * 2.4;
                var sp = 60 + 90 * rnd(seed, i + 40);
                var gx = ix + Math.cos(a) * sp * easeOut(p);
                var gy = 328 + Math.sin(a) * sp * easeOut(p) * 0.9 + 160 * p * p;
                if (gy < 334) {
                    dc.setColor(fade(0xD9B26F, o > p * p ? o : p * p), Graphics.COLOR_TRANSPARENT);
                    fCirc(dc, gx, gy, 2 + 3 * rnd(seed, i + 80));
                }
            }
        } else {
            // Racket: upright, it gives a little on the hit and shakes in slow motion.
            var give = Math.sin(PI_F * sk) * 10 * (1.0 - sk);
            var wob = Math.sin(sk * 18.0) * 0.06 * (1.0 - sk);
            drawRacketFaded(dc, sport, ix - 26 - give, iy + 6, 1.7, wob.toFloat(), C_WHITE, o);
            // String waves go out from the hit point.
            for (var w = 0; w < 3; w++) {
                var wk = seg(sk, w * 0.18, 0.5 + w * 0.18);
                if (wk > 0.0 && wk < 1.0) {
                    dc.setColor(fade(C_STRING, 0.3 + 0.7 * wk), Graphics.COLOR_TRANSPARENT);
                    dc.drawEllipse(S(ix - 26 - toN(give)), S(iy + 6), S(8 + 30 * easeOut(wk)), S(12 + 44 * easeOut(wk)));
                }
            }
        }

        // Before the hit: fast, with speed lines.
        if (t < hitT) {
            var k = easeIn(t / hitT);
            var bx = sx + (ix - sx) * k;
            var by = sy + (iy - sy) * k;
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            for (var i = 0; i < 4; i++) {
                var off = (i - 1.5) * 9;
                var len = 50 + 30 * rnd(seed, i + 90);
                if (volley) {
                    dLine(dc, bx + off, by - 24, bx + off, by - 24 - len);
                } else {
                    dLine(dc, bx + 24, by + off, bx + 24 + len, by + off);
                }
            }
            ball(dc, bx, by, 18 + 4 * k, t * 10.0, volley ? PI_F / 2 : PI_F);
            return;
        }

        // Flash at the hit.
        var fl = seg(t, hitT, hitT + 0.05);
        if (fl < 1.0) {
            dc.setColor(fade(C_WHITE, fl), Graphics.COLOR_TRANSPARENT);
            fCirc(dc, ix, iy, 26 + 20 * fl);
        }

        if (t < slowEnd) {
            var sq = Math.sin(PI_F * clamp01(sk * 1.6)) * 0.4;
            if (sport == SPORT_PADEL || sport == SPORT_TENNIS) {
                // Ball flat on the strings, fuzz floats off.
                var tn = sport == SPORT_TENNIS;
                dc.setColor(tn ? C_FX_TN_BALL : C_PADEL_BALL, Graphics.COLOR_TRANSPARENT);
                fEll(dc, ix, iy, 21 * (1.0 - sq), 21 * (1.0 + sq * 0.6));
                dc.setColor(tn ? C_WHITE : C_PADEL_HI, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(S(ix + 4), S(iy), S(14 * (1.0 - sq)), Graphics.ARC_COUNTER_CLOCKWISE, 300, 60);
            } else if (sport == SPORT_SQUASH) {
                // The small black ball goes flat: gray edge and the yellow dot.
                var rw = toN(16 * (1.0 - sq));
                var rh = toN(16 * (1.0 + sq * 0.6));
                dc.setColor(C_FX_SQ_BALL, Graphics.COLOR_TRANSPARENT);
                fEll(dc, ix, iy, rw, rh);
                dc.setColor(C_FX_SQ_RIM, Graphics.COLOR_TRANSPARENT);
                dc.drawEllipse(S(ix), S(iy), S(rw), S(rh));
                dc.setColor(C_FX_SQ_DOT, Graphics.COLOR_TRANSPARENT);
                fCirc(dc, ix + 4, iy - 5, 3);
            } else if (sport == SPORT_BADMINTON) {
                // The shuttle presses in, the skirt opens.
                drawShuttle(dc, ix + toN(18 * (1.0 - sq)), iy, (1.5 + sq).toFloat(), PI_F);
            } else {
                // The ball digs into the sand a little.
                ball(dc, ix, iy + 8 * sq, 22, 1.0 + sk * 0.6, 0.0);
            }
        } else {
            // Time runs again: the ball shoots away with a trail.
            var e = easeIn(after);
            var ex = volley ? SX - 160 : 470;
            var ey = volley ? 20 : 70;
            var hist = [] as Array<Array<Numeric>>;
            for (var g = 5; g >= 1; g--) {
                var eg = easeIn(clamp01(after - g * 0.05));
                hist.add([ix + (ex - ix) * eg, iy + (ey - iy) * eg]);
            }
            trail(dc, hist, 10);
            if (after < 1.0) {
                ball(dc, ix + (ex - ix) * e, iy + (ey - iy) * e, 20 - 6 * e, t * 14.0, dir(ix, iy, ex, ey));
            }
            ring(dc, ix, iy, 20 + 90 * easeOut(after), after, _col, 4);
            rays(dc, ix, iy, after, 10, 20, 90, _col);
        }

        // Badminton: feathers break off and float in slow motion. Padel and tennis: fuzz.
        // Squash: small yellow sparks (the ball has no felt).
        var fp = sk * 0.35 + after * 0.65;
        if (sport == SPORT_BADMINTON && fp > 0.0) {
            for (var i = 0; i < 9; i++) {
                var a = -PI_F * 0.45 + (rnd(seed, i + 600) - 0.3) * 2.2;
                var sp = 70 + 90 * rnd(seed, i + 620);
                var px = ix + 30 + Math.cos(a) * sp * easeOut(fp) + Math.sin(fp * 6.0 + i) * 16 * fp;
                var py = iy + Math.sin(a) * sp * easeOut(fp) + 120 * fp * fp;
                var ang = a + Math.sin(fp * 8.0 + i * 1.7) * 1.1 + fp * 2.0;
                var fk = seg(t, 0.84, 1.0);
                drawFeather(dc, px, py, 1.35, ang.toFloat(), fade(C_WHITE, fk));
            }
        } else if (sport != SPORT_VOLLEY && fp > 0.0) {
            var fc = sport == SPORT_TENNIS ? C_FX_TN_BALL : (sport == SPORT_SQUASH ? C_FX_SQ_DOT : C_PADEL_HI);
            for (var i = 0; i < 16; i++) {
                var a = (rnd(seed, i + 640) - 0.5) * 2.6;
                var sp = 30 + 60 * rnd(seed, i + 660);
                var px = ix + 12 + Math.cos(a) * sp * easeOut(fp);
                var py = iy + Math.sin(a) * sp * easeOut(fp) + 30 * fp * fp;
                dc.setColor(fade(fc, 0.2 + 0.8 * fp), Graphics.COLOR_TRANSPARENT);
                fCirc(dc, px, py, 2);
            }
        }
    }

    // ---- scene 12: arena, the court in perspective ----

    // Screen point of a court spot: u -1..1 across, d 0 (near baseline) .. 1 (far baseline), z height.
    // Returns [x, y, scale].
    hidden function arenaP(u as Numeric, d as Numeric, z as Numeric) as Array<Numeric> {
        // Camera high behind the near baseline: the far baseline is 0.625 as big.
        var sc = 1.0 / (1.0 + 0.6 * d);
        return [SX + u * 170 * sc, 425 - 720 * (1.0 - sc) - z * 120 * sc, sc];
    }

    hidden function arenaLine(dc as Graphics.Dc, u0 as Numeric, d0 as Numeric, u1 as Numeric, d1 as Numeric) as Void {
        var a = arenaP(u0, d0, 0);
        var b = arenaP(u1, d1, 0);
        dLine(dc, a[0], a[1], b[0], b[1]);
    }

    // [u, d, z] of the ball at time t.
    hidden function arenaBall(t as Float) as Array<Numeric> {
        var hitT = 0.28;
        var landT = 0.5;
        if (t < hitT) {
            var k = t / hitT;
            return [0.38, 0.02, 0.9 + 0.5 * Math.sin(PI_F * k)];
        }
        if (sport == SPORT_SQUASH) {
            return arenaSquashBall(t, hitT, landT);
        }
        if (t < landT) {
            var k = (t - hitT) / (landT - hitT);
            // Padel and tennis: an arc over the low net. Badminton and volleyball: straight down.
            var arc = sport == SPORT_PADEL || sport == SPORT_TENNIS;
            var z = arc ? (1.0 - k) * 0.9 + 0.55 * Math.sin(PI_F * k) : (1.0 - k) * 0.9;
            return [0.38 - 0.83 * k, 0.02 + 0.8 * k, z];
        }
        if (sport == SPORT_PADEL) {
            // Up into the back glass, then down again.
            if (t < 0.62) {
                var k = (t - landT) / 0.12;
                return [-0.45 - 0.15 * k, 0.82 + 0.18 * k, 0.6 * k + 0.25 * Math.sin(PI_F * k)];
            }
            var k = seg(t, 0.62, 0.82);
            return [-0.6 - 0.15 * k, 1.0 - 0.18 * k, 0.6 * (1.0 - k) + 0.3 * Math.sin(PI_F * k)];
        }
        if (sport == SPORT_BADMINTON) {
            // The shuttle stays where it fell.
            return [-0.45, 0.82, 0.0];
        }
        // Volleyball and tennis: the ball bounces on, out of the court.
        var k = seg(t, landT, 0.8);
        return [-0.45 - 0.2 * k, 0.82 + 0.25 * k, 0.5 * Math.sin(PI_F * k)];
    }

    // Squash: the far end is the front wall. The ball hits the wall, drops onto the floor
    // at the landing spot, then runs back low toward the camera.
    hidden function arenaSquashBall(t as Float, hitT as Float, landT as Float) as Array<Numeric> {
        var wallT = hitT + (landT - hitT) * 0.6;
        if (t < wallT) {
            var k = (t - hitT) / (wallT - hitT);
            return [0.38 - 0.68 * k, 0.02 + 0.98 * k, 0.9 - 0.4 * k + 0.2 * Math.sin(PI_F * k)];
        }
        if (t < landT) {
            var k = (t - wallT) / (landT - wallT);
            return [-0.3 - 0.15 * k, 1.0 - 0.18 * k, 0.5 * (1.0 - k * k)];
        }
        var k = seg(t, landT, 0.8);
        return [-0.45 - 0.2 * k, 0.82 - 0.3 * k, 0.35 * Math.sin(PI_F * k)];
    }

    hidden function arena(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.9);
        var g = 1.0 - easeOut(seg(t, 0.0, 0.12));
        if (o > g) {
            g = o;
        }
        // Floor in the color of the sport's court.
        var floor = 0x6E5630;    // volleyball: sand
        if (sport == SPORT_PADEL) {
            floor = 0x1D3E78;
        } else if (sport == SPORT_BADMINTON) {
            floor = 0x1D5A3E;
        } else if (sport == SPORT_TENNIS) {
            floor = C_FX_CLAY;
        } else if (sport == SPORT_SQUASH) {
            floor = C_FX_SQ_FLOOR;
        }
        var c0 = arenaP(-1, 0, 0);
        var c1 = arenaP(1, 0, 0);
        var c2 = arenaP(1, 1, 0);
        var c3 = arenaP(-1, 1, 0);
        dc.setColor(fade(floor, 0.25 + 0.75 * g), Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(SP([[c0[0], c0[1]], [c1[0], c1[1]], [c2[0], c2[1]], [c3[0], c3[1]]] as Array<[Numeric, Numeric]>));

        // Padel: back glass and the side glass near it.
        if (sport == SPORT_PADEL) {
            var b0 = arenaP(-1, 1, 0.9);
            dc.setColor(fade(0x0E2033, g), Graphics.COLOR_TRANSPARENT);
            fRect(dc, c3[0], b0[1], c2[0] - c3[0], c3[1] - b0[1]);
            dc.setColor(fade(0x8FB8D8, 0.35 + 0.65 * g), Graphics.COLOR_TRANSPARENT);
            pen(dc, 2);
            dRect(dc, c3[0], b0[1], c2[0] - c3[0], c3[1] - b0[1]);
            for (var sd = -1; sd <= 1; sd += 2) {
                var s0 = arenaP(sd, 0.7, 0);
                var s1 = arenaP(sd, 0.7, 0.9);
                var s2 = arenaP(sd, 1, 0.9);
                dLine(dc, s0[0], s0[1], s1[0], s1[1]);
                dLine(dc, s1[0], s1[1], s2[0], s2[1]);
            }
            // Glass flash where the ball hits it.
            var gk = seg(t, 0.62, 0.8);
            if (gk > 0.0 && gk < 1.0) {
                var hp = arenaP(-0.6, 1.0, 0.6);
                dc.setColor(fade(0xCFE6FF, gk), Graphics.COLOR_TRANSPARENT);
                dc.drawEllipse(S(hp[0]), S(hp[1]), S(10 + 40 * easeOut(gk)), S(8 + 26 * easeOut(gk)));
                dc.drawEllipse(S(hp[0]), S(hp[1]), S(4 + 22 * easeOut(gk)), S(3 + 14 * easeOut(gk)));
            }
            pen(dc, 1);
        } else if (sport == SPORT_SQUASH) {
            // Squash: the white front wall with its red lines (out line, service line, tin).
            var w0 = arenaP(-1, 1, 0.9);
            var wx = toN(c3[0]);
            var ww = toN(c2[0] - c3[0]);
            dc.setColor(fade(C_FX_SQ_WALL, 0.2 + 0.8 * g), Graphics.COLOR_TRANSPARENT);
            fRect(dc, wx, w0[1], ww, c3[1] - w0[1]);
            dc.setColor(fade(C_FX_SQ_LINE, g), Graphics.COLOR_TRANSPARENT);
            pen(dc, 2);
            var zs = [0.85, 0.45, 0.1];
            for (var i = 0; i < 3; i++) {
                var lp = arenaP(-1, 1, zs[i]);
                dLine(dc, wx, lp[1], wx + ww, lp[1]);
            }
            pen(dc, 1);
            // Mark where the ball hits the wall.
            var wk = seg(t, 0.41, 0.6);
            if (wk > 0.0 && wk < 1.0) {
                var hp = arenaP(-0.3, 1.0, 0.5);
                dc.setColor(fade(_col, wk), Graphics.COLOR_TRANSPARENT);
                pen(dc, 2);
                dc.drawEllipse(S(hp[0]), S(hp[1]), S(6 + 30 * easeOut(wk)), S(5 + 18 * easeOut(wk)));
                pen(dc, 1);
            }
        }

        // Court lines: white, red in squash.
        dc.setColor(fade(sport == SPORT_SQUASH ? C_FX_SQ_LINE : C_WHITE, g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        arenaLine(dc, -1, 0, 1, 0);
        arenaLine(dc, 1, 0, 1, 1);
        arenaLine(dc, 1, 1, -1, 1);
        arenaLine(dc, -1, 1, -1, 0);
        if (sport == SPORT_BADMINTON) {
            arenaLine(dc, -1, 0.38, 1, 0.38);
            arenaLine(dc, -1, 0.62, 1, 0.62);
            arenaLine(dc, 0, 0, 0, 0.38);
            arenaLine(dc, 0, 0.62, 0, 1);
            arenaLine(dc, -0.86, 0, -0.86, 1);
            arenaLine(dc, 0.86, 0, 0.86, 1);
        } else if (sport == SPORT_PADEL) {
            arenaLine(dc, -1, 0.2, 1, 0.2);
            arenaLine(dc, -1, 0.8, 1, 0.8);
            arenaLine(dc, 0, 0.2, 0, 0.8);
        } else if (sport == SPORT_TENNIS) {
            // Singles side lines, service lines and the center service line.
            arenaLine(dc, -0.78, 0, -0.78, 1);
            arenaLine(dc, 0.78, 0, 0.78, 1);
            arenaLine(dc, -0.78, 0.23, 0.78, 0.23);
            arenaLine(dc, -0.78, 0.77, 0.78, 0.77);
            arenaLine(dc, 0, 0.23, 0, 0.77);
        } else if (sport == SPORT_SQUASH) {
            // Short line, half court line and the two service boxes.
            arenaLine(dc, -1, 0.44, 1, 0.44);
            arenaLine(dc, 0, 0, 0, 0.44);
            arenaLine(dc, -1, 0.28, -0.5, 0.28);
            arenaLine(dc, -0.5, 0.28, -0.5, 0.44);
            arenaLine(dc, 1, 0.28, 0.5, 0.28);
            arenaLine(dc, 0.5, 0.28, 0.5, 0.44);
        } else {
            arenaLine(dc, -1, 0.33, 1, 0.33);
            arenaLine(dc, -1, 0.67, 1, 0.67);
        }
        pen(dc, 1);

        // The ball's shadow, then the ball if it is behind the net.
        var b = arenaBall(t);
        var bp = arenaP(b[0], b[1], b[2]);
        var sh = arenaP(b[0], b[1], 0);
        // Big balls: volleyball and shuttle. Small: padel and tennis. Smallest: squash.
        var r0 = 15;
        if (sport == SPORT_VOLLEY || sport == SPORT_BADMINTON) {
            r0 = 22;
        } else if (sport == SPORT_SQUASH) {
            r0 = 12;
        }
        var r = r0 * (bp[2] as Numeric);
        dc.setColor(fade(0x000000, 0.4 + 0.6 * g), Graphics.COLOR_TRANSPARENT);
        fEll(dc, sh[0], sh[1], r * 0.9, r * 0.3);

        // Landing in the far half: ring on the floor.
        var land = seg(t, 0.5, 1.0);
        if (land > 0.0) {
            var lp = arenaP(-0.45, 0.82, 0);
            var e = easeOut(land);
            dc.setColor(fade(_col, land), Graphics.COLOR_TRANSPARENT);
            pen(dc, 3);
            dc.drawEllipse(S(lp[0]), S(lp[1]), S((10 + 70 * e) * (lp[2] as Numeric)), S((4 + 22 * e) * (lp[2] as Numeric)));
            pen(dc, 1);
            if (sport == SPORT_BADMINTON) {
                featherBurst(dc, lp[0], lp[1] - 8, seg(t, 0.5, 0.95), 8);
            } else if (sport == SPORT_VOLLEY) {
                pieces(dc, lp[0], lp[1], seg(t, 0.5, 0.85), 18, 60, 50, [0xD9B26F, 0xB89355] as Array<Number>, 3);
            } else if (sport == SPORT_TENNIS) {
                // Clay dust puffs up.
                pieces(dc, lp[0], lp[1], seg(t, 0.5, 0.85), 14, 50, 40, [C_FX_CLAY_DUST, C_FX_CLAY] as Array<Number>, 3);
            }
            // Padel and squash: only the ring (hard floor, no dust).
        }
        var behind = b[1] > 0.5;
        if (behind) {
            arenaBallDraw(dc, t, bp, r);
        }
        if (sport != SPORT_SQUASH) {
            arenaNet(dc, g);
        }

        // The ball in front of the net.
        if (!behind) {
            arenaBallDraw(dc, t, bp, r);
        }

        // The winner's racket in front: swings through the ball at t = 0.28.
        if (sport != SPORT_VOLLEY) {
            var sw = easeInOut(seg(t, 0.16, 0.36));
            var away = seg(t, 0.4, 0.6);
            if (away < 1.0) {
                var hp = arenaP(0.38, 0.02, 0.9);
                var ang = -1.3 + 2.0 * sw;
                var rx = hp[0] + 40 + 30 * Math.cos(ang - PI_F / 2) + 140 * easeIn(away);
                var ry = hp[1] + 30 + 30 * Math.sin(ang - PI_F / 2) + 60 * easeIn(away);
                drawRacketFaded(dc, sport, rx, ry, 1.4, ang.toFloat(), _col, (g > away ? g : away).toFloat());
            }
        }
        // Hit flash.
        var hk = seg(t, 0.28, 0.4);
        if (hk > 0.0 && hk < 1.0) {
            var hp2 = arenaP(0.38, 0.02, 0.9);
            ring(dc, hp2[0], hp2[1], 14 + 34 * easeOut(hk), hk, C_WHITE, 3);
            rays(dc, hp2[0], hp2[1], hk, 8, 16, 46, C_SOFT);
        }
    }

    // Net in the middle of the arena court: posts, mesh and the white tape. Squash has none.
    hidden function arenaNet(dc as Graphics.Dc, g as Float) as Void {
        // Padel and tennis: low net from the floor up. Badminton and volleyball: high net, open below.
        var floorNet = sport == SPORT_PADEL || sport == SPORT_TENNIS;
        var nz = floorNet ? 0.45 : (sport == SPORT_BADMINTON ? 0.7 : 1.0);
        var bot = floorNet ? 0.0 : nz * 0.45;
        var nl = arenaP(-1.08, 0.5, nz);
        var nr = arenaP(1.08, 0.5, nz);
        var nlb = arenaP(-1.08, 0.5, bot);
        dc.setColor(fade(C_GRAY, g), Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i <= 18; i++) {
            var u = -1.08 + 2.16 * i / 18;
            var top = arenaP(u, 0.5, nz);
            var low = arenaP(u, 0.5, bot);
            dLine(dc, top[0], top[1], low[0], low[1]);
        }
        for (var j = 1; j < 4; j++) {
            var yy = toN(nl[1] + (nlb[1] - nl[1]) * j / 4);
            dLine(dc, nl[0], yy, nr[0], yy);
        }
        dc.setColor(fade(C_WHITE, g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 4);
        dLine(dc, nl[0], nl[1], nr[0], nr[1]);
        pen(dc, 3);
        var pl = arenaP(-1.08, 0.5, 0);
        var pr = arenaP(1.08, 0.5, 0);
        dc.setColor(fade(C_SOFT, g), Graphics.COLOR_TRANSPARENT);
        dLine(dc, nl[0], nl[1], pl[0], pl[1]);
        dLine(dc, nr[0], nr[1], pr[0], pr[1]);
        pen(dc, 1);
    }

    hidden function arenaBallDraw(dc as Graphics.Dc, t as Float, bp as Array<Numeric>, r as Numeric) as Void {
        if (t > 0.93) {
            return;
        }
        var ang = 0.0;
        if (sport == SPORT_BADMINTON) {
            // Cork first in flight; lying flat after the landing.
            ang = t < 0.5 ? dir(0, 0, -0.83, -0.6) : PI_F * 0.15;
        }
        ball(dc, bp[0], bp[1], r, t * 14.0, ang.toFloat());
    }

    // ---- scene 0: smash, the ball hits the screen ----

    hidden function smash(dc as Graphics.Dc, t as Float) as Void {
        var k1 = easeIn(seg(t, 0.0, 0.3));
        var gone = seg(t, 0.3, 0.45);
        if (t < 0.45) {
            if (sport == SPORT_VOLLEY) {
                // Arm swing: three white arcs.
                dc.setColor(fade(C_WHITE, gone), Graphics.COLOR_TRANSPARENT);
                pen(dc, 4);
                for (var i = 0; i < 3; i++) {
                    var a1 = toN(120 + 60 * k1 - i * 14);
                    dc.drawArc(S(160), S(200), S(60 + i * 16), Graphics.ARC_CLOCKWISE, a1 + 40, a1);
                }
                pen(dc, 1);
            } else {
                drawRacketFaded(dc, sport, 118 + 70 * k1, 150 + 34 * k1, 1.6, -1.3 + 2.0 * k1, C_WHITE, gone);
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
                fCirc(dc, SX, SY, 70 + 40 * k);
            }
            // Cracks in the glass.
            var grow = easeOut(seg(k, 0.0, 0.35));
            dc.setColor(fade(C_SOFT, k * k), Graphics.COLOR_TRANSPARENT);
            pen(dc, 2);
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
                    dLine(dc, px, py, nx, ny);
                    px = nx;
                    py = ny;
                }
            }
            pen(dc, 1);
            rays(dc, SX, SY, k, 14, 50, 210, C_WHITE);
            ring(dc, SX, SY, 60 + 150 * easeOut(k), k, _col, 6);
            if (sport == SPORT_BADMINTON) {
                featherBurst(dc, SX, SY, k, 10);
            } else {
                pieces(dc, SX, SY, k, 14, 190, 120, burstColors(), 7);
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
    // Squash: the same shot on the white front wall, no net.

    hidden function glass(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.85);
        ground(dc, 330, o);
        // Squash: the ball must hit the front wall first, then the floor.
        var sq = sport == SPORT_SQUASH;
        var wallAt = sq ? 0.32 : 0.5;
        var floorAt = sq ? 0.5 : 0.32;
        var hit = seg(t, wallAt, wallAt + 0.25);
        if (sq) {
            frontWall(dc, o);
        } else {
            sideNet(dc, 200, 296, 330, o, 0);
            // Back glass with shine.
            var gColor = hit > 0.0 && hit < 1.0 ? mix(C_WHITE, C_CHROME, hit) : C_CHROME;
            dc.setColor(fade(0x0E1A22, o), Graphics.COLOR_TRANSPARENT);
            fRect(dc, 372, 130, 30, 200);
            dc.setColor(fade(gColor, o), Graphics.COLOR_TRANSPARENT);
            pen(dc, 4);
            dLine(dc, 372, 130, 372, 330);
            pen(dc, 2);
            dc.setColor(fade(C_LINE, o), Graphics.COLOR_TRANSPARENT);
            dLine(dc, 354, 170, 366, 150);
            dLine(dc, 350, 200, 366, 174);
            pen(dc, 1);
        }
        if (hit > 0.0 && hit < 1.0) {
            dc.setColor(fade(_col, hit), Graphics.COLOR_TRANSPARENT);
            pen(dc, 3);
            for (var i = 0; i < 3; i++) {
                var r = toN(12 + 50 * easeOut(hit) - i * 12);
                if (r > 2) {
                    dc.drawArc(S(372), S(236), S(r), Graphics.ARC_COUNTER_CLOCKWISE, 100, 260);
                }
            }
            pen(dc, 1);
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
        groundRing(dc, 300, 330, seg(t, floorAt, floorAt + 0.33), 40);
    }

    hidden function glassPos(t as Float) as Array<Numeric> {
        if (sport == SPORT_SQUASH) {
            return squashWallPos(t);
        }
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

    // Squash drive: into the front wall, down to the floor, then back high.
    hidden function squashWallPos(t as Float) as Array<Numeric> {
        if (t < 0.32) {
            var k = t / 0.32;
            return [90 + 270 * k, 170 + 66 * k * k];
        }
        if (t < 0.5) {
            var k = (t - 0.32) / 0.18;
            return [360 - 60 * k, 236 + 94 * k * k];
        }
        var k = easeOut((t - 0.5) / 0.5);
        return [300 - 190 * k, 330 - 170 * k + 60 * k * k];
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
            fCirc(dc, 230, 240, 46);
        }
        ring(dc, 230, 240, 30 + 140 * easeOut(k), k, _col, 5);
        // Cork drops down.
        dc.setColor(fade(C_CORK, seg(k, 0.6, 1.0)), Graphics.COLOR_TRANSPARENT);
        fCirc(dc, 230, 240 + 140 * k * k, 9);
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
                pen(dc, 2);
                for (var i = -1; i <= 1; i++) {
                    dLine(dc, p[0] - 50 + i * 8, p[1] - 80 - i * 6, p[0] - 14 + i * 8, p[1] - 22 - i * 6);
                }
                pen(dc, 1);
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
                    fCirc(dc, px, py, 4 - 2 * k);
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

    // Squash front wall seen from the side, on the right: out line on top, service line, tin.
    hidden function frontWall(dc as Graphics.Dc, o as Float) as Void {
        dc.setColor(fade(C_FX_SQ_WALL, o), Graphics.COLOR_TRANSPARENT);
        fRect(dc, 372, 130, 30, 200);
        dc.setColor(fade(C_FX_SQ_LINE, o), Graphics.COLOR_TRANSPARENT);
        fRect(dc, 372, 140, 30, 4);
        fRect(dc, 372, 262, 30, 3);
        fRect(dc, 372, 306, 30, 24);
    }

    // ---- scene 1 (tennis): serve ace, the ball lands in the clay and flies past ----

    hidden function ace(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.85);
        ground(dc, 330, o);
        sideNet(dc, SX, 290, 330, o, 0);
        // The racket swings up through the ball at the top of the toss.
        var gone = seg(t, 0.3, 0.45);
        if (gone < 1.0) {
            var sw = easeInOut(seg(t, 0.1, 0.24));
            drawRacketFaded(dc, sport, 96, 136, 1.3, (-1.8 + 2.4 * sw).toFloat(), C_WHITE, gone);
        }
        var hk = seg(t, 0.22, 0.34);
        if (hk > 0.0 && hk < 1.0) {
            ring(dc, 84, 120, 10 + 26 * easeOut(hk), hk, C_WHITE, 3);
        }
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 4; g >= 1; g--) {
            var tg = t - g * 0.025;
            if (tg > 0.22) {
                hist.add(acePos(tg));
            }
        }
        trail(dc, hist, 12);
        if (t < 0.95) {
            var p = acePos(t);
            var q = acePos(t + 0.01);
            if (t > 0.22) {
                shadow(dc, p[0], 330, 330 - (p[1] as Numeric));
            }
            ball(dc, p[0], p[1], 15, t * 16.0, dir(p[0], p[1], q[0], q[1]));
        }
        // Clay dust and a mark where the ball lands.
        var lk = seg(t, 0.45, 0.8);
        groundRing(dc, 330, 330, lk, 44);
        pieces(dc, 330, 326, lk, 12, 50, 60, [C_FX_CLAY_DUST, C_FX_CLAY] as Array<Number>, 3);
    }

    hidden function acePos(t as Float) as Array<Numeric> {
        if (t < 0.22) {
            // The toss: up and slow at the top.
            return [84, 300 - 180 * easeOut(t / 0.22)];
        }
        if (t < 0.45) {
            // Fast and down over the net into the service box.
            var k = (t - 0.22) / 0.23;
            return [84 + 246 * k, 116 + 198 * k * k];
        }
        // Low bounce, out of the screen on the right.
        var k = seg(t, 0.45, 0.9);
        return [330 + 160 * k, 314 - 110 * k + 30 * k * k];
    }

    // ---- scene 2 (squash): the ball dies in the nick of the front wall ----

    hidden function nick(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.88);
        ground(dc, 330, o);
        frontWall(dc, o);
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 4; g >= 1; g--) {
            var tg = t - g * 0.03;
            if (tg > 0.0 && tg < 0.4) {
                hist.add(nickPos(tg));
            }
        }
        trail(dc, hist, 12);
        if (t < 0.95) {
            var p = nickPos(t);
            var q = nickPos(t + 0.01);
            shadow(dc, p[0], 330, 330 - (p[1] as Numeric));
            ball(dc, p[0], p[1], 14, t * 10.0, dir(p[0], p[1], q[0], q[1]));
        }
        var wob = seg(t, 0.4, 0.6);
        if (wob > 0.0 && wob < 1.0) {
            drawSparkle(dc, 366, 318, 12 * Math.sin(wob * PI_F), _col);
        }
        groundRing(dc, 350, 330, seg(t, 0.4, 0.75), 30);
    }

    hidden function nickPos(t as Float) as Array<Numeric> {
        if (t < 0.4) {
            // Low and hard into the corner of wall and floor.
            var k = t / 0.4;
            return [70 + 288 * k, 200 + 116 * k * k];
        }
        // It rolls back flat and slows down: no bounce to play.
        var k = seg(t, 0.4, 0.95);
        return [358 - 150 * easeOut(k), 316 - 6 * absF(Math.sin(k * PI_F * 3)) * (1.0 - k)];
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
        pen(dc, 3);
        dc.drawRoundedRectangle(S(152), S(118), S(150), S(218), S(8));
        pen(dc, 1);
        dLine(dc, 152, 162, 302, 162);
        dLine(dc, 152, 292, 302, 292);
        dLine(dc, SX, 162, SX, 292);
        if (sport == SPORT_SQUASH) {
            // No net in squash: a thin red line in the middle.
            dc.setColor(fade(C_FX_SQ_LINE, o), Graphics.COLOR_TRANSPARENT);
            dLine(dc, 152, SY, 302, SY);
        } else {
            dc.setColor(fade(C_WHITE, o), Graphics.COLOR_TRANSPARENT);
            pen(dc, 4);
            dLine(dc, 140, SY, 314, SY);
            pen(dc, 1);
        }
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
        fCirc(dc, p[0], p[1] + 8 * h, 7);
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
        // The winner's last shot lands on the other half: US is the bottom row of the score screen,
        // so a US win ends at the top.
        var endY = side == US ? 146 : 308;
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
        if (sport != SPORT_SQUASH) {
            sideNet(dc, SX, 290, 330, o, 0);
        }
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
            fEll(dc, p[0], 332, 14 - 8 * hgt, 4 - 2 * hgt);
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
                    fCirc(dc, 370 + Math.cos(a) * sp * k, py, 3);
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
        pieces(dc, SX, SY, k, 28, 200, 60, burstColors(), 11);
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
            pen(dc, 4);
            dLine(dc, SX + r0 * Math.cos(a), SY + r0 * Math.sin(a), SX + r1 * Math.cos(a), SY + r1 * Math.sin(a));
            pen(dc, 1);
        }
        var turn = 4.0 * PI_F * easeOut(seg(t, 0.0, 0.8));
        var grow = easeBack(seg(t, 0.0, 0.35));
        if (sport == SPORT_VOLLEY) {
            ball(dc, SX, SY, 70 * grow * (1.0 - 0.3 * o), turn, 0.0);
        } else {
            drawRacketFaded(dc, sport, SX, SY - 20, 1.9 * grow * (1.0 - 0.3 * o), turn.toFloat(), C_WHITE, o * 0.8);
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
                    fCirc(dc, (xs[i] as Number) + (rnd(seed, j + i * 9) - 0.5) * 6, y + 12 + j * 9, 4 - j * 0.5);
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
                    fCirc(dc, cx, cy, 14 + 30 * b);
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
                    pen(dc, 3);
                    dLine(dc, cx + r2 * Math.cos(a), cy + r2 * Math.sin(a) + sag * 0.7, px, py);
                    pen(dc, 1);
                    dc.setColor(fade(mix(col, C_WHITE, 0.4), b * b), Graphics.COLOR_TRANSPARENT);
                    fCirc(dc, px, py, 5 - 3 * b);
                    if (j % 5 == 0) {
                        drawSparkle(dc, px, py + 6, 10 * (1.0 - b), fade(C_WHITE, b));
                    }
                }
            }
        }
    }

    // ---- won match: trophy in a soft gold glow, light rings go out when it lands ----

    hidden function trophy(dc as Graphics.Dc, t as Float) as Void {
        var cy = 222;
        var grow = easeOut(seg(t, 0.0, 0.3));
        // Soft glow behind: discs from wide and dark to small and bright, it breathes a little.
        var br = 1.0 + 0.04 * Math.sin(t * 2.0 * PI_F * 2.0);
        for (var i = 0; i < 5; i++) {
            var r = (150 - i * 26) * grow * br;
            if (r >= 1) {
                dc.setColor(mix(C_GOLD, C_BG, (0.9 - i * 0.07).toFloat()), Graphics.COLOR_TRANSPARENT);
                fCirc(dc, SX, cy, r);
            }
        }
        // Two thin rings go out when the cup lands.
        for (var i = 0; i < 2; i++) {
            var rk = seg(t, 0.45 + i * 0.12, 0.85 + i * 0.12);
            if (rk > 0.0) {
                ring(dc, SX, cy, 60 + 120 * easeOut(rk), rk, C_GOLD, 2);
            }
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

    // Lost match: a line draws, the ball rolls in, slows down and stops. One soft ring. No party.
    hidden function final(dc as Graphics.Dc, t as Float) as Void {
        var y = 236;
        var out = seg(t, 0.82, 1.0);
        var lk = easeOut(seg(t, 0.0, 0.35));
        dc.setColor(fade(C_CHROME, out), Graphics.COLOR_TRANSPARENT);
        fRect(dc, SX - 160 * lk, y + 17, 320 * lk, 3);
        var rk = easeOut(seg(t, 0.1, 0.7));
        var ok = seg(t, 0.68, 1.0);
        if (ok > 0.0) {
            ring(dc, SX, y, 20 + 56 * easeOut(ok), (0.45 + 0.55 * ok).toFloat(), _col, 3);
        }
        if (out < 1.0) {
            ball(dc, SX + 230 * (1.0 - rk), y, 15, ((1.0 - rk) * 10.0).toFloat(), PI_F);
        }
    }

    // ---- scene 13: a second scene of each sport ----

    // Padel: the smash bounces high and flies out over the side wall.
    hidden function overWall(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.88);
        ground(dc, 330, o);
        sideNet(dc, 120, 296, 330, o, 0);
        dc.setColor(fade(0x0E1A22, o), Graphics.COLOR_TRANSPARENT);
        fRect(dc, 330, 196, 24, 134);
        dc.setColor(fade(C_CHROME, o), Graphics.COLOR_TRANSPARENT);
        pen(dc, 4);
        dLine(dc, 330, 196, 330, 330);
        pen(dc, 1);
        flight(dc, t, 0.8, 14, 14.0);
        groundRing(dc, 230, 330, seg(t, 0.28, 0.6), 46);
        // It passed the top of the wall: that is the point.
        var k = seg(t, 0.5, 0.95);
        if (k > 0.0) {
            rays(dc, 342, 180, k, 10, 10, 64, C_WHITE);
            ring(dc, 342, 180, 10 + 50 * easeOut(k), k, _col, 4);
        }
    }

    // Tennis: a drop shot with backspin, it hops back toward the net.
    hidden function dropShot(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.9);
        ground(dc, 330, o);
        sideNet(dc, SX, 282, 330, o, 0);
        var gone = seg(t, 0.12, 0.3);
        if (gone < 1.0) {
            drawRacketFaded(dc, sport, 84, 236 + 26 * easeOut(seg(t, 0.0, 0.14)), 1.1, 0.9, C_WHITE, gone);
        }
        flight(dc, t, 0.97, 14, -16.0);
        var lk = seg(t, 0.45, 0.8);
        groundRing(dc, 296, 330, lk, 40);
        pieces(dc, 296, 326, lk, 10, 36, 40, [C_FX_CLAY_DUST, C_FX_CLAY] as Array<Number>, 3);
        var sk = seg(t, 0.8, 1.0);
        if (sk > 0.0) {
            drawSparkle(dc, 262, 284, 16 * Math.sin(sk * PI_F), _col);
        }
    }

    // Badminton: five shuttles fall into a stack.
    hidden function stack(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.9);
        ground(dc, 330, o);
        // From the top one down: the cork of each sits in the feathers of the one below.
        for (var i = 4; i >= 0; i--) {
            var k = seg(t, i * 0.13, i * 0.13 + 0.2);
            if (k <= 0.0) {
                continue;
            }
            var y = 312 - 30 * i;
            var from = 110;
            // A little push down when the next one lands on it.
            var push = seg(t, i * 0.13 + 0.33, i * 0.13 + 0.43);
            var sink = i < 4 ? 4 * Math.sin(push * PI_F) : 0;
            ball(dc, SX + Math.sin((1.0 - k) * 5.0) * 14, from + (y - from) * easeIn(k) + sink, 24, 0.0, PI_F / 2);
        }
        var e = seg(t, 0.72, 1.0);
        if (e > 0.0) {
            ring(dc, SX, 176, 24 + 80 * easeOut(e), e, _col, 5);
            rays(dc, SX, 176, e, 12, 36, 110, C_WHITE);
        }
    }

    // Squash: a boast, seen from above. Side wall, front wall, then dead in the other corner.
    hidden function boast(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.9);
        dc.setColor(fade(mix(C_FX_SQ_FLOOR, C_BG, 0.45), o), Graphics.COLOR_TRANSPARENT);
        fRect(dc, 137, 140, 180, 210);
        dc.setColor(fade(C_FX_SQ_LINE, o), Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        dLine(dc, 137, 262, 317, 262);
        dLine(dc, SX, 262, SX, 350);
        dc.setColor(fade(C_FX_SQ_WALL, o), Graphics.COLOR_TRANSPARENT);
        pen(dc, 5);
        dLine(dc, 137, 140, 317, 140);
        dLine(dc, 137, 140, 137, 350);
        dLine(dc, 317, 140, 317, 350);
        // The way of the ball stays on the floor.
        var xs = [276, 310, 210, 146];
        var ys = [318, 262, 147, 182];
        var at3 = [0.0, 0.18, 0.45, 0.65];
        dc.setColor(fade(_col, o), Graphics.COLOR_TRANSPARENT);
        pen(dc, 4);
        var bx = xs[0] as Numeric;
        var by = ys[0] as Numeric;
        for (var i = 0; i < 3; i++) {
            var k = seg(t, at3[i], at3[i + 1]);
            if (k > 0.0) {
                bx = xs[i] + (xs[i + 1] - xs[i]) * k;
                by = ys[i] + (ys[i + 1] - ys[i]) * k;
                dLine(dc, xs[i], ys[i], bx, by);
            }
        }
        pen(dc, 1);
        for (var i = 1; i < 4; i++) {
            var h = seg(t, at3[i], at3[i] + 0.3);
            if (h > 0.0) {
                ring(dc, xs[i], ys[i], 6 + (i == 3 ? 60 : 24) * easeOut(h), h, C_WHITE, 3);
            }
        }
        if (o < 1.0) {
            ball(dc, bx, by, 12, (t < 0.65 ? t * 14.0 : 9.1).toFloat(), 0.0);
        }
    }

    // Volleyball: two hands over the tape block the spike straight down.
    hidden function block(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.88);
        ground(dc, 330, o);
        var hit = seg(t, 0.34, 0.5);
        sideNet(dc, SX, 226, 330, o, hit > 0.0 && hit < 1.0 ? 3 * Math.sin(hit * PI_F * 3) : 0);
        var up = easeOut(seg(t, 0.12, 0.32)) - 0.8 * easeIn(seg(t, 0.55, 0.8));
        dc.setColor(fade(_col, o), Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 2; i++) {
            // Arm from below, the palm, four short fingers and a thumb.
            var x = 160 + i * 34;
            var y = 280 - 104 * up - i * 4;
            fRound(dc, x + 6, y + 20, 11, 312 - y, 5);
            fRound(dc, x, y + 6, 23, 22, 8);
            for (var f = 0; f < 4; f++) {
                fRound(dc, x + f * 6, y - (f == 1 || f == 2 ? 8 : 4), 5, 18, 2);
            }
            fRound(dc, x + (i == 0 ? 20 : -6), y + 12, 9, 6, 3);
        }
        flight(dc, t, 0.97, 20, 12.0);
        if (hit > 0.0 && hit < 1.0) {
            rays(dc, 244, 186, hit, 9, 14, 60, C_WHITE);
        }
        var k = seg(t, 0.5, 0.9);
        groundRing(dc, 282, 330, k, 60);
        pieces(dc, 282, 322, k, 14, 60, 70, [C_GOLD, C_WHITE] as Array<Number>, 4);
    }

    // The ball of scene 13 with its trail and shadow, until `until`.
    hidden function flight(dc as Graphics.Dc, t as Float, until as Float, r as Number, turn as Float) as Void {
        var hist = [] as Array<Array<Numeric>>;
        for (var g = 4; g >= 1; g--) {
            var tg = t - g * 0.025;
            if (tg > 0.0 && tg < until) {
                hist.add(flightPos(tg));
            }
        }
        trail(dc, hist, r * 0.8);
        if (t < until) {
            var p = flightPos(t);
            shadow(dc, p[0], 330, 330 - (p[1] as Numeric));
            ball(dc, p[0], p[1], r, t * turn, 0.0);
        }
    }

    hidden function flightPos(t as Float) as Array<Numeric> {
        var k;
        if (sport == SPORT_PADEL) {
            if (t < 0.28) {
                k = t / 0.28;
                return [90 + 140 * k, 130 + 186 * k * k];
            }
            k = (t - 0.28) / 0.52;
            return [230 + 215 * k, 316 - 610 * k + 480 * k * k];
        }
        if (sport == SPORT_VOLLEY) {
            if (t < 0.34) {
                k = t / 0.34;
                return [380 - 132 * k, 140 + 46 * k * k];
            }
            if (t < 0.5) {
                k = (t - 0.34) / 0.16;
                return [248 + 34 * k, 186 + 124 * k * k];
            }
            k = (t - 0.5) / 0.47;
            return [282 + 110 * k, 310 - 90 * Math.sin(k * PI_F)];
        }
        // Tennis: over the net, then three hops back.
        if (t < 0.45) {
            k = t / 0.45;
            return [96 + 200 * k, 250 - 270 * k + 336 * k * k];
        }
        var at4 = [0.45, 0.65, 0.8, 0.9];
        var xs = [296, 276, 264, 258];
        var hs = [46, 20, 8];
        for (var i = 0; i < 3; i++) {
            if (t < at4[i + 1]) {
                k = seg(t, at4[i], at4[i + 1]);
                return [xs[i] + (xs[i + 1] - xs[i]) * k, 316 - hs[i] * 4.0 * k * (1.0 - k)];
            }
        }
        return [258, 316];
    }

    // ---- special moments of our team (specialMoment) ----

    // Comeback: the score line falls into their half, turns, and climbs to the top.
    hidden function comeback(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.92);
        dc.setColor(fade(C_CHROME, o), Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        for (var x = 72; x < 382; x += 20) {
            dLine(dc, x, 244, x + 10, 244);
        }
        var p = easeInOut(seg(t, 0.03, 0.7));
        var n = 26;
        var x0 = 0 as Numeric;
        var y0 = 0 as Numeric;
        pen(dc, 6);
        for (var i = 0; i <= n; i++) {
            var u = p * i / n;
            var x = 82 + 280 * u;
            var y = u < 0.4 ? 244 + 80 * easeInOut((u / 0.4).toFloat()) : 324 - 170 * easeInOut(((u - 0.4) / 0.6).toFloat());
            if (i > 0) {
                dc.setColor(fade(y > 244 ? C_THEM : _col, o), Graphics.COLOR_TRANSPARENT);
                dLine(dc, x0, y0, x, y);
            }
            x0 = x;
            y0 = y;
        }
        pen(dc, 1);
        var k = seg(t, 0.68, 1.0);
        if (k > 0.0) {
            ring(dc, x0, y0, 16 + 90 * easeOut(k), k, _col, 5);
            rays(dc, x0, y0, k, 12, 22, 100, C_WHITE);
            pieces(dc, x0, y0, k, 12, 100, 90, burstColors(), 5);
        }
        if (o < 1.0) {
            ball(dc, x0, y0, 15, p * 16.0, p < 0.35 ? PI_F / 4 : -PI_F / 3);
        }
    }

    // Saved match point: the ball falls to their line, and is dug out just before it lands.
    hidden function saved(dc as Graphics.Dc, t as Float) as Void {
        var o = outro(t, 0.9);
        // Their line glows red until the save.
        var safe = seg(t, 0.4, 0.55);
        dc.setColor(fade(mix(C_WARN, _col, safe), o), Graphics.COLOR_TRANSPARENT);
        pen(dc, 4);
        dLine(dc, 60, 340, 394, 340);
        pen(dc, 1);
        var y;
        var x;
        if (t < 0.4) {
            var k = t / 0.4;
            x = 300 - 73 * k;
            y = 130 + 164 * k * k;
        } else {
            x = SX;
            y = 294 - 116 * easeOut(seg(t, 0.4, 0.75));
        }
        // The dive: in from the left, a small lift at the hit, then out.
        var dive = easeOut(seg(t, 0.2, 0.39));
        var gone = seg(t, 0.6, 0.8);
        if (dive > 0.0 && gone < 1.0) {
            var rx = 60 + 167 * dive;
            var ry = 322 - 10 * Math.sin(seg(t, 0.36, 0.55) * PI_F);
            if (sport == SPORT_VOLLEY) {
                // Two forearms.
                dc.setColor(fade(_col, gone), Graphics.COLOR_TRANSPARENT);
                pen(dc, 12);
                dLine(dc, rx - 110, 332, rx + 16, ry);
                pen(dc, 1);
                fCirc(dc, rx + 16, ry, 9);
            } else {
                drawRacketFaded(dc, sport, rx, ry, 1.1, PI_F / 2, C_WHITE, gone);
            }
        }
        var k = seg(t, 0.4, 0.8);
        if (k > 0.0 && k < 1.0) {
            groundRing(dc, SX, 330, k, 110);
            // Only upward: the score is below the line.
            fan(dc, SX, 300, k, 8, 20, 110, C_WHITE, PI_F, PI_F);
        }
        var e = seg(t, 0.72, 1.0);
        if (e > 0.0) {
            ring(dc, x, y, 24 + 60 * easeOut(e), e, C_GOLD, 5);
        }
        if (o < 1.0) {
            ball(dc, x, y, 18, t * 14.0, t < 0.4 ? PI_F * 0.6 : -PI_F / 2);
        }
    }

    // A long run: one ball for each point (at most 12) lights up on a circle, then they meet in the middle.
    hidden function longRun(dc as Graphics.Dc, t as Float) as Void {
        var n = moments < 3 ? 3 : (moments > 12 ? 12 : moments);
        var cy = 238;
        var meet = easeIn(seg(t, 0.64, 0.8));
        var turn = 1.4 * easeIn(seg(t, 0.5, 0.8));
        if (meet < 1.0) {
            for (var i = 0; i < n; i++) {
                var k = seg(t, 0.5 * i / n, 0.5 * i / n + 0.12);
                if (k <= 0.0) {
                    break;
                }
                var a = -PI_F / 2 + 2.0 * PI_F * i / n + turn;
                var r = 100 * (1.0 - meet);
                var x = SX + r * Math.cos(a);
                var y = cy + r * Math.sin(a);
                if (k < 1.0) {
                    ring(dc, x, y, 14 + 18 * k, k, _col, 3);
                }
                ball(dc, x, y, 15 * easeBack(k), 0.0, (a + PI_F / 2).toFloat());
            }
            return;
        }
        var e = seg(t, 0.8, 1.0);
        ring(dc, SX, cy, 20 + 110 * easeOut(e), e, _col, 6);
        rays(dc, SX, cy, e, 14, 30, 130, C_WHITE);
        pieces(dc, SX, cy, e, 18, 130, 50, burstColors(), 7);
    }
}

// ---- special moments ----

const MO_NONE = 0;
const MO_SAVED = 1;       // we saved a match point earlier, and now won a game or set
const MO_COMEBACK = 2;    // won after we were far behind
const MO_RUN = 3;         // many points in a row

// What was special when our team just won a game, set or match (ev): [MO_*, points in a row].
function specialMoment(m as Match, ev as Number, wasSaved as Boolean) as Array<Number> {
    var lw = m.lastWin();
    var run = lw[0];
    if (wasSaved) {
        return [MO_SAVED, run];
    }
    var games = m.usesGames();
    var back = false;
    if (ev >= EV_SET) {
        var last = m.sets.size() > 0 ? m.sets[m.sets.size() - 1][2] : SET_NORMAL;
        back = games && last != SET_SUPER ? lw[2] <= -3 : lw[3] <= -5;
        if (ev == EV_MATCH) {
            // Behind in sets at some time.
            var d = 0;
            for (var i = 0; i < m.sets.size(); i++) {
                var s = m.sets[i];
                d += s[0] > s[1] ? 1 : (s[0] < s[1] ? -1 : 0);
                back = back || d < 0;
            }
        }
    } else if (games) {
        // From 0-40.
        back = lw[1] <= -3;
    }
    if (back) {
        return [MO_COMEBACK, run];
    }
    return [run >= (games ? 8 : 6) ? MO_RUN : MO_NONE, run];
}

// ---- activity recording on/off ----
// When it is off, Rally makes no recording: the watch then has nothing to ask about (Resume / Save) when it
// closes the app on a wrist-off (Garmin bug CIQQA-4693). The score works the same.

function recordEnabled() as Boolean {
    try {
        var v = Application.Storage.getValue("record");
        return !(v instanceof Boolean) || v;
    } catch (e) {
        return true;
    }
}

function setRecordEnabled(on as Boolean) as Void {
    try {
        Application.Storage.setValue("record", on);
    } catch (e) {
        dbg("setRecordEnabled failed");
    }
}

// The system closed the app during a recording. Written in Game.saveIfRecording(), read once at the next start.
function setSystemClosed() as Void {
    try {
        Application.Storage.setValue("sysEnd", true);
    } catch (e) {
        dbg("setSystemClosed failed");
    }
}

function takeSystemClosed() as Boolean {
    try {
        var v = Application.Storage.getValue("sysEnd");
        if (v instanceof Boolean && v) {
            Application.Storage.deleteValue("sysEnd");
            return true;
        }
    } catch (e) {
        dbg("takeSystemClosed failed");
    }
    return false;
}
