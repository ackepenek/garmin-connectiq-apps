import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Card after a successful Save: matches, time, average heart rate, kcal and "Saved".
// One short vibration when it opens; any key or tap closes the app.
class SummaryView extends WatchUi.View {
    hidden var _sum as Array;
    hidden var _color as Number;
    hidden var _buzzed as Boolean = false;

    // sum: Game.summary, [matches played, won, lost, timer ms, avg heart rate, kcal] (null = unknown).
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
        dc.fillCircle(S(SX), S(96), S(26));
        dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(S(5) > 1 ? S(5) : 2);
        dc.drawLine(S(SX - 12), S(97), S(SX - 3), S(106));
        dc.drawLine(S(SX - 3), S(106), S(SX + 13), S(87));
        dc.setPenWidth(1);

        dc.setColor(_color, Graphics.COLOR_TRANSPARENT);
        // Recording off: there is no activity in Garmin Connect, so do not say "Saved".
        var game = getApp().game;
        // It is longer than "Saved": a smaller font, so it does not touch the digits below.
        var off = game != null && !(game as Game).recordOn;
        drawFit(dc, SX, off ? 144 : 152, off ? Graphics.FONT_TINY : Graphics.FONT_MEDIUM,
            str(off ? Rez.Strings.RecordIsOff : Rez.Strings.Saved), just, 300);

        // Matches: won (US blue) and lost (THEM orange) big, then how many were played.
        var won = _sum[1] as Number;
        var lost = _sum[2] as Number;
        var played = _sum[0] as Number;
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dc.drawText(S(SX - 20), S(214), Graphics.FONT_NUMBER_MILD, won.toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(S(SX), S(214), Graphics.FONT_MEDIUM, "–", just);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(S(SX + 20), S(214), Graphics.FONT_NUMBER_MILD, lost.toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        // A match with points but no winner is "unfinished": say it, so "0-0 · 1" is not a riddle.
        var open = played - won - lost;
        var line = str(Rez.Strings.MatchesShort) + " · " + played.toString();
        if (open > 0) {
            line += open == played ? " " + str(Rez.Strings.Unfinished) : " (" + open + " " + str(Rez.Strings.Unfinished) + ")";
        }
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 262, Graphics.FONT_XTINY, line, just, 300);

        // Time, average heart rate (when known) and kcal (when known) in one row.
        var cells = [[timeText(_sum[3] instanceof Number ? _sum[3] as Number : -1), str(Rez.Strings.Time)]] as Array<Array<String>>;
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
        drawFit(dc, SX, 404, Graphics.FONT_XTINY, str(Rez.Strings.SummaryHint), just, 0);
    }

    // "1:02:03" or "42:05"; "--" when unknown.
    hidden function timeText(ms as Number) as String {
        if (ms < 0) {
            return "--";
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
}

// Any key, tap or swipe closes the app: the activity is already saved.
// A BehaviorDelegate, so BACK and the edge swipe never pop to the old score page under the card.
class SummaryDelegate extends WatchUi.BehaviorDelegate {
    // Input in the first moment is the release of the key that chose Save: it must not close the card at once.
    hidden const GUARD_MS = 600;
    hidden var _at as Number;

    function initialize() {
        BehaviorDelegate.initialize();
        _at = System.getTimer();
    }

    hidden function close() as Boolean {
        if (System.getTimer() - _at >= GUARD_MS) {
            quitApp();
        }
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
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
        return close();
    }

    function onPreviousPage() as Boolean {
        return close();
    }

    function onSwipe(evt as WatchUi.SwipeEvent) as Boolean {
        return close();
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        return close();
    }
}
