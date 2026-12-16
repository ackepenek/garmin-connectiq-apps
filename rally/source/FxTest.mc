import Toybox.Lang;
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
