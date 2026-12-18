import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// One look for every menu: a round icon badge, the label, a small value line.
// The focused row is a dark card with a thin ring in the row's color.

const IC_PLAY = 0;
const IC_FIX = 1;
const IC_SWAP = 2;
const IC_PLUS = 3;
const IC_SAVE = 4;
const IC_ANIM = 5;
const IC_X = 6;
const IC_RULE = 7;
const IC_MINUS = 8;
const IC_BALL = 9;

const C_FOCUS = 0x1B1E24;
const MENU_ROW = 84;
const MENU_FOCUS = 104;

class RTitle extends WatchUi.Drawable {
    var eyebrow as String?;
    var text as String;
    var color as Number;

    function initialize(eyebrow as String?, text as String, color as Number) {
        Drawable.initialize({});
        self.eyebrow = eyebrow;
        self.text = text;
        self.color = color;
    }

    // A draw error must not crash the app (and lose the FIT recording).
    function draw(dc as Graphics.Dc) as Void {
        try {
            paint(dc);
        } catch (e) {
            dbg("title draw failed");
        }
    }

    hidden function paint(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        var w = dc.getWidth();
        var h = dc.getHeight();
        // Layout and fitted texts are made once per text and size, not on every frame of the scroll.
        var c = _cache;
        if (c == null || c[0] != w || c[1] != h || !text.equals(c[2]) || (eyebrow == null ? c[3] != null : !(eyebrow as String).equals(c[3]))) {
            c = layout(dc, w, h);
            _cache = c;
        }
        var ft = c[5] as Array;
        dc.drawText(w / 2, c[4] as Number, ft[0] as Graphics.FontType, ft[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (c[7] != null) {
            var et = c[7] as Array;
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, c[6] as Number, et[0] as Graphics.FontType, et[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden var _cache as Array?;

    // [w, h, text, eyebrow, y, fitted text, eyebrow y, fitted eyebrow or null]
    hidden function layout(dc as Graphics.Dc, w as Number, h as Number) as Array {
        // The title area is short and the first row covers its bottom edge.
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
        var font = fonts[2];
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getFontHeight(fonts[i]) + 20 <= h) {
                font = fonts[i];
                break;
            }
        }
        var fh = dc.getFontHeight(font);
        var y = h - fh / 2 - 12;
        if (y < fh / 2) {
            y = h / 2;
        }
        var ft = fitEllipsis(dc, text, font, w * 62 / 100);
        var eh = dc.getFontHeight(Graphics.FONT_XTINY);
        var ey = y - fh / 2 - eh / 2 + 2;
        var et = null;
        if (eyebrow != null && ey - eh / 2 >= 0) {
            et = fitEllipsis(dc, eyebrow as String, Graphics.FONT_XTINY, w * 44 / 100);
        }
        return [w, h, text, eyebrow, y, ft, ey, et];
    }
}

class RItem extends WatchUi.CustomMenuItem {
    var label as String;
    var sub as String?;
    var icon as Number;
    var color as Number;
    var on as Boolean? = null;      // not null: a switch at the right
    var sport as Number = 0;        // for IC_BALL
    var data as Array? = null;
    // Fitted texts for [unfocused, focused]: measuring text on every frame of the scroll made
    // the menus slow on the watch. Menus cut long text with "…" (no vector font: slow to draw). Key: the text and the width it was fitted to.
    hidden var _fit as Array<Array?> = [null, null] as Array<Array?>;

    function initialize(id as Object, label as String, sub as String?, icon as Number, color as Number) {
        CustomMenuItem.initialize(id, {});
        self.label = label;
        self.sub = sub;
        self.icon = icon;
        self.color = color;
    }

    // A draw error must not crash the app (and lose the FIT recording).
    function draw(dc as Graphics.Dc) as Void {
        try {
            paint(dc);
        } catch (e) {
            dbg("item draw failed");
        }
    }

    hidden function paint(dc as Graphics.Dc) as Void {
        var h = dc.getHeight();
        var sw = screenW();
        // The row starts right of the menu's left gutter: find the screen center in it.
        var cx = dc.getWidth() - sw / 2;
        var half = sw * 37 / 100;
        var x0 = cx - half;
        var cy = h / 2;
        var f = isFocused();
        if (f) {
            dc.setColor(C_FOCUS, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x0, 8, half * 2, h - 16, (h - 16) / 2);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawRoundedRectangle(x0, 8, half * 2, h - 16, (h - 16) / 2);
        }
        var r = f ? 22 : 18;
        var ix = x0 + 14 + r;
        if (icon == IC_BALL) {
            drawBallCached(dc, sport, ix, cy, r - 3, 0.5, -0.7, f ? C_FOCUS : Graphics.COLOR_BLACK);
        } else {
            dc.setColor(f ? color : fade(color, 0.72), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(ix, cy, r);
            drawIcon(dc, icon, ix, cy, r * 45 / 100, f ? C_INK : color);
        }
        var tx = ix + r + 14;
        var right = cx + half - (on != null ? 70 : 24);
        var tw = right - tx;
        var lf = f ? Graphics.FONT_SMALL : Graphics.FONT_TINY;
        var ly = sub != null ? cy - (f ? 15 : 12) : cy;
        dc.setColor(f ? C_WHITE : C_SOFT, Graphics.COLOR_TRANSPARENT);
        var k = f ? 1 : 0;
        var c = _fit[k];
        if (c == null || !label.equals(c[0]) || c[1] != tw || (sub == null ? c[2] != null : !(sub as String).equals(c[2]))) {
            c = [label, tw, sub, fitEllipsis(dc, label, lf, tw), sub != null ? fitEllipsis(dc, sub as String, Graphics.FONT_XTINY, tw) : null];
            _fit[k] = c;
        }
        var lt = c[3] as Array;
        dc.drawText(tx, ly, lt[0] as Graphics.FontType, lt[1] as String, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (sub != null) {
            dc.setColor(f ? color : C_GRAY, Graphics.COLOR_TRANSPARENT);
            var st = c[4] as Array;
            dc.drawText(tx, cy + (f ? 19 : 16), st[0] as Graphics.FontType, st[1] as String, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (on != null) {
            // Switch: track and knob.
            var sx = cx + half - 62;
            var isOn = on as Boolean;
            dc.setColor(isOn ? color : C_TRACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(sx, cy - 13, 46, 26, 13);
            dc.setColor(isOn ? C_WHITE : C_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(isOn ? sx + 33 : sx + 13, cy, 10);
        }
        dc.setPenWidth(1);
    }
}

// Small line icon around (x, y), s is about half its size.
function drawIcon(dc as Graphics.Dc, ic as Number, x as Number, y as Number, s as Number, col as Number) as Void {
    dc.setColor(col, Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(4);
    if (ic == IC_PLAY) {
        dc.fillPolygon([[x - s * 6 / 10, y - s], [x + s, y], [x - s * 6 / 10, y + s]]);
    } else if (ic == IC_PLUS || ic == IC_MINUS) {
        dc.drawLine(x - s, y, x + s, y);
        if (ic == IC_PLUS) {
            dc.drawLine(x, y - s, x, y + s);
        }
    } else if (ic == IC_FIX) {
        // plus over minus
        dc.drawLine(x - s * 7 / 10, y - s / 2, x + s * 7 / 10, y - s / 2);
        dc.drawLine(x, y - s * 6 / 5, x, y + s / 5);
        dc.drawLine(x - s * 7 / 10, y + s, x + s * 7 / 10, y + s);
    } else if (ic == IC_SWAP) {
        dc.setPenWidth(3);
        dc.drawLine(x - s, y - s / 2, x + s / 2, y - s / 2);
        dc.fillPolygon([[x + s / 3, y - s], [x + s + 2, y - s / 2], [x + s / 3, y]]);
        dc.drawLine(x - s / 2, y + s / 2, x + s, y + s / 2);
        dc.fillPolygon([[x - s / 3, y], [x - s - 2, y + s / 2], [x - s / 3, y + s]]);
    } else if (ic == IC_SAVE) {
        dc.drawLine(x - s, y, x - s / 4, y + s * 3 / 4);
        dc.drawLine(x - s / 4, y + s * 3 / 4, x + s, y - s * 3 / 4);
    } else if (ic == IC_ANIM) {
        drawSparkle(dc, x, y, s * 3 / 2, col);
    } else if (ic == IC_X) {
        dc.drawLine(x - s * 4 / 5, y - s * 4 / 5, x + s * 4 / 5, y + s * 4 / 5);
        dc.drawLine(x - s * 4 / 5, y + s * 4 / 5, x + s * 4 / 5, y - s * 4 / 5);
    } else if (ic == IC_RULE) {
        for (var i = -1; i <= 1; i++) {
            dc.fillCircle(x + i * s * 4 / 5, y, 3);
        }
    }
}

// End of the start menu: one ball per sport, the name and the version chip.
class RFooter extends WatchUi.Drawable {
    hidden var _v as String?;
    hidden var _vw as Number = 0;

    function initialize() {
        Drawable.initialize({});
    }

    // A draw error must not crash the app (and lose the FIT recording).
    function draw(dc as Graphics.Dc) as Void {
        try {
            paint(dc);
        } catch (e) {
            dbg("footer draw failed");
        }
    }

    hidden function paint(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        var cx = dc.getWidth() / 2;
        var fh = dc.getFontHeight(Graphics.FONT_XTINY);
        var y = 30;
        // Thin rule, then one ball per sport.
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cx - 36, 6, 72, 2, 1);
        // The shuttle in the middle: its skirt points down-left, so it sits a bit right.
        drawBallCached(dc, SPORT_PADEL, cx - 58, y, 9, 0.0, 0.0, C_BG);
        drawBallCached(dc, SPORT_TENNIS, cx - 32, y, 9, 0.6, 0.0, C_BG);
        drawBallCached(dc, SPORT_BADMINTON, cx + 4, y, 10, 0.0, -0.6, C_BG);
        drawBallCached(dc, SPORT_SQUASH, cx + 32, y, 8, 0.0, 0.0, C_BG);
        drawBallCached(dc, SPORT_VOLLEY, cx + 56, y, 9, 0.0, 0.0, C_BG);
        y += 14 + fh / 2;
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y, Graphics.FONT_XTINY, "R A L L Y", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        y += fh / 2 + 8 + fh / 2;
        if (_v == null) {
            _v = versionText();
            _vw = dc.getTextWidthInPixels(_v as String, Graphics.FONT_XTINY) + 24;
        }
        var v = _v as String;
        var w = _vw;
        dc.setColor(C_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(cx - w / 2, y - fh / 2 - 2, w, fh + 4, (fh + 4) / 2);
        dc.setPenWidth(1);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y, Graphics.FONT_XTINY, v, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

// "v0.8.0" for a release; a local build ("0.8.0-2-gabc-dirty") shows as "v0.8.0 · dev".
function versionText() as String {
    var v = APP_VERSION;
    var dash = v.find("-");
    if (dash != null) {
        return "v" + v.substring(0, dash) + " · dev";
    }
    return "v" + v;
}

// A menu in the Rally look.
function rmenu(title as RTitle) as WatchUi.CustomMenu {
    return new WatchUi.CustomMenu(MENU_ROW, Graphics.COLOR_BLACK, {
        :title => title,
        :focusItemHeight => MENU_FOCUS
    });
}

// The start menu: the same look with the footer at the end.
function rmenuWithFooter(title as RTitle) as WatchUi.CustomMenu {
    return new WatchUi.CustomMenu(MENU_ROW, Graphics.COLOR_BLACK, {
        :title => title,
        :focusItemHeight => MENU_FOCUS,
        :footer => new RFooter()
    });
}

// Sport names, indexed by sport id.
function sportNameIds() as Array<ResourceId> {
    return [Rez.Strings.Padel, Rez.Strings.Badminton, Rez.Strings.Volleyball, Rez.Strings.Tennis, Rez.Strings.Squash];
}

function sportUpperIds() as Array<ResourceId> {
    return [Rez.Strings.PadelUp, Rez.Strings.BadmintonUp, Rez.Strings.VolleyballUp, Rez.Strings.TennisUp, Rez.Strings.SquashUp];
}

function sportName(sport as Number) as String {
    return str(sportNameIds()[sport]);
}

function sportUpper(sport as Number) as String {
    return str(sportUpperIds()[sport]);
}

var gScreenW as Number = 0;

// Screen width, read once: getDeviceSettings() makes a big object on every call.
function screenW() as Number {
    if (gScreenW == 0) {
        gScreenW = System.getDeviceSettings().screenWidth;
    }
    return gScreenW;
}

var gBalls as Dictionary<String, Graphics.BufferedBitmapReference or Graphics.BufferedBitmap> =
    {} as Dictionary<String, Graphics.BufferedBitmapReference or Graphics.BufferedBitmap>;

// drawBall for menus: the ball is drawn once into a small bitmap on the given background,
// then only copied. Menus redraw every row on every frame of a scroll.
function drawBallCached(dc as Graphics.Dc, sport as Number, x as Number, y as Number, r as Number,
        spin as Float, ang as Float, bg as Number) as Void {
    var key = sport + "/" + r + "/" + bg;
    var bmp = gBalls.get(key);
    var s = r * 2 + 6;
    if (bmp == null) {
        try {
            // Room for the sport menu (5 sports, focused and not) and the footer.
            if (gBalls.size() > 24) {
                gBalls = {} as Dictionary<String, Graphics.BufferedBitmapReference or Graphics.BufferedBitmap>;
            }
            var ref = Graphics.createBufferedBitmap({ :width => s, :height => s });
            var bdc = ref.get().getDc();
            bdc.setColor(bg, bg);
            bdc.clear();
            if (bdc has :setAntiAlias) {
                bdc.setAntiAlias(true);
            }
            drawBall(bdc, sport, s / 2, s / 2, r, spin, ang);
            bmp = ref;
            gBalls.put(key, ref);
        } catch (e) {
            drawBall(dc, sport, x, y, r, spin, ang);
            return;
        }
    }
    var b = bmp instanceof Graphics.BufferedBitmapReference ? bmp.get() : bmp;
    if (b == null) {
        gBalls.remove(key);
        drawBall(dc, sport, x, y, r, spin, ang);
        return;
    }
    dc.drawBitmap(x - s / 2, y - s / 2, b);
}
