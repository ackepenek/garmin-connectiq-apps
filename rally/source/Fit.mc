import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Text that always fits: the screen is round, so the free width depends on the height.

const ELLIPSIS = "…";

var gFitFonts as Dictionary<Number, Graphics.VectorFont> = {} as Dictionary<Number, Graphics.VectorFont>;

// Free width of the round screen at height y, minus a margin (bezel, button arcs).
function rowWidth(y as Number, margin as Number) as Number {
    var d = y - SY;
    var r2 = SX * SX - d * d;
    if (r2 <= 0) {
        return 0;
    }
    return toN(2 * Math.sqrt(r2)) - margin;
}

function fitVector(size as Number) as Graphics.VectorFont? {
    var f = gFitFonts.get(size);
    if (f != null) {
        return f;
    }
    if (!(Graphics has :getVectorFont)) {
        return null;
    }
    try {
        var v = Graphics.getVectorFont({ :face => ["RobotoCondensedBold", "RobotoRegular"], :size => size });
        if (v != null) {
            if (gFitFonts.size() > 32) {
                gFitFonts = {} as Dictionary<Number, Graphics.VectorFont>;
            }
            gFitFonts.put(size, v);
        }
        return v;
    } catch (e) {
        return null;
    }
}

// Built-in text fonts, large to small: the steps when there is no vector font.
const FIT_STEPS = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];

// [font, text]: the given font if the text fits in maxW, else a smaller condensed font
// (down to minSize), else (no vector font) a smaller built-in font, else the text cut with "…".
function fitText(dc as Graphics.Dc, text as String, font as Graphics.FontType, maxW as Number, minSize as Number) as Array {
    if (dc.getTextWidthInPixels(text, font) <= maxW) {
        return [font, text];
    }
    var size = (Graphics.getFontHeight(font) * 0.8).toNumber();
    var best = font;
    var vector = false;
    while (size > minSize) {
        size -= 2;
        var v = fitVector(size);
        if (v == null) {
            break;
        }
        vector = true;
        best = v;
        if (dc.getTextWidthInPixels(text, v) <= maxW) {
            return [v, text];
        }
    }
    if (!vector) {
        // No vector font: step down the built-in fonts (e.g. TINY -> XTINY) before cutting.
        var h = Graphics.getFontHeight(font);
        for (var i = 0; i < FIT_STEPS.size(); i++) {
            var f = FIT_STEPS[i];
            if (Graphics.getFontHeight(f) < h) {
                best = f;
                if (dc.getTextWidthInPixels(text, f) <= maxW) {
                    return [f, text];
                }
            }
        }
    }
    return fitParts(dc, text, best, maxW);
}

// [font, text]: the text in the given font, cut with "…" when it does not fit in maxW.
// No vector font: for menus, which draw every row on every frame of a scroll
// (a vector font is slow to draw). Callers should keep the result, not call it per frame.
function fitEllipsis(dc as Graphics.Dc, text as String, font as Graphics.FontType, maxW as Number) as Array {
    if (dc.getTextWidthInPixels(text, font) <= maxW) {
        return [font, text];
    }
    return cutText(dc, text, font, maxW);
}

// A hint is only a help: when it does not fit it is left out, not cut.
function wholeOrNothing(ft as Array, text as String) as Array {
    return (ft[1] as String).equals(text) ? ft : [ft[0], ""];
}

// Like fitEllipsis, for "part · part · part": drops whole parts at the end before it cuts a word.
// A dropped score ("3-2") leaves " …": a part of a score must not look like the whole one.
function fitParts(dc as Graphics.Dc, text as String, font as Graphics.FontType, maxW as Number) as Array {
    var t = text;
    var tail = "";
    while (dc.getTextWidthInPixels(t + tail, font) > maxW) {
        var last = -1;
        for (var i = t.find(" · "); i != null; i = (t.substring(last + 3, t.length()) as String).find(" · ")) {
            last = last < 0 ? i : last + 3 + i;
        }
        if (last <= 0) {
            return fitEllipsis(dc, t, font, maxW);
        }
        var part = t.substring(last + 3, t.length()) as String;
        var dash = part.find("-");
        if (dash != null && part.substring(0, dash).toNumber() != null) {
            tail = " " + ELLIPSIS;
        }
        t = t.substring(0, last) as String;
    }
    return [font, t + tail];
}

// The space next to the middle of a text, or null: where to split it in two lines.
function middleSpace(text as String) as Number? {
    var gap = null;
    for (var i = 1; i < text.length() - 1; i++) {
        if (" ".equals(text.substring(i, i + 1)) && (gap == null || (2 * i - text.length()).abs() < (2 * gap - text.length()).abs())) {
            gap = i;
        }
    }
    return gap;
}

function cutText(dc as Graphics.Dc, text as String, font as Graphics.FontType, maxW as Number) as Array {
    var t = text;
    while (t.length() > 1 && dc.getTextWidthInPixels(t + ELLIPSIS, font) > maxW) {
        t = t.substring(0, t.length() - 1) as String;
    }
    return [font, t + ELLIPSIS];
}

// drawText that never runs past the round edge (or past maxW when it is smaller).
// x, y, maxW are 454 px design values (see Layout.mc).
function drawFit(dc as Graphics.Dc, x as Number, y as Number, font as Graphics.FontType, text as String,
        justify as Number, maxW as Number) as Void {
    var w = rowWidth(y, 44);
    if (maxW > 0 && maxW < w) {
        w = maxW;
    }
    var ft = fitText(dc, text, font, S(w), 16);
    dText(dc, x, y, ft[0] as Graphics.FontType, ft[1] as String, justify);
}
