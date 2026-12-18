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
        drawFit(dc, SX, 152, Graphics.FONT_MEDIUM, str(Rez.Strings.Saved), just, 300);

        // Matches: won-lost big, then how many were played.
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 214, Graphics.FONT_NUMBER_MILD, (_sum[1] as Number).toString() + "-" + (_sum[2] as Number).toString(), just, 300);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 262, Graphics.FONT_XTINY, str(Rez.Strings.MatchesShort) + " · " + (_sum[0] as Number).toString(), just, 300);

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

// Any key or tap closes the app: the activity is already saved.
class SummaryDelegate extends WatchUi.InputDelegate {
    function initialize() {
        InputDelegate.initialize();
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        System.exit();
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        System.exit();
    }
}
