import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

// Tests of the buttons and touch (ScoreDelegate) and of Continue.

// Stand-ins for the events of the system: only the functions the delegate calls.
(:test)
class FakeKey {
    hidden var _k as Number;
    function initialize(k as Number) {
        _k = k;
    }
    function getKey() as Number {
        return _k;
    }
}

(:test)
class FakeTap {
    hidden var _y as Number;
    function initialize(y as Number) {
        _y = y;
    }
    function getCoordinates() as Array<Number> {
        return [S(SX), _y];
    }
}

// Game, view and delegate of a new padel match.
(:test)
class InputRig {
    var g as Game;
    var v as ScoreView;
    var d as ScoreDelegate;

    function initialize() {
        initLayout();
        g = new Game(SPORT_PADEL, null, US, null, null);
        v = new ScoreView(g);
        d = new ScoreDelegate(g, v);
    }

    function press(k as Number) as Void {
        d.onKeyPressed(new FakeKey(k) as Object as WatchUi.KeyEvent);
    }

    function tap(y as Number) as Void {
        d.onTap(new FakeTap(S(y)) as Object as WatchUi.ClickEvent);
    }
}

(:test)
function buttonPressScoresOnce(logger as Logger) as Boolean {
    var r = new InputRig();
    r.press(WatchUi.KEY_DOWN);
    r.d.onNextPage();
    Test.assertEqual(r.g.match.wa, 1);
    Test.assertEqual(r.g.match.wb, 0);
    // The same press can not score again: the second event only moves the page.
    r.d.onNextPage();
    Test.assertEqual(r.g.match.wa, 1);
    // A real press too fast after the point is ignored.
    r.press(WatchUi.KEY_UP);
    r.d.onPreviousPage();
    Test.assertEqual(r.g.match.wb, 0);
    r.g.discard();
    return true;
}

(:test)
function swipeNeverScoresAfterAButton(logger as Logger) as Boolean {
    var r = new InputRig();
    r.press(WatchUi.KEY_DOWN);
    r.d.onNextPage();
    r.press(WatchUi.KEY_UP);
    r.d.onPreviousPage();
    var n = r.g.match.wa + r.g.match.wb;
    // No new press: these are swipes and taps.
    for (var i = 0; i < 5; i++) {
        r.d.onNextPage();
        r.d.onPreviousPage();
        r.d.onSelect();
    }
    r.v.wake();
    r.tap(120);
    r.tap(340);
    Test.assertEqual(r.g.match.wa + r.g.match.wb, n);
    r.g.discard();
    return true;
}

(:test)
function tapScoresOnTouchOnlyWatches(logger as Logger) as Boolean {
    var ds = System.getDeviceSettings();
    var touchOnly = ds.isTouchScreen && (ds.inputButtons & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) == 0;
    var r = new InputRig();
    r.tap(340);
    Test.assertEqual(r.g.match.wa, touchOnly ? 1 : 0);
    Test.assertEqual(r.g.match.wb, 0);
    r.g.discard();
    return true;
}

(:test)
function backLeavesAPageBeforeItUndoes(logger as Logger) as Boolean {
    var r = new InputRig();
    r.g.point(US);
    r.v.movePage(1);
    r.press(WatchUi.KEY_ESC);
    r.d.onBack();
    Test.assertEqual(r.v.page(), 0);
    Test.assertEqual(r.g.match.wa, 1);
    r.press(WatchUi.KEY_ESC);
    r.d.onBack();
    Test.assertEqual(r.g.match.wa, 0);
    r.g.discard();
    return true;
}

// The system closes the app, then "Continue": points already in a saved activity must not count again.
(:test)
function continueDoesNotCountTwice(logger as Logger) as Boolean {
    var g = new Game(SPORT_PADEL, null, US, null, null);
    g.point(US);
    g.point(THEM);
    g.point(US);
    g.saveIfRecording();
    Test.assert(!g.isRecording());
    var fit = (Application.Storage.getValue(KEY_LIVE) as Dictionary).get("fit") as Array;
    Test.assertEqual(fit[2], 2);
    Test.assertEqual(fit[3], 1);
    var s = savedSession() as Array;
    var g2 = new Game(s[0] as Number, s[1] as Array<Number>, s[2] as Number, s[3] as Array, s[4] as Array);
    Test.assertEqual(g2.match.wa, 2);
    // Nothing new was played: the totals stay the same.
    g2.saveIfRecording();
    fit = (Application.Storage.getValue(KEY_LIVE) as Dictionary).get("fit") as Array;
    Test.assertEqual(fit[2], 2);
    g2.discard();
    Test.assert(savedSession() == null);
    return true;
}
