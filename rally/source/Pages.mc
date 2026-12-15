import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Extra pages of the score screen: Court (who serves, from where, to which box) and Momentum.
// Us at the bottom (near side), them at the top: the same as the score rows and the buttons.

const PAGE_IN_MS = 900;        // entry animation of a page
const SERVE_LOOP_MS = 2800;    // one serve on the Court page, then again

// ---- court page ----

class CourtPage {
    hidden var _sport as Number;
    hidden var _w as Number;
    hidden const TOP = 89;
    hidden const BOT = 365;
    hidden const NET = 227;

    function initialize(sport as Number) {
        _sport = sport;
        _w = sport == SPORT_BADMINTON ? 132 : 144;
    }

    // Distance from the net to the service line (padel, badminton) or attack line (volleyball), in px.
    hidden function svc() as Number {
        if (_sport == SPORT_BADMINTON) {
            return 43;
        }
        return _sport == SPORT_VOLLEY ? 48 : 100;
    }

    hidden function floorColor() as Number {
        if (_sport == SPORT_BADMINTON) {
            return 0x1D5A3E;
        }
        return _sport == SPORT_VOLLEY ? 0x6E5630 : 0x1D3E78;
    }

    // g: 1 = hidden, 0 = full color.
    hidden function lines(dc as Graphics.Dc, g as Float) as Void {
        var x0 = SX - _w / 2;
        var x1 = SX + _w / 2;
        var s = svc();
        dc.setColor(fade(C_WHITE, 0.15 + 0.85 * g), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRectangle(x0, TOP, _w, BOT - TOP);
        dc.drawLine(x0, NET - s, x1, NET - s);
        dc.drawLine(x0, NET + s, x1, NET + s);
        if (_sport == SPORT_PADEL) {
            dc.drawLine(SX, NET - s, SX, NET + s);
        } else if (_sport == SPORT_BADMINTON) {
            // Center lines from the short service lines to the back, doubles long service lines, singles side lines.
            dc.drawLine(SX, TOP, SX, NET - s);
            dc.drawLine(SX, NET + s, SX, BOT);
            dc.drawLine(x0, TOP + 16, x1, TOP + 16);
            dc.drawLine(x0, BOT - 16, x1, BOT - 16);
            dc.setPenWidth(1);
            dc.drawLine(x0 + 10, TOP, x0 + 10, BOT);
            dc.drawLine(x1 - 10, TOP, x1 - 10, BOT);
        }
        dc.setPenWidth(1);
    }

    // Padel: back glass and side glass, wire mesh in the middle of the sides.
    hidden function walls(dc as Graphics.Dc, g as Float) as Void {
        if (_sport != SPORT_PADEL) {
            return;
        }
        var x0 = SX - _w / 2 - 6;
        var x1 = SX + _w / 2 + 6;
        var glass = fade(0x8FB8D8, 0.2 + 0.8 * g);
        dc.setColor(glass, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawLine(x0, TOP - 6, x1, TOP - 6);
        dc.drawLine(x0, BOT + 6, x1, BOT + 6);
        dc.drawLine(x0, TOP - 6, x0, TOP + 58);
        dc.drawLine(x1, TOP - 6, x1, TOP + 58);
        dc.drawLine(x0, BOT + 6, x0, BOT - 58);
        dc.drawLine(x1, BOT + 6, x1, BOT - 58);
        dc.setPenWidth(1);
        dc.setColor(fade(C_CHROME, 0.2 + 0.8 * g), Graphics.COLOR_TRANSPARENT);
        for (var y = TOP + 66; y < BOT - 62; y += 8) {
            dc.drawLine(x0, y, x0, y + 3);
            dc.drawLine(x1, y, x1, y + 3);
        }
    }

    hidden function net(dc as Graphics.Dc, g as Float) as Void {
        var x0 = SX - _w / 2 - 12;
        var x1 = SX + _w / 2 + 12;
        dc.setColor(fade(0x000000, 0.5 + 0.5 * g), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x0, NET + 2, x1 - x0, 4);
        dc.setColor(fade(C_WHITE, g), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawLine(x0, NET, x1, NET);
        dc.setPenWidth(1);
        dc.setColor(fade(C_SOFT, g), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x0, NET, 5);
        dc.fillCircle(x1, NET, 5);
    }

    // A player from above: soft shadow, body in the side color, a white ring, the racket toward the net.
    hidden function player(dc as Graphics.Dc, x as Numeric, y as Numeric, side as Number, s as Float, glow as Float) as Void {
        if (s <= 0.0) {
            return;
        }
        var col = side == US ? C_US : C_THEM;
        var r = 11 * s;
        if (glow > 0.0) {
            // Halo of the server: breathes slowly.
            dc.setColor(mix(col, C_BG, 0.55 + 0.25 * (1.0 - glow)), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(toN(x), toN(y), toN(r + 6 + 6 * glow));
        }
        if (_sport != SPORT_VOLLEY) {
            var phi = side == US ? -0.95 : 0.95;
            var hx = x + 21 * s * Math.cos(phi);
            var hy = y + 21 * s * Math.sin(phi);
            drawRacket(dc, _sport, hx, hy, (0.42 * s).toFloat(), (phi + PI_F / 2).toFloat(), C_SOFT);
        }
        dc.setColor(0x000000, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(toN(x), toN(y + r * 0.9), toN(r), toN(r * 0.4));
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(toN(x), toN(y), toN(r));
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(toN(x), toN(y), toN(r));
        dc.setPenWidth(1);
    }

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
        var srvBottom = server == US;
        var cs = m.serveSide();
        var right = !cs.equals("L");
        // Screen x side of the server: our right is the screen right, their right is the screen left.
        var sgn = (right ? 1 : -1) * (srvBottom ? 1 : -1);
        var toward = srvBottom ? -1 : 1;    // from the server toward the net and the other half

        // Floor: the server's half a little brighter.
        var floor = floorColor();
        dc.setColor(fade(floor, 0.3 + 0.7 * gIn), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x0, TOP, _w, BOT - TOP);
        if (live) {
            dc.setColor(fade(mix(floor, C_WHITE, 0.07), 0.3 + 0.7 * gIn), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x0, srvBottom ? NET : TOP, _w, (BOT - TOP) / 2);
        }

        // Target box of the serve: diagonal, in the other half. It fades in, then breathes.
        var bx0 = x0;
        var bx1 = x1;
        var by0 = TOP;
        var by1 = NET;
        if (live) {
            if (_sport != SPORT_VOLLEY) {
                if (sgn > 0) {
                    bx1 = SX;
                } else {
                    bx0 = SX;
                }
            }
            if (_sport == SPORT_PADEL) {
                by0 = srvBottom ? NET - s : NET;
                by1 = srvBottom ? NET : NET + s;
            } else if (_sport == SPORT_BADMINTON) {
                by0 = srvBottom ? TOP + 16 : NET + s;
                by1 = srvBottom ? NET - s : BOT - 16;
            } else {
                by0 = srvBottom ? TOP : NET;
                by1 = srvBottom ? NET : BOT;
            }
            var sc = server == US ? C_US : C_THEM;
            var bIn = on ? easeOut(seg(since, 350, 900)) : 1.0;
            var breath = on ? 0.5 + 0.5 * Math.sin(now / 1000.0 * 2.0 * PI_F * 0.45) : 0.5;
            if (bIn > 0.0) {
                dc.setColor(mix(floor, sc, ((0.22 + 0.16 * breath) * bIn).toFloat()), Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(bx0 + 2, by0 + 2, bx1 - bx0 - 3, by1 - by0 - 3);
                dc.setColor(mix(floor, sc, bIn), Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(3);
                dc.drawRectangle(bx0 + 1, by0 + 1, bx1 - bx0 - 1, by1 - by0 - 1);
                dc.setPenWidth(1);
            }
        }

        lines(dc, gIn);
        walls(dc, gIn);

        // Players: server, receiver, and in padel both partners. They pop in one after the other.
        var srvX = SX + sgn * _w / 4;
        var srvY = NET - toward * (s + 16);
        if (_sport == SPORT_BADMINTON) {
            srvY = NET - toward * (s + 20);
        } else if (_sport == SPORT_VOLLEY) {
            srvX = SX + sgn * (_w / 2 - 14);
            srvY = srvBottom ? BOT + 12 : TOP - 12;
        }
        var rcvX = SX - sgn * _w / 4;
        var rcvY = NET + toward * (s + 30);
        if (_sport == SPORT_BADMINTON) {
            rcvY = NET + toward * (s + 40);
        } else if (_sport == SPORT_VOLLEY) {
            rcvY = NET + toward * 90;
        }
        var receiver = 1 - server;
        if (live) {
            var breathS = on ? 0.5 + 0.5 * Math.sin(now / 1000.0 * 2.0 * PI_F * 0.6) : 0.5;
            if (_sport == SPORT_PADEL) {
                player(dc, SX - sgn * _w / 4, NET - toward * 42, server, pop(since, 3, on), 0.0);
                player(dc, SX + sgn * _w / 4, NET + toward * (s - 10), receiver, pop(since, 2, on), 0.0);
            }
            player(dc, rcvX, rcvY, receiver, pop(since, 1, on), 0.0);
            player(dc, srvX, srvY, server, pop(since, 0, on), breathS.toFloat());
            serveBall(dc, now, since, on, srvX, srvY, toward, (bx0 + bx1) / 2, by0 + (by1 - by0) / 2, rcvX, rcvY, server);
        }
        net(dc, gIn);

        // Names at the left of each half, the points at the right.
        var fk = gIn;
        dc.setColor(fade(C_THEM, fk), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 - 20, NET - 62, Graphics.FONT_XTINY, str(Rez.Strings.Them), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(x1 + 22, NET - 62, scoreFont, m.pointLabel(THEM), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(fade(C_US, fk), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 - 20, NET + 62, Graphics.FONT_XTINY, str(Rez.Strings.Us), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(x1 + 22, NET + 62, scoreFont, m.pointLabel(US), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // Title and the serve in words.
        dc.setColor(fade(sportColor(_sport), fk), Graphics.COLOR_TRANSPARENT);
        dc.drawText(SX, 50, Graphics.FONT_XTINY, str(Rez.Strings.CourtUp), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var text = str(Rez.Strings.MatchOver);
        var tc = C_SOFT;
        if (live) {
            tc = server == US ? C_US : C_THEM;
            text = str(Rez.Strings.ServeNext) + " " + str(server == US ? Rez.Strings.Us : Rez.Strings.Them);
            if (cs.length() > 0) {
                text += " · " + str(right ? Rez.Strings.SideRight : Rez.Strings.SideLeft);
            }
            if (m.isPadel() && m.isDecidingPoint()) {
                // Golden point: the receivers choose the side.
                text = str(Rez.Strings.ReceiverPicks);
                tc = C_GOLD;
            }
        }
        dc.setColor(fade(tc, fk), Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 408, Graphics.FONT_XTINY, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 250);
    }

    // Scale of player i when the page opens (easeBack pop, one after the other).
    hidden function pop(since as Number, i as Number, on as Boolean) as Float {
        if (!on) {
            return 1.0;
        }
        var k = seg(since, 250 + i * 110, 650 + i * 110);
        return k <= 0.0 ? 0.0 : easeBack(k);
    }

    // The serve, again and again: toss or bounce, an arc over the net, a ring in the box, on to the receiver.
    hidden function serveBall(dc as Graphics.Dc, now as Number, since as Number, on as Boolean,
            sx as Numeric, sy as Numeric, toward as Number, lx as Numeric, ly as Numeric,
            rx as Numeric, ry as Numeric, server as Number) as Void {
        var col = server == US ? C_US : C_THEM;
        // Dotted path of the serve.
        var pathIn = on ? easeOut(seg(since, 600, 1000)) : 1.0;
        if (pathIn > 0.0) {
            dc.setColor(mix(C_BG, C_SOFT, 0.55 * pathIn), Graphics.COLOR_TRANSPARENT);
            for (var i = 1; i < 12; i++) {
                var u = i / 12.0;
                var q = arc(sx, sy, lx, ly, u, 34);
                dc.fillCircle(toN(q[0]), toN(q[1]), 2);
            }
        }
        if (!on || since < PAGE_IN_MS) {
            return;
        }
        var p = ((since - PAGE_IN_MS) % SERVE_LOOP_MS) / SERVE_LOOP_MS.toFloat();
        var bx = sx;
        var by = sy;
        var hgt = 0.0;
        var show = true;
        var hand = sx + 10;
        if (p < 0.14) {
            // Padel: the ball bounces once at the server's feet. Others: a short toss.
            var k = p / 0.14;
            bx = hand;
            by = sy + toward * 4;
            hgt = _sport == SPORT_PADEL ? (1.0 - absF(2.0 * k - 1.0)) * 0.5 : 0.6 * Math.sin(PI_F * k);
        } else if (p < 0.5) {
            var k = easeInOut((p - 0.14) / 0.36);
            var q = arc(hand, sy + toward * 4, lx, ly, k, 34);
            bx = q[0];
            by = q[1];
            hgt = 0.25 + Math.sin(PI_F * k);
        } else if (p < 0.78) {
            var k = (p - 0.5) / 0.28;
            bx = lx + (rx - lx) * k;
            by = ly + (ry - ly) * k;
            hgt = 0.5 * Math.sin(PI_F * k);
        } else {
            show = false;
        }
        // Ring where the ball lands in the box.
        var land = seg(p, 0.5, 0.8);
        if (land > 0.0 && land < 1.0) {
            dc.setColor(mix(col, C_BG, land), Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(3);
            dc.drawCircle(toN(lx), toN(ly), toN(6 + 26 * easeOut(land)));
            dc.setPenWidth(1);
        }
        if (show) {
            dc.setColor(0x000000, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(toN(bx), toN(by + 3), 6, 3);
            drawBall(dc, _sport, bx, by - 14 * hgt, 6 + 2 * hgt, (p * 20.0).toFloat(), (toward < 0 ? -PI_F / 2 : PI_F / 2).toFloat());
        }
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
}

// ---- momentum page ----

// Lead after every point (us minus them) as a line, the area in the leading side's color.
// Thin marks where a game (padel) or a set ended. The line draws from left to right when the page opens.
function drawMomentum(dc as Graphics.Dc, g as Game, tl as Array<Array<Number> >, now as Number, enterAt as Number) as Void {
    var m = g.match;
    var on = animEnabled();
    var since = now - enterAt;
    var accent = sportColor(g.sport);
    dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
    dc.drawText(SX, 64, Graphics.FONT_XTINY, str(Rez.Strings.MomentumUp), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

    var left = 70;
    var right = 384;
    var mid = 206;
    var amp = 74;
    dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
    dc.drawText(left, mid - amp - 14, Graphics.FONT_XTINY, str(Rez.Strings.Us), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
    dc.drawText(left, mid + amp + 14, Graphics.FONT_XTINY, str(Rez.Strings.Them), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    dc.setColor(C_TRACK, Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(2);
    dc.drawLine(left, mid, right, mid);
    dc.setPenWidth(1);

    var n = tl.size();
    if (n == 0) {
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(SX, mid - 24, Graphics.FONT_XTINY, str(Rez.Strings.NoPointsYet), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    } else {
        // The last 80 points at most.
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
        var step = (right - left).toFloat() / cnt;
        var shown = on ? toN(cnt * easeOut(seg(since, 150, 1300))) : cnt;
        var py = mid - lead * amp / peak;
        var px = left.toFloat();
        for (var i = 0; i < shown; i++) {
            var x = left + step * (i + 1);
            var y = mid - leads[i] * amp / peak;
            var ev = tl[from + i][1];
            var col = leads[i] > 0 ? C_US : (leads[i] < 0 ? C_THEM : C_CHROME);
            // Area: a column down to the zero line.
            dc.setColor(mix(col, C_BG, 0.72), Graphics.COLOR_TRANSPARENT);
            var top = y < mid ? y : mid;
            var hh = (y - mid).abs();
            dc.fillRectangle(toN(px + 1), toN(top), toN(x - px + 0.5) > 1 ? toN(x - px + 0.5) : 1, hh > 0 ? hh : 1);
            // End of a game (padel) or a set.
            if ((g.match.isPadel() && ev >= EV_GAME) || ev >= EV_SET) {
                dc.setColor(ev >= EV_SET ? C_SOFT : C_CHROME, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(toN(x), mid - amp, toN(x), mid - amp + (ev >= EV_SET ? 10 : 5));
                dc.drawLine(toN(x), mid + amp, toN(x), mid + amp - (ev >= EV_SET ? 10 : 5));
            }
            dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(3);
            dc.drawLine(toN(px), toN(py), toN(x), toN(y));
            dc.setPenWidth(1);
            px = x;
            py = y;
        }
        if (shown > 0) {
            // The latest point breathes.
            var last = leads[shown - 1];
            var lc = last > 0 ? C_US : (last < 0 ? C_THEM : C_WHITE);
            var k = on ? 0.5 + 0.5 * Math.sin(now / 1000.0 * 2.0 * PI_F * 0.7) : 0.5;
            dc.setColor(mix(lc, C_BG, (0.5 + 0.3 * k).toFloat()), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(toN(px), toN(py), toN(9 + 4 * k));
            dc.setColor(lc, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(toN(px), toN(py), 6);
        }
    }

    // Share of points won: the bar grows from the middle.
    var total = m.wa + m.wb;
    var pct = total > 0 ? (m.wa * 100 + total / 2) / total : 50;
    var grow = on ? easeOut(seg(since, 300, 1100)) : 1.0;
    var bw = 240;
    var bx = SX - bw / 2;
    dc.setColor(total > 0 ? C_THEM : C_TRACK, Graphics.COLOR_TRANSPARENT);
    dc.fillRoundedRectangle(bx, 322, bw, 10, 5);
    if (total > 0 && pct > 0) {
        var uw = toN(bw * pct / 100.0 * grow + bw / 2.0 * (1.0 - grow));
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(bx, 322, uw > 10 ? uw : 10, 10, 5);
    }
    dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
    dc.drawText(SX, 356, Graphics.FONT_XTINY, "%" + pct + " " + str(Rez.Strings.PointsWon) + " · " + m.wa + "–" + m.wb,
        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
}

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

// Padel breaks: games won by the side that did not serve. [us, them].
function breaks(tl as Array<Array<Number> >) as Array<Number> {
    var out = [0, 0];
    for (var i = 0; i < tl.size(); i++) {
        var e = tl[i];
        if (e[1] >= EV_GAME && e[0] != e[2]) {
            out[e[0]] += 1;
        }
    }
    return out;
}
