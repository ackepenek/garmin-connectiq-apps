import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// Buttons:
//   UP = us +1, DOWN = them +1
//   BACK = undo, hold BACK = give the last point to the other side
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
        if (key == WatchUi.KEY_UP) {
            _game.point(US);
        } else if (key == WatchUi.KEY_DOWN) {
            _game.point(THEM);
        } else if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            _game.pause();
            pushPauseMenu(_game);
            return true;
        } else if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_LAP) {
            // Handled in onKeyPressed / onKeyReleased.
            return true;
        } else {
            return false;
        }
        _view.changed();
        return true;
    }

    function onKeyPressed(evt as WatchUi.KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_LAP) {
            _backDown = true;
            _holdDone = false;
            _holdTimer.start(method(:onBackHeld), HOLD_MS, false);
            return true;
        }
        return false;
    }

    function onKeyReleased(evt as WatchUi.KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_LAP) {
            _holdTimer.stop();
            if (_backDown && !_holdDone) {
                _game.undo();
                _view.changed();
            }
            _backDown = false;
            return true;
        }
        return false;
    }

    function onBackHeld() as Void {
        if (_backDown) {
            _holdDone = true;
            _game.swapLast();
            _view.changed();
        }
    }

    function onBack() as Boolean {
        return true;
    }

    function onMenu() as Boolean {
        return true;
    }

    function onNextPage() as Boolean {
        return true;
    }

    function onPreviousPage() as Boolean {
        return true;
    }

    function onSwipe(evt as WatchUi.SwipeEvent) as Boolean {
        var dir = evt.getDirection();
        if (dir == WatchUi.SWIPE_LEFT) {
            _view.movePage(1);
        } else if (dir == WatchUi.SWIPE_RIGHT) {
            _view.movePage(-1);
        }
        return true;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        return true;
    }
}
