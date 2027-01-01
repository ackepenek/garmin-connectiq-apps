import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Card after a successful Save: the score of the match (or the last matches), time, average heart rate, kcal and "Saved".
// One short vibration when it opens; any key or tap closes the app.
class SummaryView extends WatchUi.View {
    hidden var _sum as Array;
    hidden var _color as Number;
    hidden var _buzzed as Boolean = false;

    // sum: Game.summary, [matches played, won, lost, timer ms, avg heart rate, kcal, results] (null = unknown).
    function initialize(sum as Array, sport as Number) {
        View.initialize();
        _sum = sum;
        _color = sportColor(sport);
    }

    function onShow() as Void {
        if (_buzzed) {
            return;
        }
        _buzzed = true;
        try {
            if ((Attention has :vibrate) && System.getDeviceSettings().vibrateOn) {
                Attention.vibrate([new Attention.VibeProfile(100, 300)]);
            }
        } catch (e) {
            dbg("summary vibe failed");
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        try {
            if (dc has :setAntiAlias) {
                dc.setAntiAlias(true);
            }
            paint(dc);
        } catch (e) {
            dbg("summary draw failed");
        }
    }

    hidden function paint(dc as Graphics.Dc) as Void {
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        // Check mark in a circle.
        dc.setColor(_color, Graphics.COLOR_TRANSPARENT);
        fCirc(dc, SX, 56, 20);
        dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(S(4) > 1 ? S(4) : 2);
        dLine(dc, SX - 9, 57, SX - 2, 64);
        dLine(dc, SX - 2, 64, SX + 10, 49);
        dc.setPenWidth(1);

        dc.setColor(_color, Graphics.COLOR_TRANSPARENT);
        // Recording off: there is no activity in Garmin Connect, so do not say "Saved".
        var game = getApp().game;
        var off = game != null && !(game as Game).recordOn;
        drawFit(dc, SX, 100, Graphics.FONT_TINY, str(off ? Rez.Strings.RecordIsOff : Rez.Strings.Saved), just, 300);

        var list = _sum[6] as Array<Array>;
        if (list.size() == 0) {
            // Only a warm-up was recorded.
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            drawFit(dc, SX, 200, Graphics.FONT_SMALL, str(Rez.Strings.NoPointsYet), just, 0);
        } else if (list.size() == 1) {
            paintOne(dc, list[0]);
        } else {
            paintMany(dc, list);
        }

        // Time, average heart rate (when known) and kcal (when known) in one row.
        var cells = [[durationText(_sum[3] instanceof Number ? _sum[3] as Number : -1), str(Rez.Strings.Time)]] as Array<Array<String>>;
        if (_sum[4] instanceof Number && (_sum[4] as Number) > 0) {
            cells.add([(_sum[4] as Number).toString(), str(Rez.Strings.AvgHr)]);
        }
        if (_sum[5] instanceof Number) {
            cells.add([(_sum[5] as Number).toString(), str(Rez.Strings.Kcal)]);
        }
        var n = cells.size();
        var step = 128;
        for (var i = 0; i < n; i++) {
            var x = SX + (2 * i - (n - 1)) * step / 2;
            dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
            drawFit(dc, x, 318, Graphics.FONT_SMALL, cells[i][0], just, step - 8);
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            drawFit(dc, x, 352, Graphics.FONT_XTINY, cells[i][1], just, step - 8);
        }

        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        if (pages() > 1 && (System.getDeviceSettings().inputButtons & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) == 0) {
            // Touch only: swipe up or down.
            dc.fillPolygon(SP([[SX - 22, 410], [SX - 6, 410], [SX - 14, 398]]) as Array<[Numeric, Numeric]>);
            dc.fillPolygon(SP([[SX + 6, 398], [SX + 22, 398], [SX + 14, 410]]) as Array<[Numeric, Numeric]>);
        } else {
            var tip = str(pages() > 1 ? Rez.Strings.UpDown : Rez.Strings.SummaryHint);
            var ft = wholeOrNothing(fitText(dc, tip, Graphics.FONT_XTINY, S(rowWidth(396, 44)), 16), tip);
            dText(dc, SX, 396, ft[0] as Graphics.FontType, ft[1] as String, just);
        }
    }

    hidden var _page as Number = 0;    // 0 = the newest matches

    hidden function pages() as Number {
        var n = (_sum[6] as Array).size();
        return n > 4 ? (n + 2) / 3 : 1;
    }

    // False when there is only one page: then the key closes the card.
    function turn(step as Number) as Boolean {
        var p = pages();
        if (p == 1) {
            return false;
        }
        _page = (_page + step + p) % p;
        WatchUi.requestUpdate();
        return true;
    }

    // The score without its first sets when the smallest font is too wide for the row ("… 23-25 13-15").
    hidden function keepEnd(dc as Graphics.Dc, score as String, y as Number, less as Number) as String {
        var t = score;
        var cut = score;
        while (!t.equals(fitText(dc, t, Graphics.FONT_XTINY, S(rowWidth(y, 44) - less), 16)[1])) {
            var i = cut.find(" ");
            if (i == null) {
                break;
            }
            cut = cut.substring(i + 1, cut.length()) as String;
            t = ELLIPSIS + " " + cut;
        }
        return t;
    }

    // One match: the word and the score of each set, big.
    hidden function paintOne(dc as Graphics.Dc, r as Array) as Void {
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var res = r[0] as Number;
        dc.setColor(resultColor(res), Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 158, Graphics.FONT_MEDIUM, resultWord(res), just, 0);
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 224, Graphics.FONT_LARGE, keepEnd(dc, r[1] as String, 224, 0), just, 0);
    }

    // More matches: won and lost, then the last results, the newest at the bottom.
    hidden function paintMany(dc as Graphics.Dc, list as Array<Array>) as Void {
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dText(dc, SX - 18, 142, Graphics.FONT_MEDIUM, (_sum[1] as Number).toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dText(dc, SX, 142, Graphics.FONT_MEDIUM, "–", just);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dText(dc, SX + 18, 142, Graphics.FONT_MEDIUM, (_sum[2] as Number).toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        var n = list.size();
        // With more than 4 matches: 3 lines at a time, UP and DOWN (or a swipe) turn the pages.
        var rows = n > 4 ? 3 : n;
        var last = n - 3 * _page;
        var y = 184;
        if (n > 4) {
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            drawFit(dc, SX, y, Graphics.FONT_XTINY, str(Rez.Strings.MatchesShort) + " · " + n + " · " + (_page + 1) + "/" + pages(), just, 0);
            y += 30;
        }
        for (var i = last > rows ? last - rows : 0; i < last; i++) {
            var r = list[i];
            var res = r[0] as Number;
            // Color and word: the color alone is hard to see for some players.
            dc.setColor(resultColor(res), Graphics.COLOR_TRANSPARENT);
            var word = resultWord(res);
            var text = word + "  " + r[1];
            var ft = fitText(dc, text, Graphics.FONT_XTINY, S(rowWidth(y, 44)), 16);
            if (!text.equals(ft[1])) {
                // No scalable font on this watch: a sign, and if needed without the first sets. The last set is never cut.
                text = ["?", "+", "–", "="][res >= 1 && res <= 3 ? res : 0] + "  " + keepEnd(dc, r[1] as String, y, 40);
            }
            drawFit(dc, SX, y, Graphics.FONT_XTINY, text, just, 0);
            y += 30;
        }
    }
}

// Any key, tap or swipe closes the app: the activity is already saved.
// A BehaviorDelegate, so BACK and the edge swipe never pop to the old score page under the card.
class SummaryDelegate extends WatchUi.BehaviorDelegate {
    // Input in the first moment is the release of the key that chose Save: it must not close the card at once.
    hidden const GUARD_MS = 600;
    hidden var _at as Number;

    hidden var _view as SummaryView;

    function initialize(view as SummaryView) {
        BehaviorDelegate.initialize();
        _view = view;
        _at = System.getTimer();
    }

    hidden function close() as Boolean {
        if (System.getTimer() - _at >= GUARD_MS) {
            quitApp();
        }
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        var k = evt.getKey();
        if ((k == WatchUi.KEY_UP && _view.turn(-1)) || (k == WatchUi.KEY_DOWN && _view.turn(1))) {
            return true;
        }
        return close();
    }

    function onBack() as Boolean {
        return close();
    }

    function onSelect() as Boolean {
        return close();
    }

    function onMenu() as Boolean {
        return close();
    }

    function onNextPage() as Boolean {
        return _view.turn(1) || close();
    }

    function onPreviousPage() as Boolean {
        return _view.turn(-1) || close();
    }

    function onSwipe(evt as WatchUi.SwipeEvent) as Boolean {
        var d = evt.getDirection();
        if ((d == WatchUi.SWIPE_UP && _view.turn(1)) || (d == WatchUi.SWIPE_DOWN && _view.turn(-1))) {
            return true;
        }
        return close();
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        return close();
    }
}
