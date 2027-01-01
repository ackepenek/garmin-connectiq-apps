import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Extra pages of the score screen: Court (who serves, from where, to which box) and Momentum.
// Us at the bottom (near side), them at the top: the same as the score rows and the buttons.

const PAGE_IN_MS = 1500;       // entry animation of the court page, then the serve loop starts
const SERVE_LOOP_MS = 2800;    // one serve on the Court page, then again

// ---- court page ----

// The serve, made clear: the server's own box with a moving dashed edge and an "S" badge, a thick arrow
// that draws in from the server to the target box, partners as faint marks. Each serve the camera moves
// in a little toward the target box, and the box glows when the ball lands.
class CourtPage {
    hidden var _sport as Number;
    hidden var _w as Number;
    hidden var _z as Float = 1.0;      // camera zoom, 1 = none
    hidden var _fx as Float = 0.0;     // camera focus
    hidden var _fy as Float = 0.0;
    // Serve text at the bottom, fitted once: [text, font, fitted text]. Measuring each frame is slow.
    hidden var _serveFit as Array? = null;
    hidden const TOP = 89;
    hidden const BOT = 365;
    hidden const NET = 227;
    // Sideways bend of the serve path, px.
    hidden const BEND = 34;
    // Tennis: doubles alley, from the doubles side line to the singles side line (1.37 m of 10.97 m).
    hidden const ALLEY = 18;
    // Squash: service box in each back corner of the short line (1.6 m square), and the red line color.
    hidden const SQ_BOX_W = 36;
    hidden const SQ_BOX_H = 45;
    hidden const SQ_RED = 0xD0342C;
    hidden const SQ_WALL = 0xE8E2D4;
    hidden const SQ_RIM = 0xB08A5A;     // light wood edge of the dark squash floor

    function initialize(sport as Number) {
        _sport = sport;
        // Badminton is narrower; padel, tennis (doubles width), squash and volleyball use the same width.
        _w = sport == SPORT_BADMINTON ? 132 : 144;
    }

    // Distance from the net to the service line (padel, tennis, badminton) or attack line (volleyball), in px.
    // Squash has no net: distance from the front wall (TOP) to the short line.
    hidden function svc() as Number {
        if (_sport == SPORT_BADMINTON) {
            return 43;
        } else if (_sport == SPORT_TENNIS) {
            return 74;      // 6.4 m of the 11.9 m half
        } else if (_sport == SPORT_SQUASH) {
            return 121;     // 4.26 m of the 9.75 m court
        } else if (_sport == SPORT_VOLLEY) {
            return 48;
        }
        return 100;         // padel
    }

    hidden function floorColor() as Number {
        if (_sport == SPORT_BADMINTON) {
            return 0x1D5A3E;
        } else if (_sport == SPORT_TENNIS) {
            return 0x5A2A1A;    // dark clay: white lines and the side colors stand out
        } else if (_sport == SPORT_SQUASH) {
            return 0x3A2C1C;    // dark maple: red lines stand out; a light rim marks the edge
        } else if (_sport == SPORT_VOLLEY) {
            return 0x6E5630;
        }
        return 0x1D3E78;        // padel
    }

    // ---- camera: court px to screen px ----

    hidden function cx(v as Numeric) as Number {
        return toN(_fx + (v - _fx) * _z);
    }

    hidden function cy(v as Numeric) as Number {
        return toN(_fy + (v - _fy) * _z);
    }

    hidden function cl(v as Numeric) as Number {
        return toN(v * _z);
    }

    hidden function line(dc as Graphics.Dc, ax as Numeric, ay as Numeric, bx as Numeric, by as Numeric) as Void {
        dLine(dc, cx(ax), cy(ay), cx(bx), cy(by));
    }

    hidden function rect(dc as Graphics.Dc, x0 as Numeric, y0 as Numeric, x1 as Numeric, y1 as Numeric, fill as Boolean) as Void {
        var a = cx(x0);
        var b = cy(y0);
        if (fill) {
            fRect(dc, a, b, cx(x1) - a, cy(y1) - b);
        } else {
            dRect(dc, a, b, cx(x1) - a, cy(y1) - b);
        }
    }

    // Dashed straight line; ph moves the dashes along it (marching edge).
    hidden function dash(dc as Graphics.Dc, ax as Numeric, ay as Numeric, bx as Numeric, by as Numeric, ph as Number) as Void {
        var len = absF(bx - ax) + absF(by - ay);
        if (len <= 0) {
            return;
        }
        var dx = (bx - ax) / len.toFloat();
        var dy = (by - ay) / len.toFloat();
        for (var t = -(ph % 11); t < len; t += 11) {
            var t0 = t < 0 ? 0 : t;
            var t1 = t + 6 > len ? len : t + 6;
            if (t1 > t0) {
                line(dc, ax + dx * t0, ay + dy * t0, ax + dx * t1, ay + dy * t1);
            }
        }
    }

    // ---- court ----

    // g: 1 = hidden, 0 = full color.
    hidden function lines(dc as Graphics.Dc, g as Float) as Void {
        var x0 = SX - _w / 2;
        var x1 = SX + _w / 2;
        var s = svc();
        if (_sport == SPORT_SQUASH) {
            squashLines(dc, g, x0, x1, TOP + s);
            return;
        }
        // Tennis: the service lines end at the singles side lines.
        var in0 = _sport == SPORT_TENNIS ? x0 + ALLEY : x0;
        var in1 = _sport == SPORT_TENNIS ? x1 - ALLEY : x1;
        dc.setColor(fade(C_WHITE, 0.15 + 0.85 * g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        rect(dc, x0, TOP, x1, BOT, false);
        line(dc, in0, NET - s, in1, NET - s);
        line(dc, in0, NET + s, in1, NET + s);
        if (_sport == SPORT_PADEL) {
            line(dc, SX, NET - s, SX, NET + s);
        } else if (_sport == SPORT_TENNIS) {
            // Center service line, singles side lines, center marks on the base lines.
            line(dc, SX, NET - s, SX, NET + s);
            line(dc, in0, TOP, in0, BOT);
            line(dc, in1, TOP, in1, BOT);
            line(dc, SX, TOP, SX, TOP + 6);
            line(dc, SX, BOT - 6, SX, BOT);
        } else if (_sport == SPORT_BADMINTON) {
            // Center lines from the short service lines to the back, doubles long service lines, singles side lines.
            line(dc, SX, TOP, SX, NET - s);
            line(dc, SX, NET + s, SX, BOT);
            line(dc, x0, TOP + 16, x1, TOP + 16);
            line(dc, x0, BOT - 16, x1, BOT - 16);
            pen(dc, 1);
            line(dc, x0 + 10, TOP, x0 + 10, BOT);
            line(dc, x1 - 10, TOP, x1 - 10, BOT);
        }
        // Volleyball: only the attack lines.
        pen(dc, 1);
    }

    // Squash from above, the front wall at the top: red short line at sy, the half-court line from it
    // to the back wall, and a service box in each back corner of the short line.
    hidden function squashLines(dc as Graphics.Dc, g as Float, x0 as Number, x1 as Number, sy as Number) as Void {
        dc.setColor(fade(SQ_RED, 0.15 + 0.85 * g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        line(dc, x0, sy, x1, sy);
        line(dc, SX, sy, SX, BOT);
        rect(dc, x0, sy, x0 + SQ_BOX_W, sy + SQ_BOX_H, false);
        rect(dc, x1 - SQ_BOX_W, sy, x1, sy + SQ_BOX_H, false);
        pen(dc, 1);
    }

    // Padel: back glass and side glass, wire mesh in the middle of the sides.
    // Squash: the four walls, the front wall thick with the red tin along it.
    // Tennis, badminton, volleyball: no walls.
    hidden function walls(dc as Graphics.Dc, g as Float) as Void {
        if (_sport == SPORT_SQUASH) {
            var sx0 = SX - _w / 2;
            var sx1 = SX + _w / 2;
            dc.setColor(fade(SQ_WALL, 0.2 + 0.8 * g), Graphics.COLOR_TRANSPARENT);
            rect(dc, sx0 - 4, TOP - 10, sx1 + 4, TOP, true);
            pen(dc, 4);
            line(dc, sx0 - 2, TOP, sx0 - 2, BOT + 2);
            line(dc, sx1 + 2, TOP, sx1 + 2, BOT + 2);
            line(dc, sx0 - 2, BOT + 2, sx1 + 2, BOT + 2);
            dc.setColor(fade(SQ_RED, 0.2 + 0.8 * g), Graphics.COLOR_TRANSPARENT);
            pen(dc, 2);
            line(dc, sx0 - 4, TOP - 2, sx1 + 4, TOP - 2);
            pen(dc, 1);
            return;
        }
        if (_sport != SPORT_PADEL) {
            return;
        }
        var x0 = SX - _w / 2 - 6;
        var x1 = SX + _w / 2 + 6;
        dc.setColor(fade(0x8FB8D8, 0.2 + 0.8 * g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 4);
        line(dc, x0, TOP - 6, x1, TOP - 6);
        line(dc, x0, BOT + 6, x1, BOT + 6);
        line(dc, x0, TOP - 6, x0, TOP + 58);
        line(dc, x1, TOP - 6, x1, TOP + 58);
        line(dc, x0, BOT + 6, x0, BOT - 58);
        line(dc, x1, BOT + 6, x1, BOT - 58);
        pen(dc, 1);
        dc.setColor(fade(C_CHROME, 0.2 + 0.8 * g), Graphics.COLOR_TRANSPARENT);
        for (var y = TOP + 66; y < BOT - 62; y += 8) {
            line(dc, x0, y, x0, y + 3);
            line(dc, x1, y, x1, y + 3);
        }
    }

    // Net with a shadow and square posts. Squash has no net.
    hidden function net(dc as Graphics.Dc, g as Float) as Void {
        if (_sport == SPORT_SQUASH) {
            return;
        }
        var x0 = SX - _w / 2 - 12;
        var x1 = SX + _w / 2 + 12;
        dc.setColor(fade(0x000000, 0.5 + 0.5 * g), Graphics.COLOR_TRANSPARENT);
        rect(dc, x0, NET + 2, x1, NET + 6, true);
        dc.setColor(fade(C_WHITE, g), Graphics.COLOR_TRANSPARENT);
        pen(dc, 4);
        line(dc, x0, NET, x1, NET);
        pen(dc, 1);
        dc.setColor(fade(C_SOFT, g), Graphics.COLOR_TRANSPARENT);
        fRect(dc, cx(x0) - 3, cy(NET) - 5, 6, 10);
        fRect(dc, cx(x1) - 3, cy(NET) - 5, 6, 10);
    }

    // ---- people ----

    // The server from above: soft shadow, body in the side color, a white ring,
    // the racket toward the net on the outer side (sgn), away from the "S" badge.
    hidden function player(dc as Graphics.Dc, x as Numeric, y as Numeric, side as Number, s as Float, sgn as Number) as Void {
        if (s <= 0.0) {
            return;
        }
        var col = side == US ? C_US : C_THEM;
        var r = 11 * s * _z;
        var px = cx(x);
        var py = cy(y);
        if (_sport != SPORT_VOLLEY) {
            // Racket toward the net; squash: toward the front wall (top) for both sides.
            var up = side == US || _sport == SPORT_SQUASH;
            var phi = Math.atan2(up ? -0.81 : 0.81, sgn * 0.58);
            drawRacket(dc, _sport, px + 21 * s * _z * Math.cos(phi), py + 21 * s * _z * Math.sin(phi),
                (0.42 * s * _z).toFloat(), (phi + PI_F / 2).toFloat(), C_SOFT);
        }
        dc.setColor(0x000000, Graphics.COLOR_TRANSPARENT);
        fEll(dc, px, py + r * 0.9, r, r * 0.4);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        fCirc(dc, px, py, r);
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        pen(dc, 2);
        dCirc(dc, px, py, r);
        pen(dc, 1);
    }

    // Everyone else: a flat mark in the side color, k = how much of the floor shows through.
    hidden function mark(dc as Graphics.Dc, x as Numeric, y as Numeric, side as Number, r as Number, k as Float, s as Float, floor as Number) as Void {
        if (s <= 0.0) {
            return;
        }
        dc.setColor(mix(side == US ? C_US : C_THEM, floor, k), Graphics.COLOR_TRANSPARENT);
        fCirc(dc, cx(x), cy(y), r * s * _z);
    }

    // "S" badge beside the server, in the server's color. It pops in and its edge breathes.
    hidden function badge(dc as Graphics.Dc, x as Numeric, y as Numeric, col as Number, s as Float, breath as Float) as Void {
        if (s <= 0.0) {
            return;
        }
        var h = toN(18 * s);
        var px = cx(x);
        var py = cy(y);
        dc.setColor(mix(col, C_BG, 0.35 + 0.35 * breath), Graphics.COLOR_TRANSPARENT);
        fRound(dc, px - h / 2 - 3, py - h / 2 - 3, h + 6, h + 6, 6);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        fRound(dc, px - h / 2, py - h / 2, h, h, 4);
        if (s > 0.7) {
            dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
            dText(dc, px, py, Graphics.FONT_XTINY, "S", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // ---- the serve ----

    // Thick arrow from the server along the serve path to the target, drawn up to k (0..1).
    // It starts thin and dark, and grows wider and brighter toward the head.
    hidden function arrow(dc as Graphics.Dc, ax as Numeric, ay as Numeric, bx as Numeric, by as Numeric,
            u0 as Float, k as Float, col as Number, floor as Number) as Void {
        if (k <= u0) {
            return;
        }
        var n = 14;
        var prev = arc(ax, ay, bx, by, u0, BEND);
        var end = k - (1.0 - u0) * 0.1;     // the line stops under the head
        for (var i = 1; i <= n; i++) {
            var u = u0 + (end - u0) * i / n.toFloat();
            var q = arc(ax, ay, bx, by, u, BEND);
            var t = (u - u0) / (1.0 - u0);
            dc.setColor(mix(floor, col, (0.3 + 0.7 * t).toFloat()), Graphics.COLOR_TRANSPARENT);
            pen(dc, 2 + 4 * t * _z);
            line(dc, prev[0], prev[1], q[0], q[1]);
            prev = q;
        }
        pen(dc, 1);
        // Head: a triangle from the line end to the tip.
        var tip = arc(ax, ay, bx, by, k, BEND);
        var dx = tip[0] - prev[0];
        var dy = tip[1] - prev[1];
        var d = Math.sqrt(dx * dx + dy * dy);
        if (d < 1.0) {
            return;
        }
        var nx = -dy / d * 8.0;
        var ny = dx / d * 8.0;
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(SP([[cx(tip[0]), cy(tip[1])], [cx(prev[0] + nx), cy(prev[1] + ny)], [cx(prev[0] - nx), cy(prev[1] - ny)]]));
    }

    // The ball for loop phase p: bounce or toss, a ride along the arrow, on to the receiver.
    hidden function serveBall(dc as Graphics.Dc, p as Float, u0 as Float,
            sx as Numeric, sy as Numeric, toward as Number, lx as Numeric, ly as Numeric,
            rx as Numeric, ry as Numeric) as Void {
        var hand = arc(sx, sy, lx, ly, u0, BEND);
        var bx = hand[0];
        var by = hand[1];
        var hgt = 0.0;
        if (p < 0.14) {
            // Padel: the ball bounces once before the serve. Tennis, squash, badminton, volleyball: a short toss.
            var k = p / 0.14;
            hgt = _sport == SPORT_PADEL ? (1.0 - absF(2.0 * k - 1.0)) * 0.5 : 0.6 * Math.sin(PI_F * k);
        } else if (p < 0.5) {
            var k = easeInOut((p - 0.14) / 0.36);
            var q = arc(sx, sy, lx, ly, u0 + (1.0 - u0) * k, BEND);
            bx = q[0];
            by = q[1];
            hgt = 0.25 + Math.sin(PI_F * k);
        } else if (p < 0.78) {
            var k = (p - 0.5) / 0.28;
            bx = lx + (rx - lx) * k;
            by = ly + (ry - ly) * k;
            hgt = 0.5 * Math.sin(PI_F * k);
        } else {
            return;
        }
        dc.setColor(0x000000, Graphics.COLOR_TRANSPARENT);
        fEll(dc, cx(bx), cy(by + 3), cl(6), cl(3));
        drawBall(dc, _sport, cx(bx), cy(by - 14 * hgt), (6 + 2 * hgt) * _z, (p * 20.0).toFloat(), (toward < 0 ? -PI_F / 2 : PI_F / 2).toFloat());
    }

    // Point at u (0..1) on a path from a to b that bends sideways by `bend` px (seen from above).
    hidden function arc(ax as Numeric, ay as Numeric, bx as Numeric, by as Numeric, u as Float, bend as Number) as Array<Numeric> {
        var x = ax + (bx - ax) * u;
        var y = ay + (by - ay) * u;
        // Bend away from the center line, so the path does not hide behind the net.
        var side = bx > ax ? -1 : 1;
        x += side * bend * 4.0 * u * (1.0 - u) * 0.35;
        return [x, y];
    }

    // Scale of item i when the page opens (easeBack pop, one after the other).
    hidden function pop(since as Number, i as Number, on as Boolean) as Float {
        if (!on) {
            return 1.0;
        }
        var k = seg(since, 250 + i * 110, 650 + i * 110);
        return k <= 0.0 ? 0.0 : easeBack(k);
    }

    // ---- page ----

    function draw(dc as Graphics.Dc, g as Game, now as Number, enterAt as Number, scoreFont as Graphics.FontType) as Void {
        var m = g.match;
        var on = animEnabled();
        var since = now - enterAt;
        var gIn = on ? 1.0 - easeOut(seg(since, 0, 500)) : 0.0;
        var x0 = SX - _w / 2;
        var x1 = SX + _w / 2;
        var s = svc();
        var live = m.over == 0;
        var server = m.serve;
        var receiver = 1 - server;
        var srvBottom = server == US;
        var squash = _sport == SPORT_SQUASH;
        var cs = m.serveSide();
        var picks = cs.equals("P");         // squash: the server picks the box; we draw the right one
        var right = !cs.equals("L");
        // Padel and tennis: "" at a deciding point (golden, star, no-ad), the receivers pick the side.
        // Then no side is drawn: the target spans both service boxes and the server stands in the middle.
        var open = live && cs.length() == 0 && (_sport == SPORT_PADEL || _sport == SPORT_TENNIS);
        // Screen x side of the server: our right is the screen right, their right is the screen left.
        // Squash: both sides face the front wall at the top, so the right box is always the screen right.
        var sgn = (right ? 1 : -1) * (srvBottom || squash ? 1 : -1);
        // From the server toward the net and the other half (squash: toward the front wall).
        var toward = srvBottom || squash ? -1 : 1;
        var sc = server == US ? C_US : C_THEM;
        var floor = floorColor();

        // Target box of the serve: diagonal, in the other half.
        var bx0 = x0;
        var bx1 = x1;
        var by0 = TOP;
        var by1 = NET;
        // The server's own box (where the serve is from), in the server's half.
        var ox0 = x0;
        var ox1 = x1;
        var oy0 = srvBottom ? NET : TOP;
        var oy1 = srvBottom ? BOT : NET;
        if (_sport != SPORT_VOLLEY) {
            if (sgn > 0) {
                bx1 = SX;
                ox0 = SX;
            } else {
                bx0 = SX;
                ox1 = SX;
            }
        }
        if (_sport == SPORT_PADEL) {
            by0 = srvBottom ? NET - s : NET;
            by1 = srvBottom ? NET : NET + s;
            // Padel: the own service box; the server stands just behind its back line.
            oy0 = srvBottom ? NET : NET - s;
            oy1 = srvBottom ? NET + s : NET;
        } else if (_sport == SPORT_TENNIS) {
            // Tennis: the diagonal service box between the singles side lines. The own box is the back
            // part of the server's half on the same side; the server stands behind its base line.
            by0 = srvBottom ? NET - s : NET;
            by1 = srvBottom ? NET : NET + s;
            oy0 = srvBottom ? NET + s : TOP;
            oy1 = srvBottom ? BOT : NET - s;
            if (sgn > 0) {
                bx0 = x0 + ALLEY;
                ox1 = x1 - ALLEY;
            } else {
                bx1 = x1 - ALLEY;
                ox0 = x0 + ALLEY;
            }
        } else if (_sport == SPORT_SQUASH) {
            // Squash: the own box is the service box in the back corner; the serve hits the front wall
            // and lands in the back quarter on the other side.
            by0 = TOP + s;
            by1 = BOT;
            oy0 = TOP + s;
            oy1 = TOP + s + SQ_BOX_H;
            ox0 = sgn > 0 ? x1 - SQ_BOX_W : x0;
            ox1 = sgn > 0 ? x1 : x0 + SQ_BOX_W;
        } else if (_sport == SPORT_BADMINTON) {
            by0 = srvBottom ? TOP + 16 : NET + s;
            by1 = srvBottom ? NET - s : BOT - 16;
            oy0 = srvBottom ? NET + s : TOP + 16;
            oy1 = srvBottom ? BOT - 16 : NET - s;
        } else {
            // Volleyball: the whole other half.
            by0 = srvBottom ? TOP : NET;
            by1 = srvBottom ? NET : BOT;
        }
        if (open) {
            var in0 = _sport == SPORT_TENNIS ? x0 + ALLEY : x0;
            var in1 = _sport == SPORT_TENNIS ? x1 - ALLEY : x1;
            bx0 = in0;
            bx1 = in1;
            ox0 = in0;
            ox1 = in1;
        }
        var lx = (bx0 + bx1) / 2;
        var ly = (by0 + by1) / 2;
        // Where the serve path ends before it goes on to the receiver. Squash: a point on the front wall,
        // then the ball comes back to the target box.
        var wx = lx;
        var wy = ly;
        if (squash) {
            wx = SX - sgn * _w / 8;
            wy = TOP + 4;
        }

        // People. Padel and badminton: the server behind the service line in the own box; tennis: behind the
        // base line near the center mark; squash: in the service box; volleyball: behind the end line.
        var srvX = SX + sgn * _w / 4;
        var srvY = NET - toward * (s + 16);
        var rcvX = SX - sgn * _w / 4;
        var rcvY = NET + toward * (s + 30);
        if (_sport == SPORT_BADMINTON) {
            srvY = NET - toward * (s + 20);
            rcvY = NET + toward * (s + 40);
        } else if (_sport == SPORT_TENNIS) {
            srvX = SX + sgn * 22;
            srvY = srvBottom ? BOT + 12 : TOP - 12;
            rcvX = SX - sgn * (_w / 2 - ALLEY - 8);
            rcvY = NET + toward * (s + 52);
        } else if (_sport == SPORT_SQUASH) {
            srvX = SX + sgn * (_w / 2 - SQ_BOX_W / 2);
            srvY = TOP + s + SQ_BOX_H / 2;
            rcvY = BOT - 34;
        } else if (_sport == SPORT_VOLLEY) {
            srvX = SX + sgn * (_w / 2 - 14);
            srvY = srvBottom ? BOT + 12 : TOP - 12;
            rcvY = NET + toward * 90;
        }

        if (open) {
            srvX = SX;
            rcvX = SX;
        }

        // Serve loop phase, camera zoom toward the target box, glow of the box when the ball lands.
        var p = -1.0;
        var glow = 0.0;
        _z = 1.0;
        _fx = lx.toFloat();
        _fy = ly.toFloat();
        if (live && on && since >= PAGE_IN_MS) {
            p = ((since - PAGE_IN_MS) % SERVE_LOOP_MS) / SERVE_LOOP_MS.toFloat();
            var zk = p < 0.6 ? easeInOut(seg(p, 0.1, 0.5)) : 1.0 - easeInOut(seg(p, 0.62, 1.0));
            _z = 1.0 + (_sport == SPORT_VOLLEY ? 0.03 : 0.06) * zk;
            // The ball lands at the end of the arrow; squash: after the front wall, at the end of the bounce back.
            var land = squash ? seg(p, 0.76, 1.0) : seg(p, 0.48, 0.9);
            glow = land > 0.0 ? 1.0 - easeOut(land) : 0.0;
        }

        // Floor: the server's half a little brighter (squash: one shared court, no halves).
        dc.setColor(fade(floor, 0.3 + 0.7 * gIn), Graphics.COLOR_TRANSPARENT);
        rect(dc, x0, TOP, x1, BOT, true);
        if (squash) {
            dc.setColor(fade(SQ_RIM, 0.3 + 0.7 * gIn), Graphics.COLOR_TRANSPARENT);
            pen(dc, 2);
            rect(dc, x0 + 1, TOP + 1, x1 - 1, BOT - 1, false);
            pen(dc, 1);
        }
        if (live && !squash) {
            dc.setColor(fade(mix(floor, C_WHITE, 0.07), 0.3 + 0.7 * gIn), Graphics.COLOR_TRANSPARENT);
            rect(dc, x0, srvBottom ? NET : TOP, x1, srvBottom ? BOT : NET, true);
        }

        var breath = on ? 0.5 + 0.5 * Math.sin(now / 1000.0 * 2.0 * PI_F * 0.45) : 0.5;
        if (live) {
            var bIn = on ? easeOut(seg(since, 350, 900)) : 1.0;
            // Own box: a light tint and a dashed edge that moves slowly.
            if (_sport != SPORT_VOLLEY && bIn > 0.0) {
                dc.setColor(mix(floor, sc, 0.12 * bIn), Graphics.COLOR_TRANSPARENT);
                rect(dc, ox0 + 2, oy0 + 2, ox1 - 1, oy1 - 1, true);
            }
            // Target box: fades in, breathes, flashes when the ball lands.
            if (bIn > 0.0) {
                dc.setColor(mix(floor, sc, ((0.2 + 0.14 * breath + 0.5 * glow) * bIn).toFloat()), Graphics.COLOR_TRANSPARENT);
                rect(dc, bx0 + 2, by0 + 2, bx1 - 1, by1 - 1, true);
            }
        }

        lines(dc, gIn);
        walls(dc, gIn);

        if (live) {
            var bIn = on ? easeOut(seg(since, 350, 900)) : 1.0;
            var ph = on ? (now / 90) : 0;
            if (bIn > 0.0) {
                dc.setColor(mix(floor, sc, 0.85 * bIn), Graphics.COLOR_TRANSPARENT);
                pen(dc, 2);
                if (_sport == SPORT_VOLLEY) {
                    // Serve zone: behind the end line on the server's side.
                    var ey = srvBottom ? BOT : TOP;
                    pen(dc, 4);
                    line(dc, SX + sgn * 8, ey, SX + sgn * _w / 2, ey);
                } else {
                    dash(dc, ox0 + 2, oy0 + 2, ox1 - 2, oy0 + 2, ph);
                    dash(dc, ox1 - 2, oy0 + 2, ox1 - 2, oy1 - 2, ph);
                    dash(dc, ox1 - 2, oy1 - 2, ox0 + 2, oy1 - 2, ph);
                    dash(dc, ox0 + 2, oy1 - 2, ox0 + 2, oy0 + 2, ph);
                }
                // Target edge, and a square ripple out of it on the landing.
                dc.setColor(mix(floor, sc, bIn), Graphics.COLOR_TRANSPARENT);
                pen(dc, 3);
                rect(dc, bx0 + 1, by0 + 1, bx1, by1, false);
                if (glow > 0.0) {
                    var e = toN(2 + 10 * (1.0 - glow));
                    dc.setColor(mix(C_BG, sc, glow), Graphics.COLOR_TRANSPARENT);
                    pen(dc, 2);
                    rect(dc, bx0 - e, by0 - e, bx1 + e, by1 + e, false);
                }
                pen(dc, 1);
            }
        }
        net(dc, gIn);

        if (live) {
            // Partners and the receiver: faint, so the server stands out.
            if (_sport == SPORT_PADEL) {
                mark(dc, SX - sgn * _w / 4, NET - toward * 42, server, 5, 0.55, pop(since, 3, on), floor);
                mark(dc, SX + sgn * _w / 4, NET + toward * (s - 10), receiver, 5, 0.55, pop(since, 2, on), floor);
            }
            mark(dc, rcvX, rcvY, receiver, 8, 0.2, pop(since, 1, on), floor);
            // Arrow from the server to the target box: draws in once, stays.
            // Squash: two arrows, to the front wall and from there to the target box.
            var dx = wx - srvX;
            var dy = wy - srvY;
            var u0 = (16.0 / Math.sqrt(dx * dx + dy * dy)).toFloat();
            var aIn = on ? easeInOut(seg(since, 700, 1400)) : 1.0;
            if (squash) {
                var a1 = aIn < 0.5 ? aIn * 2.0 : 1.0;
                arrow(dc, srvX, srvY, wx, wy, u0, (u0 + (1.0 - u0) * a1).toFloat(), sc, floor);
                if (aIn > 0.5) {
                    arrow(dc, wx, wy, lx, ly, 0.0, ((aIn - 0.5) * 2.0).toFloat(), sc, floor);
                }
            } else {
                arrow(dc, srvX, srvY, lx, ly, u0, (u0 + (1.0 - u0) * aIn).toFloat(), sc, floor);
            }
            player(dc, srvX, srvY, server, pop(since, 0, on), sgn);
            if (p >= 0.0) {
                // Squash: the ball ends in the target box; others: it goes on to the receiver.
                serveBall(dc, p, u0, srvX, srvY, toward, wx, wy, squash ? lx : rcvX, squash ? ly : rcvY);
            }
            // "S" badge: inner side and a bit back (volleyball: outer side, the court end is near the text;
            // tennis: inner side only, the server is already behind the base line).
            // Far enough that the tossed ball does not touch it.
            var bdx = _sport == SPORT_VOLLEY ? sgn * 30 : -sgn * 30;
            var bdy = _sport == SPORT_VOLLEY || _sport == SPORT_TENNIS ? 0 : -toward * 12;
            badge(dc, srvX + bdx, srvY + bdy, sc, on ? (seg(since, 900, 1300) <= 0.0 ? 0.0 : easeBack(seg(since, 900, 1300))) : 1.0, breath.toFloat());
        }
        _z = 1.0;

        // Names at the left of each half, the points at the right.
        var fk = gIn;
        dc.setColor(fade(C_THEM, fk), Graphics.COLOR_TRANSPARENT);
        dText(dc, x0 - 20, NET - 62, Graphics.FONT_XTINY, str(Rez.Strings.Them), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dText(dc, x1 + 22, NET - 62, scoreFont, m.pointLabel(THEM), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(fade(C_US, fk), Graphics.COLOR_TRANSPARENT);
        dText(dc, x0 - 20, NET + 62, Graphics.FONT_XTINY, str(Rez.Strings.Us), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dText(dc, x1 + 22, NET + 62, scoreFont, m.pointLabel(US), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // Title and the serve in words.
        dc.setColor(fade(sportColor(_sport), fk), Graphics.COLOR_TRANSPARENT);
        dText(dc, SX, 50, Graphics.FONT_XTINY, str(Rez.Strings.CourtUp), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var text = str(Rez.Strings.MatchOver);
        // Shorter text without "Serve:" for when the full text does not fit (small round screens).
        var shortText = text;
        var tc = C_SOFT;
        if (live) {
            tc = sc;
            shortText = str(teamName(m, server));
            var tail = "";
            if (picks) {
                // Squash: first serve of a hand, the server chooses the box.
                tail = str(Rez.Strings.PickBox);
                tc = C_GOLD;
            } else if (squash && cs.length() > 0) {
                // Squash: the engine does not know which box the server picked, so say "switch", not right/left.
                tail = str(Rez.Strings.SwitchBox);
            } else if (cs.length() > 0) {
                tail = str(right ? Rez.Strings.SideRight : Rez.Strings.SideLeft);
            }
            if (tail.length() > 0) {
                shortText += " · " + tail;
            }
            text = str(Rez.Strings.ServeNext) + " " + shortText;
            if (m.usesGames() && m.isDecidingPoint()) {
                // Golden point: the receivers choose the side.
                text = str(Rez.Strings.ReceiverPicks);
                shortText = text;
                tc = C_GOLD;
            }
        }
        dc.setColor(fade(tc, fk), Graphics.COLOR_TRANSPARENT);
        var sf = _serveFit;
        if (sf == null || !(sf[0] as String).equals(text)) {
            // Made once per text: the full text if it fits (smaller font allowed), else the short text, else cut.
            var w = rowWidth(408, 44);
            var maxW = S(w < 250 ? w : 250);
            var ft = fitText(dc, text, Graphics.FONT_XTINY, maxW, 14);
            if (!(ft[1] as String).equals(text) && !shortText.equals(text)) {
                ft = fitText(dc, shortText, Graphics.FONT_XTINY, maxW, 14);
            }
            sf = [text, ft[0], ft[1]];
            _serveFit = sf;
        }
        dText(dc, SX, 408, sf[1] as Graphics.FontType, sf[2] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

// The name of a side. While our team serves and we know who of us it is: "ME" or the partner.
function teamName(m as Match, side as Number) as ResourceId {
    if (side != US) {
        return Rez.Strings.Them;
    }
    var who = m.serve == US && m.over == 0 ? m.ourServer() : -1;
    return who < 0 ? Rez.Strings.Us : (who == 0 ? Rez.Strings.MeUp : Rez.Strings.MateUp);
}

// ---- momentum page ----

// Lead after every point (us minus them) as a line, the area in the leading side's color.
// Thin marks where a game (padel, tennis) or a set ended (badminton and squash call a set a "game"). The line draws from left to right when the page opens.
function drawMomentum(dc as Graphics.Dc, g as Game, tl as Array<Array<Number> >, now as Number, enterAt as Number) as Void {
    var m = g.match;
    var on = animEnabled();
    var since = now - enterAt;
    var accent = sportColor(g.sport);
    dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
    dText(dc, SX, 64, Graphics.FONT_XTINY, str(Rez.Strings.MomentumUp), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

    var left = 70;
    var right = 384;
    var mid = 206;
    var amp = 74;
    // THEM at the top and US at the bottom, like on the match screen.
    dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
    dText(dc, left, mid - amp - 14, Graphics.FONT_XTINY, str(Rez.Strings.Them), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
    dText(dc, left, mid + amp + 14, Graphics.FONT_XTINY, str(Rez.Strings.Us), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    dc.setColor(C_TRACK, Graphics.COLOR_TRANSPARENT);
    pen(dc, 2);
    dLine(dc, left, mid, right, mid);
    pen(dc, 1);

    var n = tl.size();
    if (n == 0) {
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dText(dc, SX, mid - 24, Graphics.FONT_XTINY, str(Rez.Strings.NoPointsYet), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    } else {
        // The page redraws up to 20 times a second: the columns and lines are made only when the timeline changes.
        if (tl != gMomTl || m.usesGames() != gMomGames) {
            gMomPix = momentumPix(tl, m.usesGames(), left, right, mid, amp);
            gMomTl = tl;
            gMomGames = m.usesGames();
        }
        var pix = gMomPix;
        var cnt = pix.size();
        var shown = on ? toN(cnt * easeOut(seg(since, 150, 1300))) : cnt;
        var pen1 = S(1);
        var pen3 = S(3);
        var markTop = S(mid - amp);
        var markBot = S(mid + amp);
        var last = 0;
        for (var i = 0; i < shown; i++) {
            var e = pix[i];
            // Area: a column down to the zero line.
            dc.setColor(e[8], Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(e[0], e[1], e[2], e[3]);
            // End of a game (padel, tennis) or a set.
            var mk = e[9];
            if (mk > 0) {
                dc.setColor(mk == 2 ? C_SOFT : C_CHROME, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(e[6], markTop, e[6], S(mid - amp + (mk == 2 ? 10 : 5)));
                dc.drawLine(e[6], markBot, e[6], S(mid + amp - (mk == 2 ? 10 : 5)));
            }
            dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(pen3);
            dc.drawLine(e[4], e[5], e[6], e[7]);
            dc.setPenWidth(pen1);
            last = e[10];
        }
        if (shown > 0) {
            // The latest point breathes.
            var spx = pix[shown - 1][6];
            var spy = pix[shown - 1][7];
            var lc = last > 0 ? C_US : (last < 0 ? C_THEM : C_WHITE);
            var k = on ? 0.5 + 0.5 * Math.sin(now / 1000.0 * 2.0 * PI_F * 0.7) : 0.5;
            dc.setColor(mix(lc, C_BG, (0.5 + 0.3 * k).toFloat()), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(spx, spy, S(9 + 4 * k));
            dc.setColor(lc, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(spx, spy, S(6));
        }
    }

    // Share of points won: the bar grows from the middle.
    var total = m.wa + m.wb;
    var pct = total > 0 ? (m.wa * 100 + total / 2) / total : 50;
    var grow = on ? easeOut(seg(since, 300, 1100)) : 1.0;
    var bw = 240;
    var bx = SX - bw / 2;
    dc.setColor(total > 0 ? C_THEM : C_TRACK, Graphics.COLOR_TRANSPARENT);
    fRound(dc, bx, 322, bw, 10, 5);
    if (total > 0 && pct > 0) {
        var uw = toN(bw * pct / 100.0 * grow + bw / 2.0 * (1.0 - grow));
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        fRound(dc, bx, 322, uw > 10 ? uw : 10, 10, 5);
    }
    dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
    var line = Lang.format(str(Rez.Strings.Percent), [pct]) + " " + str(Rez.Strings.PointsWon) + " · " + m.wa + "–" + m.wb;
    var ft = gWonFit;
    if (ft == null || !line.equals(ft[2])) {
        // Made once per score: measuring on every frame is slow.
        ft = fitText(dc, line, Graphics.FONT_XTINY, S(rowWidth(356, 36)), 14);
        ft = [ft[0], ft[1], line];
        gWonFit = ft;
    }
    dText(dc, SX, 356, ft[0] as Graphics.FontType, ft[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
}

// Momentum page cache: the timeline it was made from, and per point (real pixels)
// [column x, y, w, h, line x0, y0, x1, y1, column color, mark (0 none, 1 game, 2 set), lead].
var gMomTl as Array? = null;
var gMomGames as Boolean = false;
var gMomPix as Array<Array<Number> > = [] as Array<Array<Number> >;

// The last 80 points at most, as drawn by drawMomentum.
function momentumPix(tl as Array<Array<Number> >, games as Boolean, left as Number, right as Number,
        mid as Number, amp as Number) as Array<Array<Number> > {
    var n = tl.size();
    var from = n > 80 ? n - 80 : 0;
    var lead = 0;
    for (var i = 0; i < from; i++) {
        lead += tl[i][0] == US ? 1 : -1;
    }
    var leads = [] as Array<Number>;
    var peak = 3;
    var l = lead;
    for (var i = from; i < n; i++) {
        l += tl[i][0] == US ? 1 : -1;
        leads.add(l);
        var al = l < 0 ? -l : l;
        if (al > peak) {
            peak = al;
        }
    }
    var cnt = leads.size();
    var out = [] as Array<Array<Number> >;
    var step = (right - left).toFloat() / cnt;
    // A lead for US goes down (US is at the bottom), a lead for THEM goes up.
    var py = mid + lead * amp / peak;
    var px = left.toFloat();
    for (var i = 0; i < cnt; i++) {
        var x = left + step * (i + 1);
        var y = mid + leads[i] * amp / peak;
        var ev = tl[from + i][1];
        var col = leads[i] > 0 ? C_US : (leads[i] < 0 ? C_THEM : C_CHROME);
        var top = y < mid ? y : mid;
        var hh = (y - mid).abs();
        var mk = (games && ev >= EV_GAME) || ev >= EV_SET ? (ev >= EV_SET ? 2 : 1) : 0;
        // Column edges are scaled one by one, so the columns touch on 390 and 416 px screens (no stripes).
        var c0 = S(px);
        var cw = S(x) - c0;
        out.add([c0, S(top), cw > 1 ? cw : 1, S(hh > 0 ? hh : 1),
            S(px), S(py), S(x), S(y), mix(col, C_BG, 0.72), mk, leads[i]]);
        px = x;
        py = y;
    }
    return out;
}

// The fitted line of the momentum page: [font, text, full text].
var gWonFit as Array? = null;

// Longest run of points in a row: [us, them].
function longestRuns(tl as Array<Array<Number> >) as Array<Number> {
    var best = [0, 0];
    var cur = 0;
    var who = -1;
    for (var i = 0; i < tl.size(); i++) {
        var s = tl[i][0];
        cur = s == who ? cur + 1 : 1;
        who = s;
        if (cur > best[s]) {
            best[s] = cur;
        }
    }
    return best;
}

// Padel and tennis breaks: games won by the side that did not serve. [us, them].
// A tiebreak is not a service game, so it never counts as a break.
function breaks(tl as Array<Array<Number> >) as Array<Number> {
    var out = [0, 0];
    for (var i = 0; i < tl.size(); i++) {
        var e = tl[i];
        if (e[1] >= EV_GAME && e[0] != e[2] && e[3] == 0) {
            out[e[0]] += 1;
        }
    }
    return out;
}
