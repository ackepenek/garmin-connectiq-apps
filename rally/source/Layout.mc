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
