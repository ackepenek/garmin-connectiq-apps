import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;

// All screens are drawn in a 454 px design space (center SX, SY = 227).
// gK maps it to the real round screen (390, 416, 454 or 466 px). Draw calls wrap
// their pixel values with S(); text widths come back in design pixels with textW().
var gK as Float = 1.0;

function initLayout() as Void {
    gK = System.getDeviceSettings().screenWidth / 454.0;
}

// Design pixels -> real pixels, rounded.
function S(v as Numeric) as Number {
    return (v * gK + 0.5).toNumber();
}

// Points in design pixels -> real pixels (the same array when no scaling is needed).
function SP(pts as Array) as Array<[Numeric, Numeric]> {
    if (gK == 1.0) {
        return pts as Array<[Numeric, Numeric]>;
    }
    var out = [] as Array<[Numeric, Numeric]>;
    for (var i = 0; i < pts.size(); i++) {
        out.add([pts[i][0] * gK, pts[i][1] * gK]);
    }
    return out;
}

// Width of a text in design pixels.
function textW(dc as Graphics.Dc, text as String, font as Graphics.FontType) as Number {
    return (dc.getTextWidthInPixels(text, font) / gK + 0.5).toNumber();
}

// Draw helpers: values in design pixels, the same rounding as S().
// One call instead of one S() call per value: smaller code and fewer calls per frame.
function fCirc(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric) as Void {
    var k = gK;
    dc.fillCircle((x * k + 0.5).toNumber(), (y * k + 0.5).toNumber(), (r * k + 0.5).toNumber());
}

function dCirc(dc as Graphics.Dc, x as Numeric, y as Numeric, r as Numeric) as Void {
    var k = gK;
    dc.drawCircle((x * k + 0.5).toNumber(), (y * k + 0.5).toNumber(), (r * k + 0.5).toNumber());
}

function dLine(dc as Graphics.Dc, x0 as Numeric, y0 as Numeric, x1 as Numeric, y1 as Numeric) as Void {
    var k = gK;
    dc.drawLine((x0 * k + 0.5).toNumber(), (y0 * k + 0.5).toNumber(), (x1 * k + 0.5).toNumber(), (y1 * k + 0.5).toNumber());
}

function fRect(dc as Graphics.Dc, x as Numeric, y as Numeric, w as Numeric, h as Numeric) as Void {
    var k = gK;
    dc.fillRectangle((x * k + 0.5).toNumber(), (y * k + 0.5).toNumber(), (w * k + 0.5).toNumber(), (h * k + 0.5).toNumber());
}

function dRect(dc as Graphics.Dc, x as Numeric, y as Numeric, w as Numeric, h as Numeric) as Void {
    var k = gK;
    dc.drawRectangle((x * k + 0.5).toNumber(), (y * k + 0.5).toNumber(), (w * k + 0.5).toNumber(), (h * k + 0.5).toNumber());
}

function fRound(dc as Graphics.Dc, x as Numeric, y as Numeric, w as Numeric, h as Numeric, r as Numeric) as Void {
    var k = gK;
    dc.fillRoundedRectangle((x * k + 0.5).toNumber(), (y * k + 0.5).toNumber(), (w * k + 0.5).toNumber(), (h * k + 0.5).toNumber(), (r * k + 0.5).toNumber());
}

function fEll(dc as Graphics.Dc, x as Numeric, y as Numeric, w as Numeric, h as Numeric) as Void {
    var k = gK;
    dc.fillEllipse((x * k + 0.5).toNumber(), (y * k + 0.5).toNumber(), (w * k + 0.5).toNumber(), (h * k + 0.5).toNumber());
}

function pen(dc as Graphics.Dc, w as Numeric) as Void {
    dc.setPenWidth((w * gK + 0.5).toNumber());
}

function dText(dc as Graphics.Dc, x as Numeric, y as Numeric, f as Graphics.FontType, t as String,
        j as Graphics.TextJustification or Number) as Void {
    var k = gK;
    dc.drawText((x * k + 0.5).toNumber(), (y * k + 0.5).toNumber(), f, t, j);
}
