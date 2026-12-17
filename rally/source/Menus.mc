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

    function draw(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        var w = dc.getWidth();
        var h = dc.getHeight();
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
        var ft = fitText(dc, text, font, w * 62 / 100, 16);
        dc.drawText(w / 2, y, ft[0] as Graphics.FontType, ft[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var eh = dc.getFontHeight(Graphics.FONT_XTINY);
        var ey = y - fh / 2 - eh / 2 + 2;
        if (eyebrow != null && ey - eh / 2 >= 0) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            var et = fitText(dc, eyebrow as String, Graphics.FONT_XTINY, w * 44 / 100, 14);
            dc.drawText(w / 2, ey, et[0] as Graphics.FontType, et[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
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

    function initialize(id as Object, label as String, sub as String?, icon as Number, color as Number) {
        CustomMenuItem.initialize(id, {});
        self.label = label;
        self.sub = sub;
        self.icon = icon;
        self.color = color;
    }

    function draw(dc as Graphics.Dc) as Void {
        var h = dc.getHeight();
        var sw = System.getDeviceSettings().screenWidth;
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
            drawBall(dc, sport, ix, cy, r - 3, 0.5, -0.7);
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
        var lt = fitText(dc, label, lf, tw, 16);
        dc.drawText(tx, ly, lt[0] as Graphics.FontType, lt[1] as String, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (sub != null) {
            dc.setColor(f ? color : C_GRAY, Graphics.COLOR_TRANSPARENT);
            var st = fitText(dc, sub as String, Graphics.FONT_XTINY, tw, 14);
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

// End of the start menu: the three balls, the name and the version chip.
class RFooter extends WatchUi.Drawable {
    function initialize() {
        Drawable.initialize({});
    }

    function draw(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        var cx = dc.getWidth() / 2;
        var fh = dc.getFontHeight(Graphics.FONT_XTINY);
        var y = 30;
        // Thin rule, then one ball per sport.
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cx - 36, 6, 72, 2, 1);
        drawBall(dc, SPORT_PADEL, cx - 46, y, 9, 0.0, 0.0);
        drawBall(dc, SPORT_BADMINTON, cx + 4, y, 10, 0.0, -0.6);
        drawBall(dc, SPORT_VOLLEY, cx + 36, y, 9, 0.0, 0.0);
        y += 14 + fh / 2;
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y, Graphics.FONT_XTINY, "R A L L Y", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        y += fh / 2 + 8 + fh / 2;
        var v = versionText();
        var w = dc.getTextWidthInPixels(v, Graphics.FONT_XTINY) + 24;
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

function sportUpper(sport as Number) as String {
    return str([Rez.Strings.PadelUp, Rez.Strings.BadmintonUp, Rez.Strings.VolleyballUp][sport] as ResourceId);
}
