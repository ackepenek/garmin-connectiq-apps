import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

const C_BG = 0x000000;
const C_WHITE = 0xFFFFFF;
const C_SOFT = 0xD5D9E0;
const C_THEM = 0xB7BDC7;
const C_GRAY = 0x9097A3;
const C_DIM = 0x4A505A;
const C_LINE = 0x22262C;
const C_TRACK = 0x33373F;
const C_CARD = 0x121418;
const C_CARD2 = 0x1C1F24;
const C_INK = 0x08090B;
const C_HEART = 0xFF5A5F;

const POP_MS = 350;
const PAGES = 3;

class ScoreView extends WatchUi.View {
    hidden var _game as Game;
    hidden var _page as Number = 0;
    hidden var _tick as Timer.Timer = new Timer.Timer();
    hidden var _anim as Timer.Timer = new Timer.Timer();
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
        _tick.start(method(:onTick), 1000, true);
    }

    function onHide() as Void {
        dbg("ScoreView.onHide");
        _tick.stop();
        _anim.stop();
        _animOn = false;
    }

    hidden var _ticks as Number = 0;

    function onTick() as Void {
        _ticks += 1;
        if (_ticks % 5 == 0) {
            dbg("alive tick " + _ticks);
        }
        WatchUi.requestUpdate();
    }

    function onAnim() as Void {
        _animOn = false;
        WatchUi.requestUpdate();
    }

    // Called by the delegate after every score change.
    function changed() as Void {
        if (_game.match.over != 0) {
            _page = 0;
        }
        WatchUi.requestUpdate();
    }

    function movePage(step as Number) as Void {
        _page = (_page + step + PAGES) % PAGES;
        WatchUi.requestUpdate();
    }

    // ---- drawing ----

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var accent = sportColor(_game.sport);
        if (_page == 0) {
            if (_game.match.over != 0) {
                drawResult(dc, accent);
            } else {
                drawScore(dc, accent);
            }
        } else if (_page == 1) {
            drawMatch(dc, accent);
        } else {
            drawStats(dc, accent);
        }
        drawDots(dc, accent);
        scheduleAnim();
    }

    hidden function scheduleAnim() as Void {
        var now = System.getTimer();
        var busy = (_game.popSide >= 0 && now - _game.popAt < POP_MS) ||
            (_game.toastId != null && now < _game.toastUntil);
        if (busy && !_animOn) {
            _animOn = true;
            _anim.start(method(:onAnim), 50, false);
        }
    }

    hidden function drawScore(dc as Graphics.Dc, accent as Number) as Void {
        var m = _game.match;
        var cx = dc.getWidth() / 2;
        var now = System.getTimer();

        // Header: sport and set, then the clock.
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 62, Graphics.FONT_XTINY, _upper[_game.sport] + " · " + str(Rez.Strings.SetUp) + " " + m.setNumber(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 94, Graphics.FONT_TINY, clockText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Serve dots.
        var lx = cx - 92;
        var rx = cx + 92;
        dc.setColor(m.serve == US ? accent : C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(lx, 152, 6);
        dc.setColor(m.serve == THEM ? C_THEM : C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(rx, 152, 6);

        // Big numbers with a short "pop" after a point.
        var base = 150;
        var sizeA = base;
        var sizeB = base;
        var colA = C_WHITE;
        var colB = C_THEM;
        var t = now - _game.popAt;
        if (_game.popSide >= 0 && t < POP_MS) {
            var k = 1.0 - t.toFloat() / POP_MS;
            // Steps of 8 px, so only a few font sizes are created.
            var grow = ((base * 0.25 * k * k) / 8).toNumber() * 8;
            if (_game.popSide == US) {
                sizeA += grow;
                colA = accent;
            } else {
                sizeB += grow;
                colB = C_WHITE;
            }
        }
        var y = 224;
        dc.setColor(colA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(lx, y, numFont(sizeA), m.pointLabel(US), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(colB, Graphics.COLOR_TRANSPARENT);
        dc.drawText(rx, y, numFont(sizeB), m.pointLabel(THEM), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cx - 1, y - 60, 3, 120, 1);

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(lx, 296, Graphics.FONT_XTINY, str(Rez.Strings.Us), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(rx, 296, Graphics.FONT_XTINY, str(Rez.Strings.Them), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Games and sets.
        var line = str(Rez.Strings.Set) + " " + m.sa + " – " + m.sb;
        if (m.isPadel()) {
            line = str(Rez.Strings.Games) + " " + m.ga + " – " + m.gb + "  ·  " + line;
        }
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 334, Graphics.FONT_XTINY, line, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Badge: golden point, set point, match point. Blinks slowly.
        var badge = _game.badge();
        if (badge != null && (now / 700) % 2 == 0) {
            pill(dc, cx, 372, str(badge), accent, C_INK);
        }

        // Heart rate.
        drawHeart(dc, cx, 408, C_HEART);

        // Toast on top of the header.
        if (_game.toastId != null && now < _game.toastUntil) {
            pill(dc, cx, 124, str(_game.toastId as ResourceId), C_CARD2, C_WHITE);
        }
    }

    hidden function drawResult(dc as Graphics.Dc, accent as Number) as Void {
        var m = _game.match;
        var cx = dc.getWidth() / 2;
        var won = m.over == 1;
        dc.setColor(won ? accent : C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 100, Graphics.FONT_SMALL, str(won ? Rez.Strings.YouWon : Rez.Strings.YouLost), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        var text = "";
        for (var i = 0; i < m.sets.size(); i++) {
            text += (i > 0 ? " · " : "") + m.sets[i][0] + "-" + m.sets[i][1];
        }
        dc.drawText(cx, 160, m.sets.size() > 3 ? Graphics.FONT_MEDIUM : Graphics.FONT_LARGE, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        drawBars(dc, cx, 262, accent);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        var info = Activity.getActivityInfo();
        var hr = "--";
        var kcal = "--";
        if (info != null) {
            if (info.averageHeartRate != null) {
                hr = (info.averageHeartRate as Number).toString();
            }
            if (info.calories != null) {
                kcal = (info.calories as Number).toString();
            }
        }
        dc.drawText(cx, 300, Graphics.FONT_XTINY, clockText() + "   " + hr + " bpm   " + kcal + " kcal", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        pill(dc, cx, 360, str(Rez.Strings.StartToSave), accent, C_INK);
    }

    // Who won each game (padel) or each of the last points (other sports).
    hidden function drawBars(dc as Graphics.Dc, cx as Number, bottom as Number, accent as Number) as Void {
        var w = _game.match.winners;
        var n = w.size();
        var first = n > 24 ? n - 24 : 0;
        var count = n - first;
        if (count == 0) {
            return;
        }
        var bw = 8;
        var gap = 4;
        var x = cx - (count * (bw + gap) - gap) / 2;
        for (var i = first; i < n; i++) {
            var mine = w[i] == US;
            var h = mine ? 30 + (i % 4) * 6 : 12 + (i % 3) * 5;
            dc.setColor(mine ? accent : C_TRACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, bottom - h, bw, h, 2);
            x += bw + gap;
        }
    }

    hidden function drawMatch(dc as Graphics.Dc, accent as Number) as Void {
        var m = _game.match;
        var cx = dc.getWidth() / 2;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 82, Graphics.FONT_XTINY, str(Rez.Strings.MatchUp) + " · " + _upper[_game.sport], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Last finished sets plus the current one; at most 3 rows.
        var rows = [] as Array<Array>;
        for (var i = 0; i < m.sets.size(); i++) {
            rows.add([str(Rez.Strings.Set) + " " + (i + 1), m.sets[i][0] + " – " + m.sets[i][1], false]);
        }
        if (m.over == 0) {
            var cur = m.isPadel() ? m.ga + " – " + m.gb : m.a + " – " + m.b;
            rows.add([str(Rez.Strings.Set) + " " + m.setNumber() + " · " + str(Rez.Strings.Now), cur, true]);
        }
        if (rows.size() > 3) {
            rows = rows.slice(rows.size() - 3, null);
        }
        var y = 112;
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

        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 300, Graphics.FONT_XTINY, str(Rez.Strings.SetsTotal), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - 46, 352, numFont(64), m.sa.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 352, numFont(34), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 46, 352, numFont(64), m.sb.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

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
            [m.wa + "–" + m.wb, str(Rez.Strings.Points), accent]
        ];
        for (var i = 0; i < 4; i++) {
            var x = cx + (i % 2 == 0 ? -82 : 82);
            var y = i < 2 ? 150 : 240;
            dc.setColor(cells[i][2] as Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, numFont(44), cells[i][0] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y + 38, Graphics.FONT_XTINY, cells[i][1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Share of points won.
        var total = m.wa + m.wb;
        var pct = total > 0 ? (m.wa * 100 + total / 2) / total : 50;
        var bw = 240;
        var bx = cx - bw / 2;
        dc.setColor(C_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(bx, 322, bw, 10, 5);
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        if (pct > 0) {
            dc.fillRoundedRectangle(bx, 322, bw * pct / 100, 10, 5);
        }
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 356, Graphics.FONT_XTINY, "%" + pct + " " + str(Rez.Strings.PointsWon), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function drawDots(dc as Graphics.Dc, accent as Number) as Void {
        var cx = dc.getWidth() / 2;
        var y = 434;
        var widths = 18 + 6 * 2 + 6 * 2;
        var x = cx - widths / 2;
        for (var i = 0; i < PAGES; i++) {
            var w = i == _page ? 18 : 6;
            dc.setColor(i == _page ? accent : C_TRACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, y - 3, w, 6, 3);
            x += w + 6;
        }
    }

    hidden function drawHeart(dc as Graphics.Dc, cx as Number, y as Number, color as Number) as Void {
        var info = Activity.getActivityInfo();
        var hr = "--";
        if (info != null && info.currentHeartRate != null) {
            hr = (info.currentHeartRate as Number).toString();
        }
        var hx = cx - 26;
        var r = 5;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(hx - r + 1, y - 3, r);
        dc.fillCircle(hx + r - 1, y - 3, r);
        dc.fillPolygon([[hx - 2 * r + 1, y - 1], [hx + 2 * r - 1, y - 1], [hx, y + 2 * r]]);
        dc.drawText(hx + 16, y, Graphics.FONT_TINY, hr, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function pill(dc as Graphics.Dc, cx as Number, y as Number, text as String, bg as Number, fg as Number) as Void {
        var font = Graphics.FONT_XTINY;
        var w = dc.getTextWidthInPixels(text, font) + 28;
        var h = dc.getFontHeight(font) + 8;
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cx - w / 2, y - h / 2, w, h, h / 2);
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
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
    // Falls back to the biggest number font on devices without vector fonts.
    hidden function numFont(size as Number) as Graphics.VectorFont or Graphics.FontDefinition {
        var f = _fonts.get(size);
        if (f != null) {
            return f;
        }
        var font = null;
        if (Graphics has :getVectorFont) {
            font = Graphics.getVectorFont({ :face => ["RobotoCondensedBold", "RobotoRegular"], :size => size });
        }
        if (font == null) {
            font = size >= 80 ? Graphics.FONT_NUMBER_THAI_HOT : (size >= 50 ? Graphics.FONT_NUMBER_MEDIUM : Graphics.FONT_MEDIUM);
        }
        // Keep the cache small: pop animation creates a few sizes.
        if (_fonts.size() > 24) {
            _fonts = {} as Dictionary<Number, Graphics.VectorFont or Graphics.FontDefinition>;
        }
        _fonts.put(size, font);
        return font;
    }
}
