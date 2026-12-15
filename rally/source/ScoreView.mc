import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Colors for AMOLED: black background (pixels off), one bright color per side.
// US blue and THEM orange are the Okabe-Ito pair: safe for red-green and blue-yellow color blindness.
// Each side also has a place (top / bottom, next to its button) and a label, so color is never the only cue.
const C_BG = 0x000000;
const C_WHITE = 0xFFFFFF;
const C_US = 0x56B4E9;
const C_THEM = 0xE69F00;
const C_SOFT = 0xC8CDD4;
const C_GRAY = 0x8A919C;
const C_CHROME = 0x5A606A;
const C_LINE = 0x262A31;
const C_TRACK = 0x30343B;
const C_CARD = 0x111317;
const C_CARD2 = 0x1B1E23;
const C_INK = 0x000000;
const C_HEART = 0xFF5A5F;
const C_WARN = 0xFF6B6B;

const POP_MS = 320;
const PAGES = 3;
const PAGE_BACK_MS = 10000;   // other pages go back to the Score page after this time

// Button angles on the fr965 bezel (0 = 3 o'clock, counter-clockwise).
const ANG_UP = 180;
const ANG_DOWN = 220;
const ANG_BACK = 320;
const ANG_START = 32;

class ScoreView extends WatchUi.View {
    hidden var _game as Game;
    hidden var _page as Number = 0;
    hidden var _pageAt as Number = 0;
    hidden var _tick as Timer.Timer?;
    hidden var _anim as Timer.Timer?;
    hidden var _animOn as Boolean = false;
    hidden var _fonts as Dictionary<Number, Graphics.VectorFont or Graphics.FontDefinition> =
        {} as Dictionary<Number, Graphics.VectorFont or Graphics.FontDefinition>;
    hidden var _upper as Array<String>;

    function initialize(game as Game) {
        View.initialize();
        _game = game;
        _upper = [str(Rez.Strings.PadelUp), str(Rez.Strings.BadmintonUp), str(Rez.Strings.VolleyballUp)];
    }

    function onShow() as Void {
        dbg("ScoreView.onShow");
        try {
            if (_tick == null) {
                _tick = new Timer.Timer();
            }
            (_tick as Timer.Timer).start(method(:onTick), 1000, true);
        } catch (e) {
            dbg("tick start failed");
        }
    }

    function onHide() as Void {
        dbg("ScoreView.onHide");
        try {
            if (_tick != null) {
                (_tick as Timer.Timer).stop();
            }
            if (_anim != null) {
                (_anim as Timer.Timer).stop();
            }
        } catch (e) {
            dbg("timer stop failed");
        }
        _animOn = false;
    }

    hidden var _ticks as Number = 0;

    function onTick() as Void {
        _ticks += 1;
        if (_ticks % 30 == 0) {
            dbg("alive tick " + _ticks);
        }
        if (_page != 0 && System.getTimer() - _pageAt > PAGE_BACK_MS) {
            _page = 0;
        }
        WatchUi.requestUpdate();
    }

    function onAnim() as Void {
        _animOn = false;
        WatchUi.requestUpdate();
    }

    // Any button: back to the Score page.
    function wake() as Void {
        _page = 0;
    }

    // Called by the delegate after every score change.
    function changed() as Void {
        _page = 0;
        WatchUi.requestUpdate();
    }

    function movePage(step as Number) as Void {
        _page = (_page + step + PAGES) % PAGES;
        _pageAt = System.getTimer();
        WatchUi.requestUpdate();
    }

    // ---- drawing ----

    function onUpdate(dc as Graphics.Dc) as Void {
        try {
            draw(dc);
        } catch (e) {
            // Never leave a broken screen: show the plain score.
            dbg("onUpdate failed");
            try {
                dc.setColor(C_WHITE, C_BG);
                dc.clear();
                var m = _game.match;
                dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_LARGE,
                    m.pointLabel(US) + " - " + m.pointLabel(THEM), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            } catch (e2) {
                dbg("fallback draw failed");
            }
        }
    }

    hidden function draw(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var accent = sportColor(_game.sport);
        var now = System.getTimer();
        if (_page == 0) {
            if (_game.match.over != 0) {
                drawResult(dc, accent);
            } else if (_game.overlayEv != 0 && now < _game.overlayUntil) {
                drawOverlay(dc);
            } else {
                drawScore(dc, accent);
            }
        } else if (_page == 1) {
            drawMatch(dc, accent);
        } else {
            drawStats(dc, accent);
        }
        drawDots(dc);
        scheduleAnim(now);
    }

    hidden function scheduleAnim(now as Number) as Void {
        var busy = (_game.popSide >= 0 && now - _game.popAt < POP_MS);
        // Toast and overlay end on time, not only at the next 1 s tick.
        var wait = 50;
        if (!busy) {
            var ends = [] as Array<Number>;
            if (_game.toastText != null && now < _game.toastUntil) {
                ends.add(_game.toastUntil - now);
            }
            if (_game.overlayEv != 0 && now < _game.overlayUntil) {
                ends.add(_game.overlayUntil - now);
            }
            if (ends.size() == 0) {
                return;
            }
            wait = ends[0];
            if (ends.size() > 1 && ends[1] < wait) {
                wait = ends[1];
            }
            wait += 20;
            if (wait > 1000) {
                // The 1 s tick will redraw before.
                return;
            }
        }
        if (_animOn) {
            return;
        }
        try {
            if (_anim == null) {
                _anim = new Timer.Timer();
            }
            (_anim as Timer.Timer).start(method(:onAnim), wait, false);
            _animOn = true;
        } catch (e) {
            dbg("anim start failed");
        }
    }

    // ---- score page ----

    hidden function drawScore(dc as Graphics.Dc, accent as Number) as Void {
        var m = _game.match;
        var cx = dc.getWidth() / 2;
        var now = System.getTimer();

        drawHints(dc, true);

        // Header: sport, match number in this session, set.
        // From the 2nd match on, the match number takes the place of the sport name (the line is short here).
        var head = _game.results.size() > 0 ? str(Rez.Strings.MatchShort) + _game.matchNumber() : _upper[_game.sport];
        var setName = _game.sport == SPORT_BADMINTON ? Rez.Strings.GameUp : Rez.Strings.SetUp;
        head += " · " + str(setName) + " " + m.setNumber();
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 54, Graphics.FONT_XTINY, head, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Second line: tiebreak rule, or finished sets, or the clock.
        if (m.isTiebreak()) {
            var tb = m.isSuperTiebreak() ? Rez.Strings.SuperTiebreak : Rez.Strings.Tiebreak;
            dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, 86, Graphics.FONT_XTINY, str(tb), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            var hist = m.scoreText();
            dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, 84, Graphics.FONT_TINY, hist.length() > 0 ? hist : clockText(),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Toast, else the banner (match point, set point, deuce ...).
        if (_game.toastText != null && now < _game.toastUntil) {
            pill(dc, cx, 130, _game.toastText as String, _game.toastColor, false);
        } else {
            var bn = _game.banner();
            if (bn != null) {
                pill(dc, cx, 130, bn[0] as String, bn[1] as Number, bn[2] as Boolean);
            }
        }

        // Two rows in the same order as the buttons: UP = us (top), DOWN = them (bottom).
        var base = 116;
        var sizeA = base;
        var sizeB = base;
        var colA = C_US;
        var colB = C_THEM;
        var t = now - _game.popAt;
        if (_game.popSide >= 0 && t < POP_MS) {
            var k = 1.0 - t.toFloat() / POP_MS;
            // Steps of 8 px, so only a few font sizes are created.
            var grow = ((base * 0.22 * k * k) / 8).toNumber() * 8;
            if (_game.popSide == US) {
                sizeA += grow;
                colA = C_WHITE;
            } else {
                sizeB += grow;
                colB = C_WHITE;
            }
        }
        drawRow(dc, cx, 200, US, sizeA, colA);
        drawRow(dc, cx, 322, THEM, sizeB, colB);

        // Divider with the name of the small column.
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cx - 150, 260, 236, 3, 1);
        var colName = m.isPadel() ? Rez.Strings.GamesSmall : (_game.sport == SPORT_BADMINTON ? Rez.Strings.GamesSmall : Rez.Strings.SetsSmall);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 128, 261, Graphics.FONT_XTINY, str(colName), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Heart rate and activity time.
        drawFooter(dc, cx, 404, m.isTiebreak() || m.scoreText().length() > 0);
    }

    // One score row: label and serve at the left, big points, games (padel) or sets at the right.
    hidden function drawRow(dc as Graphics.Dc, cx as Number, y as Number, side as Number,
            size as Number, color as Number) as Void {
        var m = _game.match;
        var sideColor = side == US ? C_US : C_THEM;
        var lx = cx - 116;
        dc.setColor(sideColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(lx, y - 20, Graphics.FONT_XTINY, str(side == US ? Rez.Strings.Us : Rez.Strings.Them),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (m.serve == side && m.over == 0) {
            var courtSide = m.serveSide();
            var dx = courtSide.length() > 0 ? -12 : 0;
            dc.fillCircle(lx + dx, y + 18, 8);
            if (courtSide.length() > 0) {
                dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawText(lx + 14, y + 18, Graphics.FONT_XTINY, courtSide, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 8, y, numFont(size), m.pointLabel(side), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var small = m.isPadel() ? (side == US ? m.ga : m.gb) : (side == US ? m.sa : m.sb);
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 128, y, numFont(50), small.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Arcs on the bezel next to the real buttons, with a short word: what each button does now.
    // withText false: arcs only (the result screen says in words what START and BACK do).
    hidden function drawHints(dc as Graphics.Dc, withText as Boolean) as Void {
        var over = _game.match.over != 0;
        var back = _game.match.canUndo() ? Rez.Strings.HintUndo : Rez.Strings.HintMenu;
        if (!over) {
            hint(dc, ANG_UP, C_US, withText ? "+1" : "", Graphics.RADIAL_TEXT_DIRECTION_CLOCKWISE);
            hint(dc, ANG_DOWN, C_THEM, withText ? "+1" : "", Graphics.RADIAL_TEXT_DIRECTION_COUNTER_CLOCKWISE);
        }
        hint(dc, ANG_BACK, C_CHROME, withText ? str(back) : "", Graphics.RADIAL_TEXT_DIRECTION_COUNTER_CLOCKWISE);
        hint(dc, ANG_START, C_CHROME, withText ? str(Rez.Strings.HintMenu) : "", Graphics.RADIAL_TEXT_DIRECTION_CLOCKWISE);
    }

    hidden function hint(dc as Graphics.Dc, angle as Number, color as Number, text as String, dir as Graphics.RadialTextDirection) as Void {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var r = cx;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (dc has :drawArc) {
            dc.setPenWidth(8);
            dc.drawArc(cx, cy, r - 5, Graphics.ARC_COUNTER_CLOCKWISE, angle - 11, angle + 11);
            dc.setPenWidth(1);
        }
        if (text.length() > 0 && dc has :drawRadialText) {
            try {
                var f = numFont(22);
                if (f instanceof Graphics.VectorFont) {
                    dc.drawRadialText(cx, cy, f, text, Graphics.TEXT_JUSTIFY_CENTER, angle, r - 26, dir);
                }
            } catch (e) {
                dbg("radial text failed");
            }
        }
    }

    // ---- game / set won card (does not block input) ----

    hidden function drawOverlay(dc as Graphics.Dc) as Void {
        var g = _game;
        var m = g.match;
        var cx = dc.getWidth() / 2;
        var side = g.overlaySide;
        var color = side == US ? C_US : C_THEM;
        var who = str(side == US ? Rez.Strings.Us : Rez.Strings.Them);

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        // Inside the circle and away from the button arcs.
        dc.drawRoundedRectangle(cx - 165, 122, 330, 228, 36);
        dc.setPenWidth(1);

        var title = "";
        var x = 0;
        var y = 0;
        if (g.overlayEv == EV_SET) {
            var setName = g.sport == SPORT_BADMINTON ? Rez.Strings.GameUp : Rez.Strings.SetUp;
            title = str(setName) + " " + m.sets.size() + " · " + who;
            var last = m.sets[m.sets.size() - 1];
            x = last[0];
            y = last[1];
        } else {
            title = str(Rez.Strings.GameUp) + " · " + who;
            x = m.ga;
            y = m.gb;
        }
        dc.drawText(cx, 160, numFont(40), title, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - 26, 238, numFont(96), x.toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 238, numFont(60), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 26, 238, numFont(96), y.toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        if (g.overlayEnds) {
            pill(dc, cx, 316, str(Rez.Strings.ChangeEnds), C_WHITE, true);
        } else {
            var server = m.serve;
            dc.setColor(server == US ? C_US : C_THEM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, 316, Graphics.FONT_TINY,
                str(Rez.Strings.ServeNext) + " " + str(server == US ? Rez.Strings.Us : Rez.Strings.Them),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        drawFooter(dc, cx, 404, false);
    }

    // ---- match over ----

    hidden function drawResult(dc as Graphics.Dc, accent as Number) as Void {
        var g = _game;
        var m = g.match;
        var cx = dc.getWidth() / 2;
        var won = m.over == 1;
        drawHints(dc, false);

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 52, Graphics.FONT_XTINY, _upper[g.sport] + " · " + str(Rez.Strings.MatchShort) + g.matchNumber(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(won ? C_US : C_THEM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 104, numFont(50), str(won ? Rez.Strings.YouWon : Rez.Strings.YouLost),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var text = "";
        for (var i = 0; i < m.sets.size(); i++) {
            var s = m.sets[i];
            var one = s[0] + "-" + s[1];
            text += (i > 0 ? "  " : "") + (s[2] == SET_SUPER ? "[" + one + "]" : one);
        }
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 168, numFont(m.sets.size() > 3 ? 40 : 52), text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        drawBars(dc, cx, 246);

        // Matches of this session.
        var t = g.tally();
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 274, Graphics.FONT_XTINY, str(Rez.Strings.MatchesToday), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - 22, 314, numFont(52), t[0].toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 314, numFont(36), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 22, 314, numFont(52), t[1].toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        pill(dc, cx, 368, str(Rez.Strings.NextMatchHint), accent, true);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 410, Graphics.FONT_XTINY, str(Rez.Strings.UndoHint), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Who won each game (padel) or each of the last points (other sports).
    hidden function drawBars(dc as Graphics.Dc, cx as Number, bottom as Number) as Void {
        var w = _game.match.winners;
        var n = w.size();
        var first = n > 26 ? n - 26 : 0;
        var count = n - first;
        if (count == 0) {
            return;
        }
        var bw = 8;
        var gap = 4;
        var x = cx - (count * (bw + gap) - gap) / 2;
        for (var i = first; i < n; i++) {
            var mine = w[i] == US;
            var h = mine ? 26 : 12;
            dc.setColor(mine ? C_US : C_THEM, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, bottom - h, bw, h, 2);
            x += bw + gap;
        }
    }

    // ---- match page: sets of this match and matches of this session ----

    hidden function drawMatch(dc as Graphics.Dc, accent as Number) as Void {
        var g = _game;
        var m = g.match;
        var cx = dc.getWidth() / 2;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 64, Graphics.FONT_XTINY, str(Rez.Strings.MatchUp) + " " + g.matchNumber() + " · " + _upper[g.sport],
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var setName = str(g.sport == SPORT_BADMINTON ? Rez.Strings.GameWord : Rez.Strings.Set);
        var rows = [] as Array<Array>;
        for (var i = 0; i < m.sets.size(); i++) {
            rows.add([setName + " " + (i + 1), m.sets[i][0] + " – " + m.sets[i][1], false]);
        }
        if (m.over == 0) {
            var cur = m.isPadel() && !m.isSuperTiebreak() ? m.ga + " – " + m.gb : m.a + " – " + m.b;
            rows.add([setName + " " + m.setNumber() + " · " + str(Rez.Strings.Now), cur, true]);
        }
        if (rows.size() > 3) {
            rows = rows.slice(rows.size() - 3, null);
        }
        var y = 92;
        var left = cx - 140;
        for (var i = 0; i < rows.size(); i++) {
            var r = rows[i];
            var live = r[2] as Boolean;
            dc.setColor(live ? C_CARD2 : C_CARD, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(left, y, 280, 50, 16);
            dc.setColor(live ? accent : C_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(left + 20, y + 25, Graphics.FONT_XTINY, r[0] as String, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(left + 260, y + 25, numFont(34), r[1] as String, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            y += 58;
        }

        // Session: matches won and lost, and the last results.
        var t = g.tally();
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 284, Graphics.FONT_XTINY, str(Rez.Strings.MatchesToday), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - 22, 322, numFont(52), t[0].toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 322, numFont(36), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 22, 322, numFont(52), t[1].toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        var n = g.results.size();
        if (n > 0) {
            var r = g.results[n - 1];
            var res = r[0] as Number;
            dc.setColor(res == 1 ? C_US : (res == 2 ? C_THEM : C_GRAY), Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, 366, Graphics.FONT_XTINY, str(Rez.Strings.LastMatch) + " " + (r[1] as String),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // ---- stats page ----

    hidden function drawStats(dc as Graphics.Dc, accent as Number) as Void {
        var m = _game.match;
        var cx = dc.getWidth() / 2;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 82, Graphics.FONT_XTINY, str(Rez.Strings.StatsUp), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var info = Activity.getActivityInfo();
        var hr = "--";
        var kcal = "--";
        if (info != null) {
            if (info.currentHeartRate != null) {
                hr = (info.currentHeartRate as Number).toString();
            }
            if (info.calories != null) {
                kcal = (info.calories as Number).toString();
            }
        }
        var cells = [
            [hr, str(Rez.Strings.HeartRate), C_HEART],
            [clockText(), str(Rez.Strings.Time), C_WHITE],
            [kcal, str(Rez.Strings.Kcal), C_WHITE],
            [m.wa + "–" + m.wb, str(Rez.Strings.Points), C_SOFT]
        ];
        for (var i = 0; i < 4; i++) {
            var x = cx + (i % 2 == 0 ? -82 : 82);
            var y = i < 2 ? 150 : 240;
            dc.setColor(cells[i][2] as Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, numFont(44), cells[i][0] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y + 38, Graphics.FONT_XTINY, cells[i][1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Share of points won in this match: blue part = us, orange part = them.
        var total = m.wa + m.wb;
        var pct = total > 0 ? (m.wa * 100 + total / 2) / total : 50;
        var bw = 240;
        var bx = cx - bw / 2;
        dc.setColor(total > 0 ? C_THEM : C_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(bx, 322, bw, 10, 5);
        if (total > 0 && pct > 0) {
            dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(bx, 322, bw * pct / 100, 10, 5);
        }
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 356, Graphics.FONT_XTINY, "%" + pct + " " + str(Rez.Strings.PointsWon), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ---- small parts ----

    hidden function drawDots(dc as Graphics.Dc) as Void {
        var cx = dc.getWidth() / 2;
        var y = 438;
        var widths = 18 + 6 * 2 + 6 * 2;
        var x = cx - widths / 2;
        for (var i = 0; i < PAGES; i++) {
            var w = i == _page ? 18 : 6;
            dc.setColor(i == _page ? C_SOFT : C_TRACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, y - 3, w, 6, 3);
            x += w + 6;
        }
    }

    // Heart rate, and the activity time when the second header line does not show it.
    hidden function drawFooter(dc as Graphics.Dc, cx as Number, y as Number, withClock as Boolean) as Void {
        var info = Activity.getActivityInfo();
        var hr = "--";
        if (info != null && info.currentHeartRate != null) {
            hr = (info.currentHeartRate as Number).toString();
        }
        var text = hr;
        if (withClock) {
            text += "   " + clockText();
        }
        var tw = dc.getTextWidthInPixels(text, Graphics.FONT_TINY);
        var hx = cx - (tw + 26) / 2 + 9;
        var r = 5;
        dc.setColor(C_HEART, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(hx - r + 1, y - 3, r);
        dc.fillCircle(hx + r - 1, y - 3, r);
        dc.fillPolygon([[hx - 2 * r + 1, y - 1], [hx + 2 * r - 1, y - 1], [hx, y + 2 * r]]);
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(hx + 17, y, Graphics.FONT_TINY, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Filled pill: color background, black text. Outline pill: color border and text.
    hidden function pill(dc as Graphics.Dc, cx as Number, y as Number, text as String, color as Number, filled as Boolean) as Void {
        // At most 300 px wide: the MENU hint of the START button is just right of it.
        var font = numFont(30);
        var w = dc.getTextWidthInPixels(text, font) + 36;
        if (w > 300) {
            font = numFont(24);
            w = dc.getTextWidthInPixels(text, font) + 30;
        }
        if (w > 300) {
            w = 300;
        }
        var h = 46;
        if (filled) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx - w / 2, y - h / 2, w, h, h / 2);
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        } else {
            dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx - w / 2, y - h / 2, w, h, h / 2);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawRoundedRectangle(cx - w / 2, y - h / 2, w, h, h / 2);
            dc.setPenWidth(1);
        }
        dc.drawText(cx, y, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function clockText() as String {
        var info = Activity.getActivityInfo();
        var ms = 0;
        if (info != null && info.timerTime != null) {
            ms = info.timerTime as Number;
        }
        var s = ms / 1000;
        var h = s / 3600;
        var mm = (s / 60) % 60;
        var ss = s % 60;
        if (h > 0) {
            return h + ":" + mm.format("%02d") + ":" + ss.format("%02d");
        }
        return mm + ":" + ss.format("%02d");
    }

    // Bold condensed vector font of the given pixel size, cached.
    // Falls back to a built-in font on devices without vector fonts.
    hidden function numFont(size as Number) as Graphics.VectorFont or Graphics.FontDefinition {
        var f = _fonts.get(size);
        if (f != null) {
            return f;
        }
        var font = null;
        if (Graphics has :getVectorFont) {
            try {
                font = Graphics.getVectorFont({ :face => ["RobotoCondensedBold", "RobotoRegular"], :size => size });
            } catch (e) {
                font = null;
            }
        }
        if (font == null) {
            font = size >= 80 ? Graphics.FONT_NUMBER_THAI_HOT : (size >= 50 ? Graphics.FONT_NUMBER_MEDIUM : (size >= 30 ? Graphics.FONT_SMALL : Graphics.FONT_XTINY));
        }
        // Keep the cache small: the pop animation creates a few sizes.
        if (_fonts.size() > 24) {
            _fonts = {} as Dictionary<Number, Graphics.VectorFont or Graphics.FontDefinition>;
        }
        _fonts.put(size, font);
        return font;
    }
}
