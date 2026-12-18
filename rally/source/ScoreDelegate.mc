import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Buttons only. The score rows on screen are in the same order as the buttons:
//   UP    = point for THEM (top row: the far side of the court)
//   DOWN  = point for US (bottom row: our side)
//   BACK  = undo the last point (menu when there is nothing to undo); on another page: back to the Score page only
//   START = menu: resume, fix score, change server, new match, save, discard
//   hold UP (onMenu) or swipe left/right = Score / Court / Momentum / Match / Stats pages
//     (view only, the Score page comes back by itself)
//
// Touch-only watches (no UP and no DOWN button, like venu3 or vivoactive5): a tap on the Score page scores,
// above the divider line = THEM, below = US, the same order as the rows. Else there is no way to score.
//
// On button watches touch never scores. The watch turns some touch gestures into the same behaviors as the buttons
// (tap = onSelect, swipe up/down/left = onNextPage/onPreviousPage, edge swipe = onBack). So a behavior counts only
// when its button was really pressed (onKeyPressed); else a page behavior only moves the page.
// UP, DOWN and BACK count as seen from the start when the watch lists them in inputButtons. Another button
// the watch never reports a press for is trusted, so it can never stop working (but an unseen BACK never opens the menu).
// The handlers return true, so the system never takes a default action (like exit).
// try/catch only catches Lang.Exception; null, array and type errors still crash, so values are checked first.
class ScoreDelegate extends WatchUi.BehaviorDelegate {
    hidden var _game as Game;
    hidden var _view as ScoreView;
    hidden var _seen as Dictionary<Number, Boolean> = {} as Dictionary<Number, Boolean>;
    hidden var _pressAt as Dictionary<Number, Number> = {} as Dictionary<Number, Number>;
    hidden var _pending as Array? = null;   // [action, key, time] of a behavior that came before its key press
    hidden var _lastPointAt as Number = -100000;
    hidden var _tapScores as Boolean = false;   // touch-only watch: a tap scores
    hidden var _tooFast as String? = null;      // toast text, loaded on the first blocked press

    hidden const PRESS_MS = 1200;    // a behavior must follow its key press within this time
    hidden const PENDING_MS = 400;   // or its key press must follow within this time
    hidden const LOCK_MS = 600;      // a second point this fast after the last one is ignored

    hidden const ACT_US = 0;
    hidden const ACT_THEM = 1;
    hidden const ACT_BACK = 2;
    hidden const ACT_MENU = 3;

    function initialize(game as Game, view as ScoreView) {
        BehaviorDelegate.initialize();
        _game = game;
        _view = view;
        try {
            var ds = System.getDeviceSettings();
            if (ds.isTouchScreen && (ds has :inputButtons)) {
                var b = ds.inputButtons;
                _tapScores = (b & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) == 0;
                // Touch watch with real UP / DOWN buttons: a swipe must not score before the first press.
                if ((b & System.BUTTON_INPUT_UP) != 0) {
                    _seen.put(WatchUi.KEY_UP, true);
                }
                if ((b & System.BUTTON_INPUT_DOWN) != 0) {
                    _seen.put(WatchUi.KEY_DOWN, true);
                }
                // A swipe right arrives as onBack: with a real BACK button it must not undo a point.
                if ((b & System.BUTTON_INPUT_ESC) != 0) {
                    _seen.put(WatchUi.KEY_ESC, true);
                }
            }
        } catch (e) {
            dbg("input check failed");
        }
    }

    // ---- raw keys: only to know that a button was really pressed ----

    function onKeyPressed(evt as WatchUi.KeyEvent) as Boolean {
        try {
            var k = normKey(evt.getKey());
            var now = System.getTimer();
            dbg("onKeyPressed " + k);
            _seen.put(k, true);
            _pressAt.put(k, now);
            if (k == WatchUi.KEY_UP || k == WatchUi.KEY_DOWN) {
                // A real UP or DOWN button: touch must never score on this watch.
                _tapScores = false;
            }
            var p = _pending;
            if (p != null && p[1] == k && now - (p[2] as Number) < PENDING_MS) {
                _pending = null;
                _pressAt.put(k, -100000);
                run(p[0] as Number);
            }
        } catch (e) {
            dbg("onKeyPressed failed");
        }
        return false;
    }

    // Only real buttons arrive here. START comes here (not as onSelect, see there).
    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        var k = normKey(evt.getKey());
        dbg("onKey " + k);
        if (k == WatchUi.KEY_ENTER) {
            run(ACT_MENU);
            return true;
        }
        // The other buttons arrive as behaviors below.
        return false;
    }

    // ---- behaviors ----

    // Without its button press (a swipe), previous / next page only moves the page.
    function onPreviousPage() as Boolean {
        dbg("onPreviousPage");
        gate(ACT_THEM, WatchUi.KEY_UP, -1);
        return true;
    }

    function onNextPage() as Boolean {
        dbg("onNextPage");
        gate(ACT_US, WatchUi.KEY_DOWN, 1);
        return true;
    }

    function onBack() as Boolean {
        dbg("onBack");
        gate(ACT_BACK, WatchUi.KEY_ESC, 0);
        return true;
    }

    // A tap also arrives here first, before onTap. Return false: a tap goes on to onTap,
    // a real START press goes on to onKey (checked in the simulator on venu3).
    function onSelect() as Boolean {
        dbg("onSelect");
        return false;
    }

    // Hold UP: next page, so the pages work without touch too.
    function onMenu() as Boolean {
        dbg("onMenu");
        try {
            _view.movePage(1);
        } catch (e) {
            dbg("onMenu failed");
        }
        return true;
    }

    // ---- touch: pages (and the score on touch-only watches) ----

    function onSwipe(evt as WatchUi.SwipeEvent) as Boolean {
        try {
            var dir = evt.getDirection();
            dbg("onSwipe " + dir);
            if (dir == WatchUi.SWIPE_LEFT) {
                _view.movePage(1);
            } else if (dir == WatchUi.SWIPE_RIGHT) {
                _view.movePage(-1);
            }
        } catch (e) {
            dbg("onSwipe failed");
        }
        return true;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        dbg("onTap");
        try {
            if (_view.page() != 0) {
                // Another page: the tap only brings the Score page back.
                _view.changed();
                return true;
            }
            if (!_tapScores) {
                return true;
            }
            // The THEM digits go down to the divider line at y 260 (design pixels).
            var y = evt.getCoordinates()[1];
            run(y < S(261) ? ACT_THEM : ACT_US);
        } catch (e) {
            dbg("onTap failed");
        }
        return true;
    }

    function onHold(evt as WatchUi.ClickEvent) as Boolean {
        dbg("onHold");
        return true;
    }

    // ---- internal ----

    hidden function normKey(k as Number) as Number {
        if (k == WatchUi.KEY_START) {
            return WatchUi.KEY_ENTER;
        }
        if (k == WatchUi.KEY_LAP) {
            return WatchUi.KEY_ESC;
        }
        return k;
    }

    // Runs the action when its button was pressed. A touch-made behavior only moves the page
    // by step (0 = nothing).
    hidden function gate(action as Number, key as Number, step as Number) as Void {
        try {
            var now = System.getTimer();
            if (_tapScores && step != 0) {
                // Touch-only watch: there is no UP / DOWN button, so this was a swipe.
                _view.movePage(step);
                return;
            }
            if (!_seen.hasKey(key)) {
                if (action == ACT_BACK && _view.page() == 0 && !_game.match.canUndo()) {
                    // Maybe an edge swipe: it must not open the menu. START opens it.
                    dbg("gate: unseen BACK, nothing to undo");
                    return;
                }
                run(action);
                return;
            }
            var t = _pressAt.get(key);
            if (t != null && now - t < PRESS_MS) {
                // One press, one action.
                _pressAt.put(key, -100000);
                run(action);
                return;
            }
            // Maybe the key press comes right after the behavior: wait for it a moment.
            // Move the page now; if the press comes, run() goes back to the Score page anyway.
            _pending = [action, key, now];
            dbg("gate: wait for key " + key);
            if (step != 0) {
                _view.movePage(step);
            }
        } catch (e) {
            dbg("gate failed");
        }
    }

    hidden function run(action as Number) as Void {
        try {
            if (action == ACT_BACK && _view.page() != 0) {
                // BACK on the Court, Momentum, Match or Stats page: back to the Score page, no undo.
                _view.changed();
                return;
            }
            _view.wake();
            if (action == ACT_US || action == ACT_THEM) {
                score(action == ACT_US ? US : THEM);
            } else if (action == ACT_BACK) {
                back();
            } else {
                openMenu();
            }
        } catch (e) {
            dbg("run failed");
        }
    }

    hidden function score(side as Number) as Void {
        var now = System.getTimer();
        if (now - _lastPointAt < LOCK_MS) {
            dbg("score: too fast, ignored");
            _game.blocked();
            if (_tooFast == null) {
                _tooFast = str(Rez.Strings.TooFast);
            }
            _game.toastText = _tooFast;
            _game.toastColor = C_WHITE;
            _game.toastUntil = now + 1200;
            WatchUi.requestUpdate();
            return;
        }
        if (_game.point(side) != 0) {
            _lastPointAt = now;
        }
        _view.changed();
    }

    hidden function back() as Void {
        if (_game.match.canUndo()) {
            _game.undo();
            // An undo right after a point must not be blocked by the lockout of the next point.
            _lastPointAt = -100000;
            _view.changed();
        } else {
            // Nothing to undo: BACK opens the menu, so the user can always leave.
            openMenu();
        }
    }

    // The menu pauses the recording on purpose, like native Garmin activities (user decision 2026-12-18).
    // PauseMenuDelegate.onBack and the other ways out call resume().
    hidden function openMenu() as Void {
        try {
            _game.pause();
        } catch (e) {
            dbg("pause failed");
        }
        uiVibe(VIBE_PAUSE);
        pushPauseMenu(_game, _view);
    }
}
