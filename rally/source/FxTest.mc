import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

(:test)
function easingEnds(logger as Logger) as Boolean {
    Test.assertEqual(easeOut(0.0), 0.0);
    Test.assertEqual(easeOut(1.0), 1.0);
    Test.assertEqual(easeIn(1.0), 1.0);
    Test.assertEqual(easeInOut(0.0), 0.0);
    Test.assertEqual(easeInOut(1.0), 1.0);
    Test.assert(easeInOut(0.5) > 0.49 && easeInOut(0.5) < 0.51);
    // easeBack goes past 1 before it settles.
    Test.assert(easeBack(0.7) > 1.0);
    Test.assert(easeBack(1.0) > 0.999 && easeBack(1.0) < 1.001);
    return true;
}

(:test)
function segAndClamp(logger as Logger) as Boolean {
    Test.assertEqual(clamp01(-2), 0.0);
    Test.assertEqual(clamp01(3), 1.0);
    Test.assertEqual(seg(0.1, 0.2, 0.4), 0.0);
    Test.assertEqual(seg(0.5, 0.2, 0.4), 1.0);
    var mid = seg(0.3, 0.2, 0.4);
    Test.assert(mid > 0.49 && mid < 0.51);
    return true;
}

(:test)
function colorMix(logger as Logger) as Boolean {
    Test.assertEqual(mix(0xFF0000, 0x0000FF, 0.0), 0xFF0000);
    Test.assertEqual(mix(0xFF0000, 0x0000FF, 1.0), 0x0000FF);
    Test.assertEqual(fade(0xFFFFFF, 1.0), 0x000000);
    var half = fade(0xFFFFFF, 0.5);
    Test.assert(((half >> 16) & 0xFF) >= 0x7F && ((half >> 16) & 0xFF) <= 0x80);
    return true;
}

(:test)
function randomIsRepeatableAndInRange(logger as Logger) as Boolean {
    for (var i = 0; i < 200; i++) {
        var v = rnd(4321, i);
        Test.assert(v >= 0.0 && v <= 1.0);
        Test.assertEqual(v, rnd(4321, i));
    }
    return true;
}

// Every scene once per round, never the same scene twice in a row.
(:test)
function sceneBagCoversAllWithoutRepeats(logger as Logger) as Boolean {
    var fx = new Fx(SPORT_PADEL);
    var last = -1;
    for (var round = 0; round < 5; round++) {
        var seen = [] as Array<Number>;
        for (var i = 0; i < SC_COUNT; i++) {
            var s = fx.nextScene();
            Test.assert(s >= 0 && s < SC_COUNT);
            Test.assert(s != last);
            Test.assert(seen.indexOf(s) < 0);
            seen.add(s);
            last = s;
        }
    }
    return true;
}

(:test)
function sceneTiming(logger as Logger) as Boolean {
    var fx = new Fx(SPORT_BADMINTON);
    gAnim = true;
    var ms = fx.play(EV_GAME, THEM, 1000);
    Test.assert(ms >= 1000);
    Test.assert(fx.active(1000));
    Test.assert(fx.active(1000 + ms - 1));
    Test.assert(!fx.active(1000 + ms));
    Test.assert(SC_CALM.indexOf(fx.scene) >= 0);
    fx.stop();
    Test.assert(!fx.busy(1001));
    // A won match: trophy, then confetti.
    ms = fx.play(EV_MATCH, US, 5000);
    Test.assertEqual(fx.scene, SC_TROPHY);
    Test.assert(fx.confetti(5000 + ms + 10));
    Test.assert(fx.busy(5000 + ms + 10));
    // A lost match: the calm final scene, no confetti.
    fx.stop();
    ms = fx.play(EV_MATCH, THEM, 20000);
    Test.assertEqual(fx.scene, SC_FINAL);
    Test.assert(!fx.confetti(20000 + ms + 10));
    // Animations off: nothing plays.
    gAnim = false;
    Test.assertEqual(fx.play(EV_SET, US, 9000), 0);
    Test.assert(!fx.busy(9000));
    gAnim = true;
    return true;
}

// ---- special moments ----

(:test)
function momentsOfPadel(logger as Logger) as Boolean {
    // 0-40, then won.
    var m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    m.point(THEM);
    m.point(THEM);
    m.point(THEM);
    m.point(US);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.point(US), EV_GAME);
    Test.assertEqual(specialMoment(m, EV_GAME, false)[0], MO_COMEBACK);
    Test.assertEqual(specialMoment(m, EV_GAME, false)[1], 4);
    // A love game after it: 8 in a row. One more game: a run again. A lost point ends it.
    winGames(m, US, 1);
    Test.assertEqual(specialMoment(m, EV_GAME, false)[0], MO_RUN);
    Test.assertEqual(specialMoment(m, EV_GAME, false)[1], 8);
    m.point(THEM);
    winGames(m, US, 1);
    Test.assertEqual(specialMoment(m, EV_GAME, false)[0], MO_NONE);
    // A set from 0-3 behind.
    m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    winGames(m, THEM, 3);
    winGames(m, US, 6);
    Test.assertEqual(m.sets.size(), 1);
    Test.assertEqual(specialMoment(m, EV_SET, false)[0], MO_COMEBACK);
    // From 0-2 it is no comeback, but a long run.
    m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    winGames(m, THEM, 2);
    winGames(m, US, 6);
    Test.assertEqual(specialMoment(m, EV_SET, false)[0], MO_RUN);
    // The match after a lost first set.
    winGames(m, THEM, 6);
    winGames(m, US, 6);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(specialMoment(m, EV_MATCH, false)[0], MO_RUN);
    m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    winGames(m, THEM, 6);
    winGames(m, US, 12);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(specialMoment(m, EV_MATCH, false)[0], MO_COMEBACK);
    Test.assertEqual(specialMoment(m, EV_MATCH, true)[0], MO_SAVED);
    return true;
}

(:test)
function momentsOfRallySports(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, null, US);
    for (var i = 0; i < 5; i++) {
        m.point(THEM);
    }
    for (var i = 0; i < 20; i++) {
        m.point(US);
    }
    m.point(THEM);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assertEqual(specialMoment(m, EV_SET, false)[0], MO_COMEBACK);
    // The next set counts from its own start.
    for (var i = 0; i < 20; i++) {
        m.point(US);
    }
    m.point(THEM);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(specialMoment(m, EV_MATCH, false)[0], MO_NONE);
    return true;
}

(:test)
function savedMatchPointPlaysItsScene(logger as Logger) as Boolean {
    gAnim = true;
    cleanKeys();
    var g = new Game(SPORT_PADEL, [DEUCE_GOLDEN, 1, 0, 1], US, null, null);
    winGames(g.match, THEM, 5);
    g.match.point(THEM);
    g.match.point(THEM);
    g.match.point(THEM);
    // Three match points at 0-40: the message comes when the last one is gone.
    g.point(US);
    Test.assert(g.toastText == null);
    g.point(US);
    // An undo of the save forgets it.
    g.undo();
    g.point(US);
    Test.assertEqual(g.match.peek(THEM), EV_MATCH);
    g.point(US);
    // 40-40 golden point: still a match point for them.
    Test.assert(g.toastText == null);
    Test.assertEqual(g.point(US), EV_GAME);
    Test.assertEqual(g.fx.scene, SC_SAVED);
    Test.assert(g.fx.title != null);
    // The next won game is a normal one, not a save. (5-1, then 5-2 after a lost point.)
    g.point(THEM);
    Test.assertEqual(g.fx.scene, -1);
    Test.assert(g.fx.title == null);
    for (var i = 0; i < 4; i++) {
        g.point(US);
    }
    Test.assert(g.fx.scene >= 0 && g.fx.scene < SC_COUNT);
    Test.assert(g.fx.title == null);
    g.discard();
    cleanKeys();
    return true;
}

(:test)
function momentWinsTheMatchWithConfetti(logger as Logger) as Boolean {
    gAnim = true;
    var fx = new Fx(SPORT_TENNIS);
    fx.next = MO_COMEBACK;
    fx.nextTitle = "X";
    var ms = fx.play(EV_MATCH, US, 1000);
    Test.assertEqual(fx.scene, SC_COMEBACK);
    Test.assert(fx.confetti(1000 + ms + 10));
    // Used once.
    fx.play(EV_MATCH, US, 9000);
    Test.assertEqual(fx.scene, SC_TROPHY);
    Test.assert(fx.title == null);
    // Never for the other team.
    fx.next = MO_RUN;
    fx.play(EV_GAME, THEM, 20000);
    Test.assert(SC_CALM.indexOf(fx.scene) >= 0);
    // Effects off: nothing, and nothing is left for later.
    gAnim = false;
    fx.next = MO_RUN;
    Test.assertEqual(fx.play(EV_GAME, US, 30000), 0);
    gAnim = true;
    fx.play(EV_MATCH, US, 40000);
    Test.assertEqual(fx.scene, SC_TROPHY);
    Test.assertEqual(SCENE_MS.size(), SC_RUN + 1);
    return true;
}

(:test)
function savedFlagDoesNotLeak(logger as Logger) as Boolean {
    gAnim = true;
    cleanKeys();
    var rules = [DEUCE_GOLDEN, 1, 0, 1];
    // Effects off when the saved game is won, then on again: the next game is not "saved".
    var g = new Game(SPORT_PADEL, rules, US, null, null);
    winGames(g.match, THEM, 5);
    for (var i = 0; i < 3; i++) {
        g.match.point(THEM);
    }
    gAnim = false;
    for (var i = 0; i < 4; i++) {
        g.point(US);
    }
    Test.assertEqual(g.match.ga, 1);
    gAnim = true;
    g.point(THEM);
    for (var i = 0; i < 4; i++) {
        g.point(US);
    }
    Test.assertEqual(g.match.ga, 2);
    Test.assert(g.fx.scene < SC_COUNT);
    g.discard();
    // A wrong point removed: the save does not count. A changed server that is undone keeps it.
    for (var way = 0; way < 2; way++) {
        g = new Game(SPORT_PADEL, rules, US, null, null);
        winGames(g.match, THEM, 5);
        for (var i = 0; i < 3; i++) {
            g.match.point(THEM);
        }
        g.point(US);
        if (way == 0) {
            Test.assert(g.remove(THEM));
        } else {
            g.swapServe();
            g.undo();
        }
        for (var i = 0; i < 3; i++) {
            g.point(US);
        }
        Test.assertEqual(g.match.ga, 1);
        Test.assertEqual(g.fx.scene == SC_SAVED, way == 1);
        g.discard();
    }
    // A match won after a save: the scene, the normal title.
    g = new Game(SPORT_BADMINTON, [21, 1, 0, 0], US, null, null);
    for (var i = 0; i < 19; i++) {
        g.match.point(US);
        g.match.point(THEM);
    }
    g.point(THEM);
    g.point(US);
    g.point(US);
    Test.assertEqual(g.point(US), EV_MATCH);
    Test.assertEqual(g.fx.scene, SC_SAVED);
    Test.assert(g.fx.title == null);
    g.discard();
    cleanKeys();
    return true;
}

(:test)
function lastWinKeepsTheState(logger as Logger) as Boolean {
    // Random matches of every sport, with swaps and sets ended by hand: the numbers agree with the timeline.
    for (var n = 0; n < 15; n++) {
        var m = new Match(n % 5, n % 5 == SPORT_PADEL ? [DEUCE_ADV, SETS_OPEN, 0, 1] : null, US);
        for (var i = 0; i < 150 && m.over == 0; i++) {
            var r = Math.rand() % 40;
            if (r == 0) {
                m.swapServe();
            } else if (r == 1) {
                m.endSet();
            }
            m.point(r % 2 == 0 ? US : THEM);
        }
        var text = m.finalText() + " " + m.a + " " + m.b + " " + m.serve + " " + m.changeEnds + " " + m.interval + " " + m.winners.size();
        var lw = m.lastWin();
        Test.assertEqual(m.finalText() + " " + m.a + " " + m.b + " " + m.serve + " " + m.changeEnds + " " + m.interval + " " + m.winners.size(), text);
        var tl = m.timeline();
        var run = 0;
        for (var i = tl.size() - 1; i >= 0 && tl[i][0] == US; i--) {
            run++;
        }
        Test.assertEqual(lw[0], run);
        var from = tl.size() - 1;
        while (from > 0 && tl[from - 1][1] < EV_SET) {
            from--;
        }
        var d = 0;
        var low = 0;
        for (var i = from; i < tl.size(); i++) {
            d += tl[i][0] == US ? 1 : -1;
            low = d < low ? d : low;
        }
        Test.assertEqual(lw[3], low);
    }
    // Nothing played yet.
    Test.assertEqual(new Match(SPORT_TENNIS, null, US).lastWin()[0], 0);
    // Super tiebreak: counted in points. 5 behind, then won.
    var s = padel([DEUCE_GOLDEN, 3, 1, 1]);
    winGames(s, US, 6);
    winGames(s, THEM, 6);
    for (var i = 0; i < 5; i++) {
        s.point(THEM);
    }
    for (var i = 0; i < 10; i++) {
        s.point(US);
    }
    Test.assertEqual(s.over, 1);
    Test.assertEqual(specialMoment(s, EV_MATCH, false)[0], MO_COMEBACK);
    return true;
}

// Every letter is 10 wide. The simulator on GitHub has no font files: it crashes when a test measures real text.
(:test)
class FixedDc {
    function initialize() {
    }
    function getTextWidthInPixels(text as String, font as Graphics.FontType) as Number {
        return text.length() * 10;
    }
}

(:test)
function longLinesLoseWholeParts(logger as Logger) as Boolean {
    var dc = new FixedDc() as Object as Graphics.Dc;
    var f = Graphics.FONT_XTINY;
    var a = "6-4 · 3-2";
    var b = a + " · 30-15";
    var w = dc.getTextWidthInPixels(b, f);
    Test.assertEqual(fitParts(dc, b, f, w)[1], b);
    // A dropped score is marked, a dropped clock time or word is not.
    Test.assertEqual(fitParts(dc, b, f, w - 1)[1], a + " …");
    Test.assertEqual(fitParts(dc, b + " · 12:14", f, w)[1], b);
    Test.assertEqual(fitParts(dc, "Advantage · Best of 3", f, dc.getTextWidthInPixels("Advantage", f) + 5)[1], "Advantage");
    Test.assert((fitParts(dc, " · abcdefgh", f, 20)[1] as String).length() > 0);
    Test.assertEqual(middleSpace("Who of us first?"), 9);
    Test.assert(middleSpace("RALLY") == null);
    Test.assert(middleSpace("") == null);
    // One part only: cut with "…". It always ends, also with no room at all.
    Test.assert((fitParts(dc, "Continue", f, w / 4)[1] as String).find("…") != null);
    Test.assert((fitParts(dc, b, f, 0)[1] as String).length() > 0);
    Test.assertEqual(wholeOrNothing([f, "abc"], "abc")[1], "abc");
    Test.assertEqual(wholeOrNothing([f, "ab…"], "abc")[1], "");
    return true;
}
