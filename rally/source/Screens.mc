import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Screenshot mode for the store pictures. Only in the build made with screens.jungle
// (monkey.jungle excludes the "screens" annotation, screens.jungle excludes "normal").
// It opens a padel match in the middle of the second set and shows each page in turn.
// Before each page is ready it prints "SHOT <n> <name>" so tools/screens.sh knows when to capture.

const SHOT_STEP_MS = 1000;
const SHOT_TICKS = 4;   // one page every 4 s: 3 s to settle, then the capture

(:normal)
function screensStart() as [WatchUi.Views, WatchUi.InputDelegates]? {
    return null;
}

(:screens)
function screensStart() as [WatchUi.Views, WatchUi.InputDelegates]? {
    var rules = savedRules(SPORT_PADEL);
    rules[3] = 1;   // point names 15, 30, 40 (clearer in the store than 5, 3, 4)
    var game = new Game(SPORT_PADEL, rules, US, screensLog(), null);
    getApp().game = game;
    var view = new ScoreView(game);
    new ScreensDriver(view).start();
    return [view, new ScoreDelegate(game, view)];
}

// Set 1 won 6-4 by us, set 2 at 3-2, game at 30-15.
(:screens)
function screensLog() as Array {
    var log = [] as Array;
    var games = [US, THEM, US, THEM, US, THEM, US, THEM, US, US, US, THEM, THEM, US, US];
    for (var i = 0; i < games.size(); i++) {
        var w = games[i];
        var l = w == US ? THEM : US;
        log.addAll([w, l, w, l, w, w]);   // 40-30, then the game
    }
    log.addAll([US, THEM, US]);
    return log;
}

(:screens)
class ScreensDriver {
    hidden var _view as ScoreView;
    hidden var _timer as Timer.Timer = new Timer.Timer();
    hidden var _tick as Number = 0;
    hidden const NAMES = ["score", "court", "momentum", "match", "stats"];

    function initialize(view as ScoreView) {
        _view = view;
    }

    function start() as Void {
        _timer.start(method(:onStep), SHOT_STEP_MS, true);
    }

    function onStep() as Void {
        _tick += 1;
        var page = _tick / SHOT_TICKS;
        if (page >= NAMES.size()) {
            System.println("SHOT done");
            _timer.stop();
            return;
        }
        var t = _tick % SHOT_TICKS;
        if (t == 0) {
            _view.movePage(1);
        } else if (t == SHOT_TICKS - 1) {
            System.println("SHOT " + (page + 1) + " " + NAMES[page]);
        }
    }
}
