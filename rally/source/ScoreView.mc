import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Colors for AMOLED: black background (pixels off), one bright color per side.
// US blue and THEM orange are the Okabe-Ito pair: safe for red-green and blue-yellow color blindness.
// Each side also has a place (top / bottom, next to its button) and a label, so color is never the only cue.
const C_BG = 0x000000;
const C_WHITE = 0xFFFFFF;
const C_US = 0x56B4E9;
const C_THEM = 0xE69F00;
const C_SOFT = 0xC8CDD4;
const C_GRAY = 0x8A919C;
const C_CHROME = 0x5A606A;
const C_HINT = 0x8E949C;   // hint words: brighter than C_CHROME, easy to read
const C_LINE = 0x262A31;
const C_TRACK = 0x30343B;
const C_CARD = 0x111317;
const C_CARD2 = 0x1B1E23;
const C_INK = 0x000000;
const C_HEART = 0xFF5A5F;
const C_WARN = 0xFF6B6B;

const POP_MS = 540;
const FLY_MS = 620;      // a small ball flies from the button to the score
const LAND_MS = 780;     // ring around the score after the ball lands
const CARD_IN_MS = 850;  // the score card slides in after a scene
const PAGES = 6;   // Score, Court, Momentum, Match, Stats, Serve
const PAGE_BACK_MS = 10000;   // other pages go back to the Score page after this time
const MP_PULSE_MS = 7778;     // match point pulse: 7 breaths at 0.9 Hz, then it rests (battery)
const HELP_MS = 3000;         // each first-run help card stays this long
const KEY_HELP = "helpSeen";  // Storage: true after the first-run help was shown once

// Button angles on the bezel (0 = 3 o'clock, counter-clockwise). From the simulator.json button
// positions of all supported watches: UP 178-182, DOWN 206-211, BACK 327-340, START 20-33.
const ANG_UP = 180;
const ANG_DOWN = 210;
const ANG_BACK = 330;
const ANG_START = 28;

class ScoreView extends WatchUi.View {
    hidden var _game as Game;
    hidden var _page as Number = 0;
    hidden var _court as CourtPage?;
    // Point timeline of the match, made again only when the log changes.
    hidden var _tl as Array<Array<Number> > = [] as Array<Array<Number> >;
    hidden var _tlKey as Number = -1;
    // The match the timeline belongs to: a new match can start at the same rev.
    hidden var _tlMatch as Match? = null;
    // Goes up each time the timeline is made again; the stats cache follows it.
    hidden var _tlGen as Number = 0;
    hidden var _statsKey as Number = -1;
    hidden var _runs as Array<Number>? = null;
    hidden var _breaks as Array<Number>? = null;
    hidden var _pageAt as Number = 0;
    hidden var _tick as Timer.Timer?;
    hidden var _anim as Timer.Timer?;
    hidden var _animOn as Boolean = false;
    hidden var _fonts as Dictionary<Number, Graphics.VectorFont or Graphics.FontDefinition> =
        {} as Dictionary<Number, Graphics.VectorFont or Graphics.FontDefinition>;
    hidden var _upper as Array<String>;
    // Strings by resource id, loaded once: loadResource is slow and pages redraw up to 20 times a second.
    hidden var _strs as Dictionary<ResourceId, String> = {} as Dictionary<ResourceId, String>;
    // Fitted text by y: [text, font, width, fitted font, fitted text]. Text is measured again only when it changes.
    hidden var _fits as Dictionary<Number, Array> = {} as Dictionary<Number, Array>;
    // Last pill: [text, font, room, fitted font, fitted text, pill width].
    hidden var _pillFit as Array? = null;
    // Last footer text and its width.
    hidden var _footText as String = "";
    hidden var _footW as Number = 0;
    // Score page header and finished sets, made again only when the match or its log changes.
    hidden var _headMatch as Match? = null;
    hidden var _headRev as Number = -1;
    hidden var _headN as Number = -1;
    hidden var _head as String = "";
    hidden var _hist as String = "";
    // Activity info: read at most once per second (the values change once per second), not by every part.
    hidden var _frame as Number = 0;
    hidden var _infoAt as Number = -1;
    hidden var _info as Activity.Info? = null;
    // When the running one-shot anim timer fires (valid while _animOn).
    hidden var _animDue as Number = 0;
    // Match point pulse: it starts again after every point and rests after MP_PULSE_MS.
    hidden var _mpMatch as Match? = null;
    hidden var _mpRev as Number = -1;
    hidden var _mpSince as Number = 0;
    // eventTitle() result for [match, rev, overlay event, overlay side].
    hidden var _evKey as Array? = null;
    hidden var _ev as Array = [] as Array;
    // Fitted text that moves (scene title, overlay title): [text, font, width, fitted font, fitted text] by slot.
    hidden var _moveFits as Dictionary<Number, Array> = {} as Dictionary<Number, Array>;
    // Result screen header and set scores, made again only when the match or its log changes.
    hidden var _resMatch as Match? = null;
    hidden var _resRev as Number = -1;
    hidden var _resN as Number = -1;
    hidden var _resHead as String = "";
    hidden var _resSets as String = "";
    // Average point time and the point time list it was made from.
    hidden var _avgSrc as Array<Number>? = null;
    hidden var _avgN as Number = -1;
    hidden var _avg as Number = -1;

    function initialize(game as Game) {
        View.initialize();
        _game = game;
        _upper = [] as Array<String>;
        var ids = sportUpperIds();
        for (var i = 0; i < ids.size(); i++) {
            _upper.add(rs(ids[i]));
        }
        _hintUndo = rs(Rez.Strings.HintUndo);
        _hintMenu = rs(Rez.Strings.HintMenu);
        // Same test as ScoreDelegate: no UP and DOWN buttons, so a tap scores.
        try {
            var ds = System.getDeviceSettings();
            if (ds.isTouchScreen && (ds has :inputButtons)) {
                _touchOnly = (ds.inputButtons & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) == 0;
            }
        } catch (e) {
            dbg("input check failed");
        }
    }

    // Touch-only watch (Venu, vivoactive): no UP / DOWN arcs, a "+1" cue in each half instead.
    hidden var _touchOnly as Boolean = false;

    function onShow() as Void {
        note("ScoreView.onShow");
        if (!_helpChecked) {
            _helpChecked = true;
            startHelp();
        }
        prebuildSprites(_game.sport);
        try {
            if (_tick == null) {
                _tick = new Timer.Timer();
            } else {
                (_tick as Timer.Timer).stop();
            }
            (_tick as Timer.Timer).start(method(:onTick), 1000, true);
        } catch (e) {
            dbg("tick start failed");
        }
    }

    function onHide() as Void {
        note("ScoreView.onHide");
        _game.flush();
        try {
            if (_tick != null) {
                (_tick as Timer.Timer).stop();
            }
            if (_anim != null) {
                (_anim as Timer.Timer).stop();
            }
        } catch (e) {
            dbg("timer stop failed");
        }
        _animOn = false;
    }

    hidden var _ticks as Number = 0;

    function onTick() as Void {
        _ticks += 1;
        var now = System.getTimer();
        // Save only when no animation runs: a flash write can drop frames.
        // But never wait long: a crash must not lose the last points.
        if ((!animBusy(now) && now - _game.popAt > 2000) || _game.flushDue(now)) {
            _game.flush();
        }
        _game.checkRecording(now);
        if (DEBUG && _ticks % 30 == 0) {
            dbg("alive tick " + _ticks);
        }
        if (_page != 0 && now - _pageAt > PAGE_BACK_MS) {
            _page = 0;
            _static = false;
        }
        var mode = dispMode();
        if (mode == DM_OFF) {
            // Screen off: save only, draw nothing.
            return;
        }
        if (mode == DM_LOW) {
            // Low power: the score moves a little once a minute (AMOLED burn-in), else it stays.
            if (System.getClockTime().min == _lpMin) {
                return;
            }
        } else if (_static) {
            // Nothing on this screen changes by itself (result after confetti, Match page).
            return;
        }
        WatchUi.requestUpdate();
    }

    // AMOLED display modes (System.DisplayMode values; numbers, so older watches need no symbol).
    hidden const DM_LOW = 1;
    hidden const DM_OFF = 2;
    // True when the last frame showed a screen that does not change by itself.
    hidden var _static as Boolean = false;
    // Minute of the last low power frame.
    hidden var _lpMin as Number = -1;

    // 0 = on, DM_LOW, DM_OFF. Watches without getDisplayMode are always on.
    hidden function dispMode() as Number {
        if (System has :getDisplayMode) {
            try {
                return System.getDisplayMode() as Number;
            } catch (e) {
                dbg("display mode failed");
            }
        }
        return 0;
    }

    // Low power (always-on AMOLED): only the score in gray, no arcs, fills or animations.
    // It moves by 2 px each minute, so the same pixels do not stay lit.
    hidden function drawLowPower(dc as Graphics.Dc) as Void {
        var mi = System.getClockTime().min;
        _lpMin = mi;
        var dx = (mi % 3 - 1) * 2;
        var dy = ((mi / 3) % 3 - 1) * 2;
        var m = _game.match;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        for (var i = 0; i < 2; i++) {
            var side = i == 0 ? US : THEM;
            var big = m.over != 0 ? (side == US ? m.sa : m.sb).toString() : m.pointLabel(side);
            var small = m.usesGames() ? (side == US ? m.ga : m.gb) : (side == US ? m.sa : m.sb);
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            dText(dc, SX + dx, rowY(side) + dy, labelFont(big, 96), big, just);
            if (m.over == 0) {
                dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
                dText(dc, SX + 128 + dx, rowY(side) + dy, numFont(44), small.toString(), just);
            }
        }
    }

    // ---- first-run help ----

    hidden var _helpChecked as Boolean = false;
    hidden var _help as String? = null;
    hidden var _help2 as String? = null;
    hidden var _helpUntil as Number = 0;
    // [text, font 1, line 1, font 2 or null, line 2, card width]
    hidden var _helpFit as Array? = null;

    // The very first time a score page opens: how to score (3 s), then on button watches
    // "Hold UP: more pages" (3 s). Once per install (Storage KEY_HELP).
    hidden function startHelp() as Void {
        if (!firstRunHelpOn()) {
            return;
        }
        try {
            if (Application.Storage.getValue(KEY_HELP) != null) {
                return;
            }
            Application.Storage.setValue(KEY_HELP, true);
        } catch (e) {
            dbg("help storage failed");
            return;
        }
        _help = rs(_touchOnly ? Rez.Strings.HelpTap : Rez.Strings.HelpKeys);
        _help2 = _touchOnly ? null : rs(Rez.Strings.HoldMorePages);
        _helpUntil = System.getTimer() + HELP_MS;
    }

    // The help text to show now, or null. Moves on to the second card when the first ends.
    hidden function helpNow(now as Number) as String? {
        if (_help != null && now >= _helpUntil) {
            _help = _help2;
            _help2 = null;
            _helpUntil = now + HELP_MS;
        }
        return _help;
    }

    // The help card: one or two lines (split at the " · " nearest the middle) on a dark card.
    hidden function drawHelp(dc as Graphics.Dc, cx as Number, y as Number, text as String) as Void {
        var hf = _helpFit;
        if (hf == null || !(hf[0] as String).equals(text)) {
            var lines = splitHelp(text);
            var room = S(300 - 28);
            var a = fitText(dc, lines[0], Graphics.FONT_XTINY, room, 14);
            var w = textW(dc, a[1] as String, a[0] as Graphics.FontType);
            var b = [null, ""] as Array;
            if (lines.size() > 1) {
                b = fitText(dc, lines[1], Graphics.FONT_XTINY, room, 14);
                var w2 = textW(dc, b[1] as String, b[0] as Graphics.FontType);
                w = w2 > w ? w2 : w;
            }
            hf = [text, a[0], a[1], b[0], b[1], w + 28];
            _helpFit = hf;
        }
        var fh = (Graphics.getFontHeight(Graphics.FONT_XTINY) / gK).toNumber();
        var two = hf[3] != null;
        var h = (two ? 2 * fh : fh) + 16;
        var w = hf[5] as Number;
        dc.setColor(C_CARD2, Graphics.COLOR_TRANSPARENT);
        fRound(dc, cx - w / 2, y - h / 2, w, h, 18);
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        if (two) {
            dText(dc, cx, y - fh / 2, hf[1] as Graphics.FontType, hf[2] as String, just);
            dText(dc, cx, y + fh / 2, hf[3] as Graphics.FontType, hf[4] as String, just);
        } else {
            dText(dc, cx, y, hf[1] as Graphics.FontType, hf[2] as String, just);
        }
    }

    hidden function splitHelp(text as String) as Array<String> {
        var best = -1;
        var bestD = 99999;
        var off = 0;
        var n = text.length();
        while (off < n) {
            var i = text.substring(off, n).find(" · ");
            if (i == null) {
                break;
            }
            var pos = off + i;
            var d = (pos * 2 - n).abs();
            if (d < bestD) {
                bestD = d;
                best = pos;
            }
            off = pos + 3;
        }
        if (best < 0) {
            return [text];
        }
        return [text.substring(0, best) as String, text.substring(best + 3, n) as String];
    }

    function onAnim() as Void {
        _animOn = false;
        _animDue = 0;
        WatchUi.requestUpdate();
    }

    // Any button: back to the Score page.
    function wake() as Void {
        _page = 0;
    }

    // Called by the delegate after every score change.
    function changed() as Void {
        _page = 0;
        WatchUi.requestUpdate();
    }

    function movePage(step as Number) as Void {
        _page = (_page + step + PAGES) % PAGES;
        _pageAt = System.getTimer();
        WatchUi.requestUpdate();
    }

    // The page on screen (0 = Score). The delegate needs it: BACK on another page only goes back.
    function page() as Number {
        return _page;
    }

    // ---- drawing ----

    function onUpdate(dc as Graphics.Dc) as Void {
        try {
            draw(dc);
        } catch (e) {
            // Never leave a broken screen: show the plain score.
            gSprDefer = false;
            dbg("onUpdate failed");
            try {
                dc.setColor(C_WHITE, C_BG);
                dc.clear();
                var m = _game.match;
                dText(dc, SX, SY, Graphics.FONT_LARGE, m.pointLabel(US) + " - " + m.pointLabel(THEM), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            } catch (e2) {
                dbg("fallback draw failed");
            }
        }
    }

    hidden function draw(dc as Graphics.Dc) as Void {
        _frame += 1;
        buildWantedSprite();
        gSprDefer = true;
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        var mode = dispMode();
        if (mode != 0) {
            // Low power: minimal score; off: nothing. No anim timers in both.
            if (mode == DM_LOW) {
                drawLowPower(dc);
            }
            _static = false;
            gSprDefer = false;
            return;
        }
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var accent = sportColor(_game.sport);
        var now = System.getTimer();
        var fx = _game.fx;
        if (_page == 0) {
            if (fx.active(now) && (_game.match.over != 0 || (_game.overlayEv != 0 && now < _game.overlayUntil))) {
                drawScene(dc, now);
            } else if (_game.match.over != 0) {
                drawResult(dc, accent, now);
            } else if (_game.overlayEv != 0 && now < _game.overlayUntil) {
                drawOverlay(dc, now);
            } else {
                drawScore(dc, accent);
            }
        } else if (_page == 1) {
            if (_court == null) {
                _court = new CourtPage(_game.sport);
            }
            (_court as CourtPage).draw(dc, _game, now, _pageAt, txtFont(40));
        } else if (_page == 2) {
            drawMomentum(dc, _game, timeline(), now, _pageAt);
        } else if (_page == 3) {
            drawMatch(dc, accent);
        } else if (_page == 5) {
            drawServeStats(dc, accent);
        } else {
            drawStats(dc, accent, now);
        }
        drawDots(dc);
        _static = _page == 3 || _page == 5 || (_page == 0 && _game.match.over != 0 && !fx.active(now) && !fx.busy(now) && !fx.confetti(now));
        scheduleAnim(now);
        gSprDefer = false;
        if (gSprWant.size() > 0) {
            WatchUi.requestUpdate();
        }
    }

    // A point pop, a scene, confetti or the card slide is running.
    hidden function animBusy(now as Number) as Boolean {
        return (_game.popSide >= 0 && now - _game.popAt < popDelay() + POP_MS + LAND_MS)
            || _game.fx.busy(now)
            || (_game.overlayEv != 0 && now < cardStart() + CARD_IN_MS);
    }

    hidden function scheduleAnim(now as Number) as Void {
        var busy = animBusy(now);
        // Toast and overlay end on time, not only at the next 1 s tick.
        var wait = FRAME_MS;
        if (!busy && _page == 0 && matchPointSide() != -2 && !pulseResting(now)) {
            // The match point pulse is slow: fewer frames save battery. It rests after a few breaths.
            busy = true;
            wait = 200;
        }
        if (!busy && _page != 0 && _page != 3 && _page != 5 && animEnabled()) {
            // Court, Momentum and Stats move: smooth while the page comes in, then calmer.
            // These pages go back to the Score page by themselves, so this does not run long.
            busy = true;
            wait = now - _pageAt < 1400 ? FRAME_MS : (_page == 1 ? 66 : 100);
        }
        if (!busy) {
            var ends = [] as Array<Number>;
            if (_game.toastText != null && now < _game.toastUntil) {
                ends.add(_game.toastUntil - now);
            }
            if (_game.overlayEv != 0 && now < _game.overlayUntil) {
                ends.add(_game.overlayUntil - now);
            }
            if (_help != null) {
                ends.add(_helpUntil - now);
            }
            if (ends.size() == 0) {
                return;
            }
            wait = ends[0];
            if (ends.size() > 1 && ends[1] < wait) {
                wait = ends[1];
            }
            wait += 20;
            if (wait > 1000) {
                // The 1 s tick will redraw before.
                return;
            }
        }
        if (wait < FRAME_MS) {
            // Very short timers are not safe on all watches.
            wait = FRAME_MS;
        }
        // A running timer that fires later (e.g. 200 ms pulse) must not hold back a sooner frame.
        var due = now + wait;
        if (_animOn && due >= _animDue) {
            return;
        }
        try {
            if (_anim == null) {
                _anim = new Timer.Timer();
            } else if (_animOn) {
                (_anim as Timer.Timer).stop();
            }
            (_anim as Timer.Timer).start(method(:onAnim), wait, false);
            _animOn = true;
            _animDue = due;
        } catch (e) {
            dbg("anim start failed");
        }
    }

    hidden function timeline() as Array<Array<Number> > {
        var m = _game.match;
        var key = m.rev * 4 + m.over;
        if (key != _tlKey || m != _tlMatch) {
            // Free the old timeline first: old and new together can be ~160 KB on a long match.
            _tl = [] as Array<Array<Number> >;
            _tl = m.timeline();
            _tlKey = key;
            _tlMatch = m;
            _tlGen++;
        }
        return _tl;
    }

    // ---- score page ----

    // Us at the bottom (near side, DOWN button), them at the top (far side, UP button).
    hidden function rowY(side as Number) as Number {
        return side == US ? 322 : 200;
    }

    // Side at match point: US, THEM, 2 for both, -2 for nobody (or animations off).
    hidden function matchPointSide() as Number {
        var m = _game.match;
        if (m.over != 0 || !animEnabled()) {
            return -2;
        }
        var up = m.peek(US) == EV_MATCH;
        var down = m.peek(THEM) == EV_MATCH;
        if (up && down) {
            return 2;
        }
        return up ? US : (down ? THEM : -2);
    }

    // The number pop waits for the flying ball.
    hidden function popDelay() as Number {
        return animEnabled() ? FLY_MS : 0;
    }

    // When the score card starts: after the scene, if one played.
    hidden function cardStart() as Number {
        var fx = _game.fx;
        return fx.scene >= 0 ? fx.at + fx.dur : _game.popAt;
    }

    hidden function drawScore(dc as Graphics.Dc, accent as Number) as Void {
        var m = _game.match;
        var cx = SX;
        var now = System.getTimer();

        // Hint words first (copied from bitmaps, opaque), then the pulse ring and the arcs on top.
        drawHintTexts(dc);
        drawPulse(dc, now);
        drawHints(dc);

        // Header: sport, match number in this session, set.
        // From the 2nd match on, the match number takes the place of the sport name (the line is short here).
        if (_headMatch != m || _headRev != m.rev || _headN != _game.results.size()) {
            var head = _game.results.size() > 0 ? rs(Rez.Strings.MatchShort) + _game.matchNumber() : _upper[_game.sport];
            var setName = setsAreGames(_game.sport) ? Rez.Strings.GameUp : Rez.Strings.SetUp;
            var setPart = rs(setName) + " " + m.setNumber();
            _head = head + " · " + setPart;
            if (dc.getTextWidthInPixels(_head, headFont(dc)) > S(rowWidth(54, 44))) {
                // Still too long in the header font: the set number matters more than the name.
                _head = setPart;
            }
            _hist = m.lastSets(4);
            _headMatch = m;
            _headRev = m.rev;
            _headN = _game.results.size();
        }
        var hist = _hist;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 54, headFont(dc), _head, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Time of day at the very top: players watch the end of the court time.
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 24, Graphics.FONT_XTINY, dayTime(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Second line: tiebreak rule, or finished sets, or the clock.
        if (m.isTiebreak()) {
            var tb = m.isSuperTiebreak() ? Rez.Strings.SuperTiebreak : Rez.Strings.Tiebreak;
            dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
            fitDraw(dc, cx, 86, Graphics.FONT_XTINY, rs(tb), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
            fitDraw(dc, cx, 84, Graphics.FONT_TINY, hist.length() > 0 ? hist : clockText(),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // First-run help (drawn after the rows), else the toast, else the banner (match point, set point, deuce ...).
        var help = helpNow(now);
        if (help != null) {
            // drawn below
        } else if (_game.toastText != null && now < _game.toastUntil) {
            pill(dc, cx, 130, _game.toastText as String, _game.toastColor, false);
        } else {
            var bn = _game.banner();
            if (bn != null) {
                pill(dc, cx, 130, bn[0] as String, bn[1] as Number, bn[2] as Boolean);
            } else if (!_game.recordingOk) {
                // Stays until the recording runs again.
                pill(dc, cx, 130, rs(Rez.Strings.NoRecording), C_WARN, false);
            }
        }

        // Two rows in the same order as the buttons: UP = them (top, far side of the court), DOWN = us (bottom).
        var base = 116;
        var sizeA = base;
        var sizeB = base;
        var colA = C_US;
        var colB = C_THEM;
        var t = now - _game.popAt - popDelay();
        if (_game.popSide >= 0 && t >= 0 && t < POP_MS + LAND_MS) {
            // Ring around the score where the ball landed.
            var lk = t.toFloat() / (POP_MS + LAND_MS);
            var ly = rowY(_game.popSide);
            var lc = _game.popSide == US ? C_US : C_THEM;
            dc.setColor(fade(lc, lk), Graphics.COLOR_TRANSPARENT);
            pen(dc, 3);
            var e = easeOut(lk);
            var kind = _game.popKind;
            if (kind == 1) {
                // Burst: short rays out of the number.
                for (var i = 0; i < 10; i++) {
                    var a = i * 0.628;
                    var r0 = 50 + 28 * e;
                    var r1 = r0 + 12 * (1.0 - lk);
                    dLine(dc, cx + r0 * 1.25 * Math.cos(a), ly + r0 * Math.sin(a), cx + r1 * 1.25 * Math.cos(a), ly + r1 * Math.sin(a));
                }
            } else {
                // Small enough to stay off the US / THEM label at the left.
                dc.drawEllipse(S(cx), S(ly), S(60 + 24 * e), S(36 + 18 * e));
                if (kind == 2 && lk > 0.25) {
                    // Second, later ring: a ripple.
                    var e2 = easeOut((lk - 0.25) / 0.75);
                    dc.drawEllipse(S(cx), S(ly), S(52 + 28 * e2), S(30 + 18 * e2));
                }
            }
            pen(dc, 1);
        }
        if (_game.popSide >= 0 && t >= 0 && t < POP_MS) {
            var k = 1.0 - t.toFloat() / POP_MS;
            // Steps of 8 px, so only a few font sizes are created.
            var grow = ((base * 0.22 * k * k) / 8).toNumber() * 8;
            if (_game.popSide == US) {
                sizeA += grow;
                colA = C_WHITE;
            } else {
                sizeB += grow;
                colB = C_WHITE;
            }
        }
        drawRow(dc, cx, rowY(US), US, sizeA, colA);
        drawRow(dc, cx, rowY(THEM), THEM, sizeB, colB);
        drawCues(dc);
        if (help != null) {
            drawHelp(dc, cx, 130, help);
        }
        drawFly(dc, cx, now);

        // Divider (centered), and the name of the small column under its lower number (no pill can cover it there).
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        fRound(dc, cx - 150, 260, 300, 3, 1);
        var colName = m.usesGames() || setsAreGames(_game.sport) ? Rez.Strings.GamesSmall : Rez.Strings.SetsSmall;
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        // It ends left of the UNDO word and its arc (inner radius about 190 here), and starts right of the big number.
        // A watch without radial text or vector fonts draws no UNDO word, and has no small font for "games": it gets the free space.
        var words = (dc has :drawRadialText) && numFont(22) instanceof Graphics.VectorFont;
        drawFit(dc, cx + (words ? 94 : 100), rowY(US) + 44, Graphics.FONT_XTINY, rs(colName), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, words ? 70 : 118);

        // Heart rate and activity time.
        drawFooter(dc, cx, 404, m.isTiebreak() || hist.length() > 0);
    }

    hidden var _dayMin as Number = -1;
    hidden var _dayText as String = "";

    // Made once a minute, not on every frame.
    hidden function dayTime() as String {
        if (screensFakeActivity() != null) {
            return hourText(18, 42);   // store pictures
        }
        var t = System.getClockTime();
        var min = t.hour * 60 + t.min;
        if (min != _dayMin) {
            _dayMin = min;
            _dayText = hourText(t.hour, t.min);
        }
        return _dayText;
    }

    hidden var _headFont as Graphics.FontType? = null;

    // One header font for all sports on this watch: the font in which the longest header
    // ("VOLLEYBALL · SET 5") fits, so the header does not change size from sport to sport.
    hidden function headFont(dc as Graphics.Dc) as Graphics.FontType {
        var f = _headFont;
        if (f == null) {
            var longest = "";
            var lw = -1;
            for (var i = 0; i < _upper.size(); i++) {
                var t = _upper[i] + " · " + rs(setsAreGames(i) ? Rez.Strings.GameUp : Rez.Strings.SetUp) + " 5";
                var w = dc.getTextWidthInPixels(t, Graphics.FONT_XTINY);
                if (w > lw) {
                    lw = w;
                    longest = t;
                }
            }
            f = fitText(dc, longest, Graphics.FONT_XTINY, S(rowWidth(54, 44)), 16)[0] as Graphics.FontType;
            _headFont = f;
        }
        return f;
    }

    // One score row: label and serve at the left, big points, games (padel) or sets at the right.
    hidden function drawRow(dc as Graphics.Dc, cx as Number, y as Number, side as Number,
            size as Number, color as Number) as Void {
        var m = _game.match;
        var sideColor = side == US ? C_US : C_THEM;
        var lx = cx - 116;
        dc.setColor(sideColor, Graphics.COLOR_TRANSPARENT);
        dText(dc, lx, y - 20, Graphics.FONT_XTINY, rs(teamName(m, side)), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (m.serve == side && m.over == 0) {
            var courtSide = m.serveSide();
            // Match keeps "R" / "L" as codes; the screen shows the word of the language ("" = no side).
            if (courtSide.equals("R")) {
                courtSide = rs(Rez.Strings.SideR);
            } else if (courtSide.equals("L")) {
                courtSide = rs(Rez.Strings.SideL);
            }
            if (_game.sport == SPORT_SQUASH) {
                // Squash: the server picks the box, or the picked box is unknown. No right/left here
                // (the court page says "server picks" or "switch").
                courtSide = "";
            }
            var dx = courtSide.length() > 0 ? -12 : 0;
            fCirc(dc, lx + dx, y + 18, 8);
            if (courtSide.length() > 0) {
                dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
                dText(dc, lx + 14, y + 18, Graphics.FONT_XTINY, courtSide, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        var label = m.pointLabel(side);
        dText(dc, cx, y, labelFont(label, size), label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var small = m.usesGames() ? (side == US ? m.ga : m.gb) : (side == US ? m.sa : m.sb);
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx + 128, y, numFont(50), small.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Arcs on the bezel next to the real buttons (the words come from drawHintTexts).
    // Touch-only watches have no UP / DOWN buttons: no arcs there.
    hidden function drawHints(dc as Graphics.Dc) as Void {
        if (_game.match.over == 0 && !_touchOnly) {
            hint(dc, ANG_UP, C_THEM);
            hint(dc, ANG_DOWN, C_US);
        }
        hint(dc, ANG_BACK, C_CHROME);
        hint(dc, ANG_START, C_CHROME);
    }

    // The hint words of drawHints. Radial text with a vector font is slow, and the score page
    // redraws at up to 20 fps after a press: each word is drawn once into a small bitmap, then copied.
    hidden function drawHintTexts(dc as Graphics.Dc) as Void {
        if (!(dc has :drawRadialText)) {
            return;
        }
        if (_game.match.over == 0 && !_touchOnly) {
            hintText(dc, ANG_UP, C_THEM, "+1", Graphics.RADIAL_TEXT_DIRECTION_CLOCKWISE);
            hintText(dc, ANG_DOWN, C_US, "+1", Graphics.RADIAL_TEXT_DIRECTION_COUNTER_CLOCKWISE);
        }
        // Nothing to undo: BACK opens the menu, like START. One "MENU" word (at START) is enough.
        if (_game.match.canUndo()) {
            hintText(dc, ANG_BACK, C_HINT, _hintUndo, Graphics.RADIAL_TEXT_DIRECTION_COUNTER_CLOCKWISE);
        }
        hintText(dc, ANG_START, C_HINT, _hintMenu, Graphics.RADIAL_TEXT_DIRECTION_CLOCKWISE);
    }

    hidden var _hintUndo as String = "";
    hidden var _hintMenu as String = "";
    // By angle: [x, y, bitmap, text] (or [text] when no bitmap can be made). No key string per frame.
    hidden var _hintBmps as Dictionary<Number, Array> = {} as Dictionary<Number, Array>;

    hidden function hintText(dc as Graphics.Dc, angle as Number, color as Number, text as String, dir as Graphics.RadialTextDirection) as Void {
        var e = _hintBmps.get(angle);
        if (e == null || !(e[e.size() - 1] as String).equals(text)) {
            e = makeHintBitmap(dc, angle, color, text, dir);
            e.add(text);
            _hintBmps.put(angle, e);
        }
        if (e.size() == 4) {
            var b = (e[2] as Graphics.BufferedBitmapReference).get();
            if (b != null) {
                dc.drawBitmap(e[0] as Number, e[1] as Number, b);   // real pixels
                return;
            }
            _hintBmps.remove(angle);
        }
        // No bitmap: draw it directly, as before.
        var cx = SX;
        var f = numFont(22);
        if (f instanceof Graphics.VectorFont) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawRadialText(S(cx), S(SY), f, text, Graphics.TEXT_JUSTIFY_CENTER, angle, S(cx - 26), dir);
        }
    }

    // [x, y, bitmap] of a hint word on a black background, or [] if it cannot be made.
    hidden function makeHintBitmap(dc as Graphics.Dc, angle as Number, color as Number, text as String, dir as Graphics.RadialTextDirection) as Array {
        try {
            var f = numFont(22);
            if (!(f instanceof Graphics.VectorFont)) {
                return [];
            }
            var cx = dc.getWidth() / 2;    // real pixels: the bitmap is not scaled
            var cy = dc.getHeight() / 2;
            var rr = S(SX - 26);
            var half = dc.getTextWidthInPixels(text, f) / 2.0 / rr + 0.12;   // radians, with a margin
            var fh = dc.getFontHeight(f);
            var x0 = 9999;
            var y0 = 9999;
            var x1 = -9999;
            var y1 = -9999;
            var a = Math.toRadians(angle);
            for (var i = 0; i <= 8; i++) {
                var t = a - half + 2 * half * i / 8.0;
                for (var k = -1; k <= 1; k += 2) {
                    var rad = rr + k * (fh / 2 + 4);
                    var px = toN(cx + rad * Math.cos(t));
                    var py = toN(cy - rad * Math.sin(t));
                    x0 = px < x0 ? px : x0;
                    y0 = py < y0 ? py : y0;
                    x1 = px > x1 ? px : x1;
                    y1 = py > y1 ? py : y1;
                }
            }
            var ref = Graphics.createBufferedBitmap({ :width => x1 - x0 + 1, :height => y1 - y0 + 1 });
            // get() can be null (graphics pool full): a null call would end the app, so check it.
            var bmp = ref.get();
            if (!(bmp instanceof Graphics.BufferedBitmap)) {
                return [];
            }
            var bdc = bmp.getDc();
            bdc.setColor(C_BG, C_BG);
            bdc.clear();
            if (bdc has :setAntiAlias) {
                bdc.setAntiAlias(true);
            }
            bdc.setColor(color, Graphics.COLOR_TRANSPARENT);
            bdc.drawRadialText(cx - x0, cy - y0, f, text, Graphics.TEXT_JUSTIFY_CENTER, angle, rr, dir);
            return [x0, y0, ref];
        } catch (e) {
            dbg("hint bitmap failed");
            return [];
        }
    }

    hidden function hint(dc as Graphics.Dc, angle as Number, color as Number) as Void {
        var cx = SX;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (dc has :drawArc) {
            pen(dc, 8);
            dc.drawArc(S(cx), S(SY), S(cx - 5), Graphics.ARC_COUNTER_CLOCKWISE, angle - 11, angle + 11);
            pen(dc, 1);
        }
    }

    // [text, font, fitted text] of the row cue, fitted once.
    hidden var _cueFit as Array? = null;

    // A faint "+1" at the left of each score row: on touch-only watches (tap the row), or where
    // the "+1" words cannot be drawn on the bezel (no vector font).
    hidden function drawCues(dc as Graphics.Dc) as Void {
        if (_game.match.over != 0) {
            return;
        }
        if (!_touchOnly && (dc has :drawRadialText) && numFont(22) instanceof Graphics.VectorFont) {
            return;
        }
        // No word like "TAP" here: it does not fit in most languages.
        var text = "+1";
        var cf = _cueFit;
        if (cf == null || !(cf[0] as String).equals(text)) {
            // At most 70 px: it ends left of the US / THEM label and the serve dot.
            var ft = fitText(dc, text, Graphics.FONT_XTINY, S(70), 14);
            cf = [text, ft[0], ft[1]];
            _cueFit = cf;
        }
        for (var i = 0; i < 2; i++) {
            var side = i == 0 ? US : THEM;
            var y = rowY(side);
            var x = SX - rowWidth(y, 0) / 2 + 12;
            dc.setColor(fade(side == US ? C_US : C_THEM, 0.4), Graphics.COLOR_TRANSPARENT);
            dText(dc, x, y, cf[1] as Graphics.FontType, cf[2] as String, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // A string resource, loaded once and kept.
    hidden function rs(id as ResourceId) as String {
        var v = _strs.get(id);
        if (v == null) {
            v = str(id);
            _strs.put(id, v);
        }
        return v;
    }

    // Like drawFit, but the fitted font and text are kept by y: the same text is not measured again.
    // Use it only at a fixed y (moving text would fill the cache).
    hidden function fitDraw(dc as Graphics.Dc, x as Number, y as Number, font as Graphics.FontType, text as String,
            justify as Number) as Void {
        var w = rowWidth(y, 44);
        var e = _fits.get(y);
        if (e == null || !(e[0] as String).equals(text) || e[1] != font || e[2] != w) {
            var ft = fitText(dc, text, font, S(w), 16);
            e = [text, font, w, ft[0], ft[1]];
            if (_fits.size() > 16) {
                _fits = {} as Dictionary<Number, Array>;
            }
            _fits.put(y, e);
        }
        dText(dc, x, y, e[3] as Graphics.FontType, e[4] as String, justify);
    }

    // drawFit for text that moves: the fit is kept by slot and made again only when the text,
    // font or free width changes (the width changes only while the text slides).
    hidden function drawFitMoving(dc as Graphics.Dc, slot as Number, x as Number, y as Number, font as Graphics.FontType,
            text as String, justify as Number, maxW as Number) as Void {
        var w = rowWidth(y, 44);
        if (maxW > 0 && maxW < w) {
            w = maxW;
        }
        var e = _moveFits.get(slot);
        if (e == null || !(e[0] as String).equals(text) || e[1] != font || e[2] != w) {
            var ft = fitText(dc, text, font, S(w), 16);
            e = [text, font, w, ft[0], ft[1]];
            _moveFits.put(slot, e);
        }
        dText(dc, x, y, e[3] as Graphics.FontType, e[4] as String, justify);
    }

    // Activity info, read at most once per second.
    hidden function actInfo() as Activity.Info? {
        var now = System.getTimer();
        if (_infoAt < 0 || now - _infoAt >= 1000) {
            _info = Activity.getActivityInfo();
            _infoAt = now;
        }
        return _info;
    }

    // ---- game / set won card (does not block input) ----

    // [title, us number, them number] of the game / set / match just won.
    hidden function eventTitle() as Array {
        var g = _game;
        var m = g.match;
        var key = _evKey;
        if (key == null || key[0] != m || key[1] != m.rev || key[2] != g.overlayEv || key[3] != g.overlaySide) {
            _ev = makeEventTitle();
            _evKey = [m, m.rev, g.overlayEv, g.overlaySide];
        }
        return _ev;
    }

    hidden function makeEventTitle() as Array {
        var g = _game;
        var m = g.match;
        var side = m.over != 0 ? (m.over == 1 ? US : THEM) : g.overlaySide;
        var who = rs(side == US ? Rez.Strings.Us : Rez.Strings.Them);
        if (m.over != 0) {
            return [rs(m.over == 1 ? Rez.Strings.YouWon : Rez.Strings.YouLost), m.sa, m.sb];
        }
        if (g.overlayEv == EV_SET && m.sets.size() > 0) {
            var setName = setsAreGames(g.sport) ? Rez.Strings.GameUp : Rez.Strings.SetUp;
            var last = m.sets[m.sets.size() - 1];
            return [rs(setName) + " " + m.sets.size() + " · " + who, last[0], last[1]];
        }
        return [rs(Rez.Strings.GameUp) + " · " + who, m.ga, m.gb];
    }

    // A win scene: the animation, the title on top, the score at the bottom.
    hidden function drawScene(dc as Graphics.Dc, now as Number) as Void {
        var fx = _game.fx;
        try {
            fx.draw(dc, now);
        } catch (e) {
            dbg("fx draw failed");
            fx.stop();
        }
        var cx = SX;
        var info = eventTitle();
        var color = fx.side == US ? C_US : C_THEM;
        var k = easeOut(seg(now - fx.at, 0, 300));
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        drawFitMoving(dc, 1, cx, toN(84 - 20 * (1.0 - k)), txtFont(36), fx.title != null ? fx.title as String : info[0] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 0);
        if (_game.match.over == 0 && _game.overlayEnds) {
            // Change ends must be seen at once, not only after the scene.
            pill(dc, cx, 132, rs(Rez.Strings.ChangeEnds), C_WHITE, true);
        }
        var y = toN(388 + 20 * (1.0 - k));
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx - 18, y, numFont(48), (info[1] as Number).toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, y, txtFont(34), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx + 18, y, numFont(48), (info[2] as Number).toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Small ball from the pressed button to the score, with a tail.
    hidden function drawFly(dc as Graphics.Dc, cx as Number, now as Number) as Void {
        if (_game.popSide < 0 || !animEnabled()) {
            return;
        }
        var t = now - _game.popAt;
        if (t < 0 || t >= FLY_MS) {
            return;
        }
        var side = _game.popSide;
        var a = (side == US ? ANG_DOWN : ANG_UP) * PI_F / 180.0;
        var x0 = cx + 196 * Math.cos(a);
        var y0 = cx - 196 * Math.sin(a);
        var x1 = cx;
        var y1 = rowY(side);
        var col = side == US ? C_US : C_THEM;
        for (var g = 4; g >= 0; g--) {
            var k = easeInOut(clamp01((t - g * 22) / FLY_MS.toFloat()));
            // Arc: up from the straight line.
            var p = flyPos(x0, y0, x1, y1, k);
            var x = p[0];
            var y = p[1];
            if (g > 0) {
                dc.setColor(fade(col, 0.3 + g * 0.15), Graphics.COLOR_TRANSPARENT);
                fCirc(dc, x, y, 9 - g * 1.4);
            } else {
                var q = flyPos(x0, y0, x1, y1, clamp01(k + 0.05));
                var nx = q[0];
                var ny = q[1];
                var ang = (nx == x && ny == y) ? 0.0 : Math.atan2(ny - y, nx - x).toFloat();
                drawBall(dc, _game.sport, x, y, 11, (k * 9.0).toFloat(), ang);
            }
        }
    }

    // Where the ball is at k (0..1) on its way to the score. The path changes on every point:
    // 0 arc, 1 flat fast drive, 2 curve through the middle, 3 high lob.
    hidden function flyPos(x0 as Numeric, y0 as Numeric, x1 as Numeric, y1 as Numeric, k as Float) as Array<Float> {
        var kind = _game.popKind;
        if (kind == 1) {
            k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k);
        }
        var x = x0 + (x1 - x0) * k;
        var y = y0 + (y1 - y0) * k;
        var hump = 4.0 * k * (1.0 - k);
        if (kind == 0) {
            y -= 70 * hump;
        } else if (kind == 2) {
            x -= 120 * hump;
        } else if (kind == 3) {
            y -= 150 * hump;
        }
        return [x.toFloat(), y.toFloat()];
    }

    // Match point: the bezel breathes in the color of the side that can win.
    hidden function drawPulse(dc as Graphics.Dc, now as Number) as Void {
        var side = matchPointSide();
        if (side == -2) {
            return;
        }
        var col = side == US ? C_US : (side == THEM ? C_THEM : C_WHITE);
        var m = _game.match;
        if (m != _mpMatch || m.rev != _mpRev) {
            _mpMatch = m;
            _mpRev = m.rev;
            _mpSince = now;
        }
        // Whole breaths from the first frame, then it rests at k = 0.5 (no frames needed).
        var t = now - _mpSince;
        var k = t >= MP_PULSE_MS ? 0.5 : 0.5 + 0.5 * Math.sin(t / 1000.0 * 2.0 * PI_F * 0.9);
        var cx = SX;
        dc.setColor(fade(col, (0.82 - 0.5 * k).toFloat()), Graphics.COLOR_TRANSPARENT);
        // At the very edge, under the button arcs and away from the hint words.
        pen(dc, 3 + 3 * k);
        dCirc(dc, cx, cx, cx - 3);
        pen(dc, 1);
    }

    // True when the match point pulse of this point has done its breaths (it starts at its first frame).
    hidden function pulseResting(now as Number) as Boolean {
        var m = _game.match;
        return m == _mpMatch && m.rev == _mpRev && now - _mpSince >= MP_PULSE_MS;
    }

    hidden function drawOverlay(dc as Graphics.Dc, now as Number) as Void {
        var g = _game;
        var m = g.match;
        var cx = SX;
        var side = g.overlaySide;
        var color = side == US ? C_US : C_THEM;

        // Slides up and fades in after the scene.
        var k = easeBack(seg(now - cardStart(), 0, CARD_IN_MS));
        var dy = toN(60 * (1.0 - k));
        var fk = 1.0 - seg(now - cardStart(), 0, CARD_IN_MS * 0.6);
        var info = eventTitle();

        dc.setColor(fade(color, fk), Graphics.COLOR_TRANSPARENT);
        pen(dc, 3);
        // Inside the circle and away from the button arcs.
        dc.drawRoundedRectangle(S(cx - 165), S(122 + dy), S(330), S(228), S(36));
        pen(dc, 1);
        drawFitMoving(dc, 2, cx, 160 + dy, txtFont(40), info[0] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 300);

        dc.setColor(fade(C_US, fk), Graphics.COLOR_TRANSPARENT);
        dText(dc, cx - 26, 238 + dy, numFont(96), (info[1] as Number).toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(fade(C_CHROME, fk), Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 238 + dy, txtFont(60), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(fade(C_THEM, fk), Graphics.COLOR_TRANSPARENT);
        dText(dc, cx + 26, 238 + dy, numFont(96), (info[2] as Number).toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        if (g.overlayEnds) {
            pill(dc, cx, 316 + dy, rs(Rez.Strings.ChangeEnds), C_WHITE, true);
        } else {
            var server = m.serve;
            dc.setColor(fade(server == US ? C_US : C_THEM, fk), Graphics.COLOR_TRANSPARENT);
            dText(dc, cx, 316 + dy, Graphics.FONT_TINY, rs(Rez.Strings.ServeNext) + " " + rs(teamName(m, server)), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        drawFooter(dc, cx, 404, false);
    }

    // ---- match over ----

    hidden function drawResult(dc as Graphics.Dc, accent as Number, now as Number) as Void {
        var g = _game;
        var m = g.match;
        var cx = SX;
        var won = m.over == 1;
        if (g.fx.confetti(now)) {
            g.fx.drawConfetti(dc, now);
        }
        drawHints(dc);

        if (_resMatch != m || _resRev != m.rev || _resN != g.results.size()) {
            _resHead = _upper[g.sport] + " · " + rs(Rez.Strings.MatchShort) + g.matchNumber();
            if (dc.getTextWidthInPixels(_resHead, headFont(dc)) > S(rowWidth(52, 44))) {
                _resHead = rs(Rez.Strings.MatchShort) + g.matchNumber();
            }
            var text = "";
            for (var i = 0; i < m.sets.size(); i++) {
                text += (i > 0 ? "  " : "") + m.setText(i);
            }
            _resSets = text;
            _resMatch = m;
            _resRev = m.rev;
            _resN = g.results.size();
        }
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 52, headFont(dc), _resHead, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(won ? C_US : C_THEM, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 104, txtFont(50), rs(won ? Rez.Strings.YouWon : Rez.Strings.YouLost),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 168, txtFont(m.sets.size() > 3 ? 40 : 52), _resSets, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        drawBars(dc, cx, 246);

        // Matches of this session.
        var t = g.tally();
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 274, Graphics.FONT_XTINY, rs(Rez.Strings.MatchesToday), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx - 22, 314, numFont(52), t[0].toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 314, txtFont(36), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx + 22, 314, numFont(52), t[1].toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        pill(dc, cx, 368, rs(Rez.Strings.NextMatchHint), accent, true);
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 410, Graphics.FONT_XTINY, rs(Rez.Strings.UndoHint), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Who won each game (padel) or each of the last points (other sports).
    hidden function drawBars(dc as Graphics.Dc, cx as Number, bottom as Number) as Void {
        var w = _game.match.winners;
        var n = w.size();
        var first = n > 26 ? n - 26 : 0;
        var count = n - first;
        if (count == 0) {
            return;
        }
        var bw = 8;
        var gap = 4;
        var x = cx - (count * (bw + gap) - gap) / 2;
        for (var i = first; i < n; i++) {
            var mine = w[i] == US;
            var h = mine ? 26 : 12;
            dc.setColor(mine ? C_US : C_THEM, Graphics.COLOR_TRANSPARENT);
            fRound(dc, x, bottom - h, bw, h, 2);
            x += bw + gap;
        }
    }

    // ---- match page: sets of this match and matches of this session ----

    hidden function drawMatch(dc as Graphics.Dc, accent as Number) as Void {
        var g = _game;
        var m = g.match;
        var cx = SX;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 64, headFont(dc), rs(Rez.Strings.MatchUp) + " " + g.matchNumber() + " · " + _upper[g.sport],
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var setName = rs(setsAreGames(g.sport) ? Rez.Strings.GameWord : Rez.Strings.Set);
        var rows = [] as Array<Array>;
        for (var i = 0; i < m.sets.size(); i++) {
            rows.add([setName + " " + (i + 1), m.sets[i][0] + " – " + m.sets[i][1] + (m.sets[i][2] == SET_CUT ? "*" : ""), false]);
        }
        if (m.over == 0) {
            var cur = m.usesGames() && !m.isSuperTiebreak() ? m.ga + " – " + m.gb : m.a + " – " + m.b;
            rows.add([setName + " " + m.setNumber() + " · " + rs(Rez.Strings.Now), cur, true]);
        }
        if (rows.size() > 3) {
            rows = rows.slice(rows.size() - 3, null);
        }
        // Center the whole block (rows, session tally, last match) between the header and the dots.
        var n = g.results.size();
        var top = 255 - (rows.size() * 58 + (n > 0 ? 112 : 68)) / 2;
        if (top < 92) {
            top = 92;
        }
        var y = top;
        var left = cx - 140;
        for (var i = 0; i < rows.size(); i++) {
            var r = rows[i];
            var live = r[2] as Boolean;
            dc.setColor(live ? C_CARD2 : C_CARD, Graphics.COLOR_TRANSPARENT);
            fRound(dc, left, y, 280, 50, 16);
            dc.setColor(live ? accent : C_GRAY, Graphics.COLOR_TRANSPARENT);
            var label = r[0] as String;
            if (live && dc.getTextWidthInPixels(label, Graphics.FONT_XTINY) + dc.getTextWidthInPixels(r[1] as String, txtFont(34)) > S(228)) {
                // No room for "now" next to the score. The row has its own color anyway.
                label = label.substring(0, label.find(" · ")) as String;
            }
            dText(dc, left + 20, y + 25, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
            dText(dc, left + 260, y + 25, txtFont(34), r[1] as String, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            y += 58;
        }

        // Session: matches won and lost, and the last results.
        var end = y - 8;
        var t = g.tally();
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, end + 26, Graphics.FONT_XTINY, rs(Rez.Strings.MatchesToday), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx - 22, end + 64, numFont(52), t[0].toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_CHROME, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, end + 64, txtFont(36), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx + 22, end + 64, numFont(52), t[1].toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (n > 0) {
            var r = g.results[n - 1];
            var res = r[0] as Number;
            dc.setColor(res == 1 ? C_US : (res == 2 ? C_THEM : C_GRAY), Graphics.COLOR_TRANSPARENT);
            fitDraw(dc, cx, end + 108, Graphics.FONT_XTINY, rs(Rez.Strings.LastMatch) + " " + (r[1] as String) + (res == 3 ? " · " + rs(Rez.Strings.DrawWord) : ""),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // ---- stats page ----

    // Six values in two columns. They come in one after the other; the heart beats at the heart rate.
    hidden var _cellFit as Dictionary<Number, Array> = {} as Dictionary<Number, Array>;
    hidden function drawStats(dc as Graphics.Dc, accent as Number, now as Number) as Void {
        var g = _game;
        var m = g.match;
        var cx = SX;
        var on = animEnabled();
        var since = now - _pageAt;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 64, Graphics.FONT_XTINY, rs(Rez.Strings.StatsUp), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var info = actInfo();
        var hrN = 0;
        var kcal = "--";
        if (info != null) {
            if (info.currentHeartRate != null) {
                hrN = info.currentHeartRate as Number;
            }
            if (info.calories != null) {
                kcal = (info.calories as Number).toString();
            }
        }
        var matchMs = g.matchMs();
        var fake = screensFakeActivity();
        if (fake != null) {
            hrN = fake[0];
            kcal = fake[2].toString();
            // Same time as the timer on the score page.
            matchMs = fake[1];
        }
        var tl = timeline();
        if (_statsKey != _tlGen) {
            _runs = longestRuns(tl);
            _breaks = m.usesGames() ? breaks(tl) : null;
            _statsKey = _tlGen;
        }
        var runs = _runs as Array;
        if (g.pointTimes != _avgSrc || g.pointTimes.size() != _avgN) {
            _avg = g.avgPointSec();
            _avgSrc = g.pointTimes;
            _avgN = g.pointTimes.size();
        }
        var avg = _avg;
        // The values change at most once per second: no new cells (and strings) on every frame.
        var cells = _cells;
        if (cells == null || now - _cellsAt >= 1000 || _cellsGen != _tlGen || _cellsPage != _pageAt) {
            var last = m.usesGames()
                ? [_breaks, rs(Rez.Strings.Breaks)]
                : [[m.wa, m.wb], rs(Rez.Strings.Points)];
            var pair = last[0] as Array<Number>;
            // [value, label, color, digits only]; a pair value is drawn as us – them in the side colors.
            cells = [
                [hrN > 0 ? hrN.toString() : "--", rs(Rez.Strings.HeartRate), C_HEART, hrN > 0],
                [kcal, rs(Rez.Strings.Kcal), C_WHITE, !kcal.equals("--")],
                [duration(matchMs), rs(Rez.Strings.MatchTime), C_WHITE, true],
                [avg >= 0 ? avg + "s" : "--", rs(Rez.Strings.PerPoint), C_WHITE, false],
                [runs, rs(Rez.Strings.LongestRun), 0, true],
                [pair, last[1] as String, 0, true]
            ];
            _cells = cells;
            _cellsAt = now;
            _cellsGen = _tlGen;
            _cellsPage = _pageAt;
        }
        for (var i = 0; i < 6; i++) {
            var k = on ? easeOut(seg(since, 80 * i, 80 * i + 450)) : 1.0;
            if (k <= 0.0) {
                continue;
            }
            var x = cx + (i % 2 == 0 ? -84 : 84);
            var y = 118 + (i / 2) * 92 + toN(14 * (1.0 - k));
            var fk = 1.0 - k;
            var v = cells[i][0];
            if (v instanceof Array) {
                var a = v as Array<Number>;
                dc.setColor(fade(C_US, fk), Graphics.COLOR_TRANSPARENT);
                dText(dc, x - 8, y, numFont(40), a[0].toString(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.setColor(fade(C_CHROME, fk), Graphics.COLOR_TRANSPARENT);
                dText(dc, x, y, txtFont(28), "–", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.setColor(fade(C_THEM, fk), Graphics.COLOR_TRANSPARENT);
                dText(dc, x + 8, y, numFont(40), a[1].toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                dc.setColor(fade(cells[i][2] as Number, fk), Graphics.COLOR_TRANSPARENT);
                dText(dc, x, y, (cells[i][3] as Boolean) ? numFont(40) : txtFont(40), v as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            // A long label moves out, away from the line in the middle.
            var lf = _cellFit.get(i);
            if (lf == null || !(cells[i][1] as String).equals(lf[2])) {
                lf = fitText(dc, cells[i][1] as String, Graphics.FONT_XTINY, S(180), 14);
                var over = textW(dc, lf[1] as String, lf[0] as Graphics.FontType) / 2 + 4 - 84;
                lf = [lf[0], lf[1], cells[i][1], over <= 0 ? 0 : (i % 2 == 0 ? -over : over)];
                _cellFit.put(i, lf);
            }
            dc.setColor(fade(C_GRAY, fk), Graphics.COLOR_TRANSPARENT);
            if (i == 0) {
                // A small heart that beats with the heart rate.
                var beat = 0.0;
                if (on && hrN > 0) {
                    var ph = (now % (60000 / hrN)).toFloat() / (60000 / hrN);
                    beat = ph < 0.25 ? Math.sin(ph / 0.25 * PI_F).toFloat() : 0.0;
                }
                if (_hrLabelW < 0) {
                    _hrLabelW = textW(dc, lf[1] as String, lf[0] as Graphics.FontType);
                }
                var hx = x + (lf[3] as Number) - _hrLabelW / 2 - 14;
                var r = 4 + toN(2 * beat);
                dc.setColor(fade(C_HEART, fk), Graphics.COLOR_TRANSPARENT);
                fCirc(dc, hx - r + 1, y + 32, r);
                fCirc(dc, hx + r - 1, y + 32, r);
                dc.fillPolygon(SP([[hx - 2 * r + 1, y + 33], [hx + 2 * r - 1, y + 33], [hx, y + 35 + 2 * r]] as Array<[Numeric, Numeric]>));
                dc.setColor(fade(C_GRAY, fk), Graphics.COLOR_TRANSPARENT);
            }
            dText(dc, x + (lf[3] as Number), y + 34, lf[0] as Graphics.FontType, lf[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        // Thin lines between the rows.
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        fRect(dc, cx - 150, 182, 300, 1);
        fRect(dc, cx - 150, 274, 300, 1);
        fRect(dc, cx, 96, 1, 266);
    }

    // ---- serve page: points won on serve and on return ----

    hidden var _serveGen as Number = -1;
    hidden var _serveNums as Array<Number> = [0, 0, 0, 0] as Array<Number>;
    hidden var _serveTx as Array<String> = [] as Array<String>;

    hidden function drawServeStats(dc as Graphics.Dc, accent as Number) as Void {
        var cx = SX;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var tl = timeline();
        if (_serveGen != _tlGen) {
            _serveNums = serveStats(tl);
            _serveTx = serveTexts(_serveNums);
            _serveGen = _tlGen;
        }
        var s = _serveNums;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 58, Graphics.FONT_XTINY, rs(Rez.Strings.PointsWon), just);
        dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx - 84, 98, Graphics.FONT_XTINY, rs(Rez.Strings.Us), just);
        dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx + 84, 98, Graphics.FONT_XTINY, rs(Rez.Strings.Them), just);
        // Points won / points played, so the percent is easy to trust.
        var parts = [s[1] + "/" + s[0], s[3] + "/" + s[2], (s[2] - s[3]) + "/" + s[2], (s[0] - s[1]) + "/" + s[0]];
        for (var i = 0; i < 4; i++) {
            var x = cx + (i % 2 == 0 ? -84 : 84);
            var y = i < 2 ? 150 : 292;
            dc.setColor(i % 2 == 0 ? C_US : C_THEM, Graphics.COLOR_TRANSPARENT);
            dText(dc, x, y, txtFont(54), _serveTx[i], just);
            var total = s[i == 0 || i == 3 ? 0 : 2];
            if (total >= SERVE_MIN) {
                dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
                dText(dc, x, y + 36, Graphics.FONT_XTINY, parts[i], just);
            }
        }
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        fitDraw(dc, cx, 218, Graphics.FONT_XTINY, rs(Rez.Strings.OnServe), just);
        fitDraw(dc, cx, 360, Graphics.FONT_XTINY, rs(_game.sport == SPORT_VOLLEY ? Rez.Strings.SideOut : Rez.Strings.OnReturn), just);
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        fRect(dc, cx - 130, 242, 260, 1);
    }

    hidden var _cells as Array<Array>? = null;
    hidden var _cellsAt as Number = 0;
    hidden var _cellsGen as Number = -1;
    hidden var _cellsPage as Number = -1;
    hidden var _hrLabelW as Number = -1;

    // m:ss, or h:mm:ss after an hour.
    hidden function duration(ms as Number) as String {
        var sec = ms / 1000;
        if (sec < 0) {
            sec = 0;
        }
        var h = sec / 3600;
        var mi = (sec % 3600) / 60;
        var se = sec % 60;
        if (h > 0) {
            return h + ":" + mi.format("%02d") + ":" + se.format("%02d");
        }
        return mi + ":" + se.format("%02d");
    }

    // ---- small parts ----

    hidden function drawDots(dc as Graphics.Dc) as Void {
        var cx = SX;
        var y = 438;
        var widths = 18 + 12 * (PAGES - 1);
        var x = cx - widths / 2;
        for (var i = 0; i < PAGES; i++) {
            var w = i == _page ? 18 : 6;
            dc.setColor(i == _page ? C_SOFT : C_TRACK, Graphics.COLOR_TRANSPARENT);
            fRound(dc, x, y - 3, w, 6, 3);
            x += w + 6;
        }
    }

    // Footer heart points, made again only when the heart moves (footer y is always 404).
    hidden var _heartX as Number = -1;
    hidden var _heartPts as Array<[Numeric, Numeric]>? = null;

    // Heart rate, and the activity time when the second header line does not show it.
    hidden function drawFooter(dc as Graphics.Dc, cx as Number, y as Number, withClock as Boolean) as Void {
        var info = actInfo();
        var hr = "--";
        if (info != null && info.currentHeartRate != null) {
            hr = (info.currentHeartRate as Number).toString();
        }
        var fake = screensFakeActivity();
        if (fake != null) {
            hr = fake[0].toString();
        }
        var text = hr;
        if (withClock) {
            text += "   " + clockText();
        }
        if (!text.equals(_footText)) {
            _footW = textW(dc, text, Graphics.FONT_TINY);
            _footText = text;
        }
        var tw = _footW;
        var hx = cx - (tw + 26) / 2 + 9;
        var r = 5;
        dc.setColor(C_HEART, Graphics.COLOR_TRANSPARENT);
        fCirc(dc, hx - r + 1, y - 3, r);
        fCirc(dc, hx + r - 1, y - 3, r);
        if (_heartX != hx) {
            _heartPts = SP([[hx - 2 * r + 1, y - 1], [hx + 2 * r - 1, y - 1], [hx, y + 2 * r]]);
            _heartX = hx;
        }
        dc.fillPolygon(_heartPts as Array<[Numeric, Numeric]>);
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        dText(dc, hx + 17, y, Graphics.FONT_TINY, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Filled pill: color background, black text. Outline pill: color border and text.
    hidden function pill(dc as Graphics.Dc, cx as Number, y as Number, text as String, color as Number, filled as Boolean) as Void {
        // At most 300 px wide: the MENU hint of the START button is just right of it.
        // The text gets a smaller font, then "…", but never leaves the pill or the screen.
        var room = rowWidth(y - 23 > SY ? y + 23 : y - 23, 40);
        if (room > 300) {
            room = 300;
        }
        // Fitted only when the text, font or room changes.
        var base = txtFont(30);
        var pf = _pillFit;
        if (pf == null || !(pf[0] as String).equals(text) || pf[1] != base || pf[2] != room) {
            var ft = fitText(dc, text, base, S(room - 32), 16);
            pf = [text, base, room, ft[0], ft[1], textW(dc, ft[1] as String, ft[0] as Graphics.FontType) + 32];
            _pillFit = pf;
        }
        var font = pf[3] as Graphics.FontType;
        text = pf[4] as String;
        var w = pf[5] as Number;
        var h = 46;
        if (filled) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            fRound(dc, cx - w / 2, y - h / 2, w, h, h / 2);
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        } else {
            dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
            fRound(dc, cx - w / 2, y - h / 2, w, h, h / 2);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            pen(dc, 2);
            dc.drawRoundedRectangle(S(cx - w / 2), S(y - h / 2), S(w), S(h), S(h / 2));
            pen(dc, 1);
        }
        dText(dc, cx, y, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function clockText() as String {
        var info = actInfo();
        var ms = 0;
        if (info != null && info.timerTime != null) {
            ms = info.timerTime as Number;
        }
        if (!_game.recordOn) {
            ms = _game.sessionMs();
        }
        var fake = screensFakeActivity();
        if (fake != null) {
            ms = fake[1];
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

    // Font for digits only ("0".."9", ":"): bold condensed vector font of the given pixel size
    // (454 px design, scaled), cached. Without vector fonts: the largest built-in font (number fonts too)
    // that is not taller than the size. Number fonts have no letters: use txtFont for "AD", "–", words.
    hidden function numFont(size as Number) as Graphics.VectorFont or Graphics.FontDefinition {
        return font(size, true);
    }

    // Font for any text: like numFont, but the built-in fallback is a text font.
    hidden function txtFont(size as Number) as Graphics.VectorFont or Graphics.FontDefinition {
        return font(size, false);
    }

    // numFont for a score label: "AD" needs a text font.
    hidden function labelFont(label as String, size as Number) as Graphics.VectorFont or Graphics.FontDefinition {
        return label.toNumber() != null ? font(size, true) : font(size, false);
    }

    hidden function font(size as Number, digits as Boolean) as Graphics.VectorFont or Graphics.FontDefinition {
        var key = digits ? size : -size;
        var f = _fonts.get(key);
        if (f != null) {
            return f;
        }
        var px = S(size);
        var font = null;
        if (Graphics has :getVectorFont) {
            if (digits && size >= 80 && !hasBoldFace()) {
                // Only the thin RobotoRegular (venu3/3s): a built-in number font is bolder for the big score.
                var b = pickFont(px, true);
                if (Graphics.getFontHeight(b) >= px * 0.8) {
                    font = b;
                }
            }
            if (font == null) {
                try {
                    font = Graphics.getVectorFont({ :face => ["RobotoCondensedBold", "RobotoRegular"], :size => px });
                } catch (e) {
                    font = null;
                }
            }
        }
        if (font == null) {
            font = pickFont(px, digits);
        }
        // Keep the cache small: the pop animation creates a few sizes.
        if (_fonts.size() > 32) {
            _fonts = {} as Dictionary<Number, Graphics.VectorFont or Graphics.FontDefinition>;
        }
        _fonts.put(key, font);
        return font;
    }

    // The tallest built-in font with a height of at most px * 1.1 (number fonts only for digits).
    hidden function pickFont(px as Number, digits as Boolean) as Graphics.FontDefinition {
        var list = digits
            ? [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD,
                Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY]
            : [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
        var cap = px * 1.1;
        var best = Graphics.FONT_XTINY;
        var bestH = 0;
        for (var i = 0; i < list.size(); i++) {
            var h = Graphics.getFontHeight(list[i]);
            if (h <= cap && h > bestH) {
                best = list[i];
                bestH = h;
            }
        }
        return best;
    }

    hidden var _bold as Number = -1;   // -1 unknown, 0 no, 1 yes

    // True when the bold condensed face exists (not on venu3/3s, which have only RobotoRegular).
    hidden function hasBoldFace() as Boolean {
        if (_bold < 0) {
            _bold = 0;
            try {
                if (Graphics.getVectorFont({ :face => "RobotoCondensedBold", :size => S(40) }) != null) {
                    _bold = 1;
                }
            } catch (e) {
                _bold = 0;
            }
        }
        return _bold == 1;
    }
}

// First-run help: never in the store picture and animation builds.
(:normal)
function firstRunHelpOn() as Boolean {
    return true;
}

(:screens)
function firstRunHelpOn() as Boolean {
    return false;
}

(:anims)
function firstRunHelpOn() as Boolean {
    return false;
}
