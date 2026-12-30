import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Stress mode (make stress): the real app plays all sports by itself with random button presses.
// Only in the build made with stress.jungle. It uses no timer of its own: a watch allows only 3, and Rally needs them.
// Some errors can not be caught in Monkey C (null, stack, too many timers): they stop the app here, as on a watch.
// It prints "STRESS end" at the end; without that line the run failed.

(:stress)
const STRESS_MS = 10000;   // play time per sport
(:stress)
const STRESS_PAD = 6;      // extra calls below each frame: Rally must keep at least this much stack free

(:stress)
function screensStart() as [WatchUi.Views, WatchUi.InputDelegates]? {
    var view = stressView(0);
    return [view, new ScoreDelegate(view.game(), view)];
}

(:stress)
function screensFakeActivity() as Array<Number>? {
    return null;
}

(:stress)
function stressView(sport as Number) as StressView {
    var game = new Game(sport, null, US, null, null);
    getApp().game = game;
    return new StressView(game);
}

(:stress)
class StressKey {
    hidden var _k as Number;
    function initialize(k as Number) {
        _k = k;
    }
    function getKey() as Number {
        return _k;
    }
}

(:stress)
class StressView extends ScoreView {
    hidden var _d as ScoreDelegate;
    hidden var _n as Number = 0;
    hidden var _start as Number = System.getTimer();
    hidden var _slow as Number = 0;       // longest time of one frame, ms
    hidden var _noRec as Number = 0;      // steps without a recording
    hidden var _done as Boolean = false;

    function initialize(g as Game) {
        ScoreView.initialize(g);
        _d = new ScoreDelegate(g, self);
        Math.srand(11 + g.sport);
        System.println("STRESS sport " + g.sport + " recording " + g.isRecording());
    }

    function game() as Game {
        return _game;
    }

    // Each frame does one step and asks for the next frame.
    function onUpdate(dc) {
        var t = System.getTimer();
        pad(dc, STRESS_PAD);
        t = System.getTimer() - t;
        _slow = t > _slow ? t : _slow;
        step();
        if (!_done) {
            WatchUi.requestUpdate();
        }
    }

    hidden function pad(dc, n as Number) as Void {
        if (n > 0) {
            pad(dc, n - 1);
        } else {
            ScoreView.onUpdate(dc);
        }
    }

    hidden function press(k as Number) as Void {
        _d.onKeyPressed(new StressKey(k) as Object as WatchUi.KeyEvent);
    }

    hidden function step() as Void {
        if (_done) {
            return;
        }
        _n++;
        if (!_game.isRecording()) {
            _noRec++;
        }
        var x = Math.rand() % 120;
        if (x < 5) {
            press(WatchUi.KEY_DOWN);
            _d.onNextPage();
        } else if (x < 10) {
            press(WatchUi.KEY_UP);
            _d.onPreviousPage();
        } else if (x == 10 && _game.match.canUndo()) {
            press(WatchUi.KEY_ESC);
            _d.onBack();
        } else if (x == 11) {
            _game.remove(Math.rand() % 2);
        } else if (x == 12) {
            _game.pause();
            _game.resume();
        } else if (x == 13) {
            _game.swapServe();
        } else if (x < 17) {
            movePage(1);
        } else if (x > 50 && _game.match.over != 0) {
            _game.newMatch(_game.rules, Math.rand() % 2);
        }
        if (System.getTimer() - _start >= STRESS_MS) {
            finish();
        }
    }

    hidden function finish() as Void {
        _done = true;
        System.println("STRESS sport " + _game.sport + " done, frames " + _n + ", points " + (_game.match.wa + _game.match.wb) + ", slowest frame " + _slow +
            " ms, steps without recording " + _noRec + ", recording at the end " + _game.isRecording() +
            ", memory " + System.getSystemStats().usedMemory);
        var next = _game.sport + 1;
        _game.discard();
        if (next >= SPORT_COUNT) {
            System.println("STRESS end");
            quitApp();
            return;
        }
        var v = stressView(next);
        WatchUi.switchToView(v, new ScoreDelegate(v.game(), v), WatchUi.SLIDE_IMMEDIATE);
    }
}

(:stress)
function firstRunHelpOn() as Boolean {
    return false;
}
