import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Opening scene (about 1.6 s): the ball of the last sport drops and bounces, a racket hits it away,
// the letters of RALLY pop in one by one. Any key or touch skips it.
const INTRO_MS = 2000;
const INTRO_PLAY = 0.78;   // the animation uses this part, then it holds and fades out

class IntroView extends WatchUi.View {
    hidden var _sport as Number;
    hidden var _start as Number = 0;
    hidden var _timer as Timer.Timer?;
    hidden var _done as Boolean = false;
    hidden var _fails as Number = 0;
    hidden var _font as Graphics.VectorFont or Graphics.FontDefinition = Graphics.FONT_LARGE;

    function initialize(sport as Number) {
        View.initialize();
        _sport = sport;
        if (Graphics has :getVectorFont) {
            try {
                var f = Graphics.getVectorFont({ :face => ["RobotoCondensedBold", "RobotoRegular"], :size => S(64) });
                if (f != null) {
                    _font = f;
                }
            } catch (e) {
                dbg("intro font failed");
            }
        }
    }

    function onShow() as Void {
        _start = System.getTimer();
        try {
            _timer = new Timer.Timer();
            (_timer as Timer.Timer).start(method(:onFrame), FRAME_MS, true);
        } catch (e) {
            dbg("intro timer failed");
            finish();
        }
    }

    function onHide() as Void {
        stopTimer();
    }

    hidden function stopTimer() as Void {
        try {
            if (_timer != null) {
                (_timer as Timer.Timer).stop();
            }
        } catch (e) {
            dbg("intro timer stop failed");
        }
    }

    function onFrame() as Void {
        if (System.getTimer() - _start >= INTRO_MS) {
            finish();
        } else {
            WatchUi.requestUpdate();
        }
    }

    function finish() as Void {
        if (_done) {
            return;
        }
        _done = true;
        stopTimer();
        // The intro fades to black itself, so the menu comes in without a slide.
        try {
            WatchUi.switchToView(buildSportMenu(), new SportMenuDelegate(), WatchUi.SLIDE_IMMEDIATE);
        } catch (e) {
            // Any key tries again; a second failure closes the app (storage keeps the session).
            dbg("intro menu failed");
            _fails++;
            if (_fails >= 2) {
                System.exit();
            }
            _done = false;
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        try {
            if (dc has :setAntiAlias) {
                dc.setAntiAlias(true);
            }
            draw(dc, clamp01((System.getTimer() - _start) / INTRO_MS.toFloat()));
        } catch (e) {
            dbg("intro draw failed");
        }
    }

    hidden function draw(dc as Graphics.Dc, tAll as Float) as Void {
        var t = clamp01(tAll / INTRO_PLAY);
        // Slow fade to black at the end.
        var out = easeInOut(seg(tAll, 0.86, 1.0));
        var accent = sportColor(_sport);
        var groundY = 300;
        // Ball: drops, bounces twice, then is hit away at t = 0.42.
        var hitT = 0.42;
        if (t < hitT) {
            var p = dropPos(t / hitT, groundY);
            var squash = p[2] as Float;
            // Shadow grows as the ball comes down.
            var h = (groundY - (p[1] as Numeric)) / 260.0;
            dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(S(SX), S(groundY + 14), S(22 - 12 * h), S(5 - 3 * h));
            if (squash > 0.0 && _sport != SPORT_BADMINTON) {
                // Squash on contact: a wider, flatter ball.
                var by = toN(p[1] as Numeric) + 4;
                var rx = toN(18 + 6 * squash);
                var ry = toN(18 - 6 * squash);
                dc.setColor(ballColor(_sport), Graphics.COLOR_TRANSPARENT);
                dc.fillEllipse(S(SX), S(by), S(rx), S(ry));
                if (_sport == SPORT_SQUASH) {
                    // Black ball: the light rim, then the dark body in it.
                    dc.setColor(C_SQUASH_BALL, Graphics.COLOR_TRANSPARENT);
                    dc.fillEllipse(S(SX), S(by), S(rx - 2), S(ry - 2));
                }
            } else {
                drawBall(dc, _sport, SX, p[1] as Numeric, 18, t * 6.0, PI_F / 2);
            }
        }
        // Racket swings in from the left and hits.
        var sw = seg(t, 0.22, 0.5);
        if (sw > 0.0 && sw < 1.0 && _sport != SPORT_VOLLEY) {
            var e = easeInOut(sw);
            var col = fade(C_WHITE, seg(t, 0.46, 0.5));
            drawRacket(dc, _sport, 110 + 90 * e, groundY - 70 + 20 * e, 1.5, -1.6 + 1.9 * e, col);
        }
        var fly = seg(t, hitT, 0.6);
        if (fly > 0.0 && fly < 1.0) {
            var e = easeIn(fly);
            var x = SX + 240 * e;
            var y = groundY - 30 - 300 * e;
            for (var g = 4; g >= 1; g--) {
                var eg = easeIn(clamp01(fly - g * 0.06));
                dc.setColor(fade(accent, 0.3 + g * 0.15), Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(S(SX + 240 * eg), S(groundY - 30 - 300 * eg), S(14 - g * 2));
            }
            drawBall(dc, _sport, x, y, 18 - 6 * e, 6.0 + fly * 10.0, -0.85);
            // Impact flash.
            var f = seg(fly, 0.0, 0.4);
            if (f < 1.0) {
                dc.setColor(fade(C_WHITE, f), Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(S(3));
                for (var i = 0; i < 8; i++) {
                    var a = 2.0 * PI_F * i / 8;
                    var r0 = 22 + 30 * easeOut(f);
                    var r1 = r0 + 18 * (1.0 - f);
                    dc.drawLine(S(SX + r0 * Math.cos(a)), S(groundY - 30 + r0 * Math.sin(a)),
                        S(SX + r1 * Math.cos(a)), S(groundY - 30 + r1 * Math.sin(a)));
                }
                dc.setPenWidth(S(1));
            }
        }
        // Letters pop in one by one.
        var word = ["R", "A", "L", "L", "Y"];
        var gap = 52;
        var x0 = SX - gap * 2;
        for (var i = 0; i < 5; i++) {
            var k = seg(t, 0.52 + i * 0.055, 0.68 + i * 0.055);
            if (k <= 0.0) {
                continue;
            }
            var dy = toN(40 * (1.0 - easeBack(k)));
            dc.setColor(fade(mix(accent, C_WHITE, k), out), Graphics.COLOR_TRANSPARENT);
            dc.drawText(S(x0 + i * gap), S(200 + dy), _font, word[i], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        // Underline grows from the center.
        var u = easeOut(seg(t, 0.78, 0.98));
        if (u > 0.0) {
            var w = toN(130 * u);
            dc.setColor(fade(accent, out), Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(S(SX - w), S(246), S(w * 2), S(5), S(2));
            var sk = 1.0 - u;
            dc.setColor(fade(C_SOFT, sk > out ? sk : out), Graphics.COLOR_TRANSPARENT);
            dc.drawText(S(SX), S(282), Graphics.FONT_XTINY, "SCORE KEEPER",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // [x, y, squash 0..1] of the dropping ball, k = 0..1 of the drop part.
    hidden function dropPos(k as Float, groundY as Number) as Array<Numeric> {
        var top = 40;
        if (k < 0.5) {
            var u = k / 0.5;
            return [SX, top + (groundY - top) * u * u, 0.0];
        }
        if (k < 0.58) {
            // On the ground: squash.
            var u = (k - 0.5) / 0.08;
            return [SX, groundY, Math.sin(u * PI_F).toFloat()];
        }
        // Up and down again (lower).
        var u = (k - 0.58) / 0.42;
        return [SX, groundY - 30 - 120 * 4.0 * u * (1.0 - u) * (1.0 - u * 0.25), 0.0];
    }
}

class IntroDelegate extends WatchUi.InputDelegate {
    hidden var _view as IntroView;

    function initialize(view as IntroView) {
        InputDelegate.initialize();
        _view = view;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        _view.finish();
        return true;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        _view.finish();
        return true;
    }

    // A swipe (also the edge swipe) skips too, so it never closes the app here.
    function onSwipe(evt as WatchUi.SwipeEvent) as Boolean {
        _view.finish();
        return true;
    }
}

// Sport of the last session, for the intro ball.
function lastSport() as Number {
    try {
        var v = Application.Storage.getValue("lastSport");
        if (v instanceof Number && v >= 0 && v < SPORT_COUNT) {
            return v;
        }
    } catch (e) {
        dbg("lastSport read failed");
    }
    return SPORT_PADEL;
}
