import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Buttons:
//   UP = us +1, DOWN = them +1
//   BACK = undo (pause menu when there is nothing to undo), hold BACK = give the last point to the other side
//   START = pause menu (resume, save, discard)
//   swipe left/right = Score / Match / Stats screens
class ScoreDelegate extends WatchUi.BehaviorDelegate {
    hidden const HOLD_MS = 650;

    hidden var _game as Game;
    hidden var _view as ScoreView;
    hidden var _holdTimer as Timer.Timer = new Timer.Timer();
    hidden var _backDown as Boolean = false;
    hidden var _holdDone as Boolean = false;

    function initialize(game as Game, view as ScoreView) {
        BehaviorDelegate.initialize();
        _game = game;
        _view = view;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        var key = evt.getKey();
        dbg("onKey " + key);
        if (key == WatchUi.KEY_UP || key == WatchUi.KEY_DOWN) {
            // Not handled here: on the real watch UP/DOWN arrive as
            // onPreviousPage/onNextPage. Returning false lets that happen.
            return false;
        } else if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            _game.pause();
            pushPauseMenu(_game);
            return true;
        } else if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_LAP) {
            // Handled in onKeyPressed / onKeyReleased.
            return true;
        }
        return false;
    }

    function onKeyPressed(evt as WatchUi.KeyEvent) as Boolean {
        var key = evt.getKey();
        dbg("onKeyPressed " + key);
        if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_LAP) {
            _backDown = true;
            _holdDone = false;
            // A release can be lost (e.g. a menu opened while BACK was held).
            _holdTimer.stop();
            _holdTimer.start(method(:onBackHeld), HOLD_MS, false);
            return true;
        }
        return false;
    }

    function onKeyReleased(evt as WatchUi.KeyEvent) as Boolean {
        var key = evt.getKey();
        dbg("onKeyReleased " + key);
        if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_LAP) {
            _holdTimer.stop();
            if (_backDown && !_holdDone) {
                if (_game.match.canUndo()) {
                    _game.undo();
                    _view.changed();
                } else {
                    // Nothing to undo: BACK opens the pause menu, so the user can always leave.
                    _backDown = false;
                    _game.pause();
                    pushPauseMenu(_game);
                    return true;
                }
            }
            _backDown = false;
            return true;
        }
        return false;
    }

    function onBackHeld() as Void {
        dbg("onBackHeld");
        if (_backDown) {
            _holdDone = true;
            _game.swapLast();
            _view.changed();
        }
    }

    function onBack() as Boolean {
        dbg("onBack");
        return true;
    }

    function onMenu() as Boolean {
        dbg("onMenu");
        return true;
    }

    // DOWN button: point for them.
    function onNextPage() as Boolean {
        dbg("onNextPage");
        _game.point(THEM);
        _view.changed();
        return true;
    }

    // UP button: point for us.
    function onPreviousPage() as Boolean {
        dbg("onPreviousPage");
        _game.point(US);
        _view.changed();
        return true;
    }

    function onSwipe(evt as WatchUi.SwipeEvent) as Boolean {
        var dir = evt.getDirection();
        dbg("onSwipe " + dir);
        if (dir == WatchUi.SWIPE_LEFT) {
            _view.movePage(1);
        } else if (dir == WatchUi.SWIPE_RIGHT) {
            _view.movePage(-1);
        }
        return true;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        dbg("onTap");
        return true;
    }
}
