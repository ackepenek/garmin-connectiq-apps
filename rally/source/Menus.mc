import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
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

    // try/catch only stops a Lang.Exception (e.g. from a resource or font call). A null value or
    // a bad array index still ends the app, so paint() must check its values itself.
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
        dc.drawText(c[8] as Number, c[4] as Number, ft[0] as Graphics.FontType, ft[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (c[7] != null) {
            var et = c[7] as Array;
            dc.setColor(c[9] as Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(c[8] as Number, c[6] as Number, et[0] as Graphics.FontType, et[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden var _cache as Array?;

    // [w, h, text, eyebrow, y, fitted text, eyebrow y, fitted eyebrow or null, x, eyebrow color]
    hidden function layout(dc as Graphics.Dc, w as Number, h as Number) as Array {
        // The title area is short and the first row covers its bottom edge.
        // The largest font that fits the height and the round screen at its line; else "…" in the smallest.
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
        var rr = screenW() / 2;
        var font = fonts[2];
        // The Instinct 3 shows a round window at the top right of a menu: the title stays left of it.
        var corner = str(Rez.Strings.MenuCorner).equals("1");
        var x = corner ? w * 38 / 100 : w / 2;
        var y = h / 2;
        var ft = null;
        for (var i = 0; i < fonts.size(); i++) {
            var fh = dc.getFontHeight(fonts[i]);
            if (fh + 20 > h && i < fonts.size() - 1) {
                continue;
            }
            font = fonts[i];
            y = h - fh / 2 - 12;
            if (y < fh / 2) {
                y = h / 2;
            }
            var mw = corner ? w * 44 / 100 : lineWidth(rr, y - fh / 2, w);
            if (dc.getTextWidthInPixels(text, font) <= mw || i == fonts.size() - 1) {
                ft = fitEllipsis(dc, text, font, mw);
                break;
            }
        }
        var fh = dc.getFontHeight(font);
        var eh = dc.getFontHeight(Graphics.FONT_XTINY);
        var ey = y - fh / 2 - eh / 2 + 2;
        var et = null;
        if (eyebrow != null && ey - eh / 2 >= 0) {
            et = fitEllipsis(dc, eyebrow as String, Graphics.FONT_XTINY, corner ? w * 30 / 100 : lineWidth(rr, ey - eh / 2, w));
        }
        var ec = color;
        var gap = corner ? middleSpace(text) : null;
        if (gap != null && !text.equals((ft as Array)[1])) {
            // Too long for the room left of the window: two lines, without the sport.
            et = fitEllipsis(dc, text.substring(0, gap) as String, Graphics.FONT_XTINY, w * 44 / 100);
            ft = fitEllipsis(dc, text.substring(gap + 1, text.length()) as String, Graphics.FONT_XTINY, w * 44 / 100);
            ec = C_WHITE;
        }
        return [w, h, text, eyebrow, y, ft, ey, et, x, ec];
    }
}

// Free width (real pixels) of the round screen (radius rr) at height top, a margin off, at most 86% of w.
function lineWidth(rr as Number, top as Number, w as Number) as Number {
    var mw = 2 * chordHalf(rr, rr - top) - 20;
    var cap = w * 86 / 100;
    return mw > cap ? cap : (mw < w / 3 ? w / 3 : mw);
}

// Half the width of a circle (radius r) at distance d from its center.
function chordHalf(r as Number, d as Number) as Number {
    if (d < 0) {
        d = -d;
    }
    if (d >= r) {
        return 0;
    }
    return Math.sqrt(r * r - d * d).toNumber();
}

// [font, text]: the first of fonts in which the text fits in maxW, else the text cut with "…" in the last.
// System fonts only: menus draw every row on every frame of a scroll (a vector font is slow).
function fitFonts(dc as Graphics.Dc, text as String, fonts as Array, maxW as Number) as Array {
    var n = fonts.size();
    for (var i = 0; i < n - 1; i++) {
        if (dc.getTextWidthInPixels(text, fonts[i] as Graphics.FontType) <= maxW) {
            return [fonts[i], text];
        }
    }
    return fitEllipsis(dc, text, fonts[n - 1] as Graphics.FontType, maxW);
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

    // try/catch only stops a Lang.Exception (e.g. from a resource or font call). A null value or
    // a bad array index still ends the app, so paint() must check its values itself.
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
        var half = sw * 42 / 100;
        // Some watches have a wide gutter (52 px on the fr965): the card starts at the row's edge then, or it is cut.
        // The other side gives a part of that room back to the text.
        var x0 = cx - half;
        var x1 = cx + half;
        if (x0 < 2) {
            var more = sw * 4 / 100;
            x1 += 2 - x0 < more ? 2 - x0 : more;
            x0 = 2;
        }
        var cy = h / 2;
        var f = isFocused();
        if (f) {
            dc.setColor(C_FOCUS, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x0, 8, x1 - x0, h - 16, (h - 16) / 2);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawRoundedRectangle(x0, 8, x1 - x0, h - 16, (h - 16) / 2);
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
        var right = x1 - (on != null ? 70 : 24);
        if (!f) {
            // A row next to the focused one: keep its text inside the round screen at its lowest line.
            var edge = cx + chordHalf(sw / 2, MENU_FOCUS / 2 + MENU_ROW / 2 + 20) - 10;
            if (right > edge) {
                right = edge;
            }
        }
        var tw = right - tx;
        var ly = sub != null ? cy - (f ? 15 : 12) : cy;
        dc.setColor(f ? C_WHITE : C_SOFT, Graphics.COLOR_TRANSPARENT);
        var k = f ? 1 : 0;
        var c = _fit[k];
        if (c == null || !label.equals(c[0]) || c[1] != tw || (sub == null ? c[2] != null : !(sub as String).equals(c[2]))) {
            c = [label, tw, sub, fitFonts(dc, label, f ? [Graphics.FONT_SMALL, Graphics.FONT_TINY] : [Graphics.FONT_TINY, Graphics.FONT_XTINY], tw), sub != null ? fitParts(dc, sub as String, Graphics.FONT_XTINY, tw) : null];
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
            var sx = x1 - 62;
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

    // try/catch only stops a Lang.Exception (e.g. from a resource or font call). A null value or
    // a bad array index still ends the app, so paint() must check its values itself.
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
        // Same gap between all five. The shuttle in the middle: its skirt points down-left, so it sits a bit right.
        // The squash ball has the same size as the others, so its light rim shows on the black screen.
        drawBallCached(dc, SPORT_PADEL, cx - 56, y, 9, 0.0, 0.0, C_BG);
        drawBallCached(dc, SPORT_TENNIS, cx - 28, y, 9, 0.6, 0.0, C_BG);
        drawBallCached(dc, SPORT_BADMINTON, cx + 3, y, 10, 0.0, -0.6, C_BG);
        drawBallCached(dc, SPORT_SQUASH, cx + 28, y, 9, 0.0, 0.0, C_BG);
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
            // get() can be null (graphics pool full): then draw the ball directly.
            var bb = ref.get();
            if (!(bb instanceof Graphics.BufferedBitmap)) {
                drawBallReal(dc, sport, x, y, r, spin, ang);
                return;
            }
            var bdc = bb.getDc();
            bdc.setColor(bg, bg);
            bdc.clear();
            if (bdc has :setAntiAlias) {
                bdc.setAntiAlias(true);
            }
            drawBallReal(bdc, sport, s / 2, s / 2, r, spin, ang);
            bmp = ref;
            gBalls.put(key, ref);
        } catch (e) {
            drawBallReal(dc, sport, x, y, r, spin, ang);
            return;
        }
    }
    var b = bmp instanceof Graphics.BufferedBitmapReference ? bmp.get() : bmp;
    if (b == null) {
        gBalls.remove(key);
        drawBallReal(dc, sport, x, y, r, spin, ang);
        return;
    }
    dc.drawBitmap(x - s / 2, y - s / 2, b);
}

// drawBall takes design pixels (it scales with S()); menus work in real pixels: the center is
// given in real pixels, the size r stays in design pixels.
function drawBallReal(dc as Graphics.Dc, sport as Number, x as Number, y as Number, r as Number,
        spin as Float, ang as Float) as Void {
    drawBall(dc, sport, x / gK, y / gK, r, spin, ang);
}
