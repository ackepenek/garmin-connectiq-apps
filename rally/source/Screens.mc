import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Screenshot mode for the store pictures. Only in the build made with screens.jungle
// (monkey.jungle excludes the "screens" annotation, screens.jungle excludes "normal").
// It opens a padel match in the middle of the second set and shows each page in turn,
// then the score screen of badminton, volleyball, tennis and squash, then the court page of tennis and squash.
// Before each page is ready it prints "SHOT <n> <name>" so tools/screens.sh knows when to capture.

const SHOT_STEP_MS = 1000;
const SHOT_TICKS = 4;   // one page every 4 s: 3 s to settle, then the capture

(:normal)
function screensStart() as [WatchUi.Views, WatchUi.InputDelegates]? {
    return null;
}

// Activity values for the store pictures: [heart rate, timer ms, kcal].
// The simulator has no activity data, so the pictures would show "--" and 0:02.
// null = use the real activity info (normal and anims builds).
(:normal)
function screensFakeActivity() as Array<Number>? {
    return null;
}

(:anims)
function screensFakeActivity() as Array<Number>? {
    return null;
}

(:screens)
function screensFakeActivity() as Array<Number>? {
    return [142, 3160000, 486];   // 142 bpm, 52:40, 486 kcal: fits one and a half sets of padel
}

(:screens)
function screensStart() as [WatchUi.Views, WatchUi.InputDelegates]? {
    var rules = defaultRules(SPORT_PADEL);   // point names 0-15-30-40, the default
    var game = new Game(SPORT_PADEL, rules, US, screensLog(), null);
    screensFakeTimes(game);
    getApp().game = game;
    var view = new ScoreView(game);
    new ScreensDriver(view).start();
    return [view, new ScoreDelegate(game, view)];
}

// The match started with the fake activity timer, and points took 34 s on average
// (93 padel points in 52:40). Without this the stats page shows "0:18" and "--".
(:screens)
function screensFakeTimes(game as Game) as Void {
    var ms = (screensFakeActivity() as Array<Number>)[1];
    game.setMatchMs(ms);
    game.pointTimes = [ms - 34000, ms] as Array<Number>;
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
    hidden const NAMES = ["score", "court", "momentum", "match", "stats", "serve"];

    function initialize(view as ScoreView) {
        _view = view;
    }

    function start() as Void {
        _timer.start(method(:onStep), SHOT_STEP_MS, true);
    }

    function onStep() as Void {
        _tick += 1;
        var page = _tick / SHOT_TICKS;
        var extra = page - NAMES.size();
        if (extra >= EXTRA_SPORTS.size()) {
            System.println("SHOT done");
            _timer.stop();
            return;
        }
        var t = _tick % SHOT_TICKS;
        if (extra < 0) {
            if (t == 0) {
                _view.movePage(1);
            } else if (t == SHOT_TICKS - 1) {
                System.println("SHOT " + (page + 1) + " " + NAMES[page]);
            }
            return;
        }
        // After the padel pages: the score screen of the other sports, numbered from 08.
        if (t == 0) {
            var sport = EXTRA_SPORTS[extra] as Number;
            // Only one activity session can record at a time.
            var old = getApp().game;
            if (old != null) {
                (old as Game).discard();
            }
            var game = new Game(sport, defaultRules(sport), US, screensSportLog(sport), null);
            game.toastText = null;
            screensFakeTimes(game);
            getApp().game = game;
            _view = new ScoreView(game);
            WatchUi.switchToView(_view, new ScoreDelegate(game, _view), WatchUi.SLIDE_IMMEDIATE);
            for (var i = 0; i < (EXTRA_PAGES[extra] as Number); i++) {
                _view.movePage(1);
            }
        } else if (t == SHOT_TICKS - 1) {
            System.println("SHOT " + (8 + extra) + " " + EXTRA_NAMES[extra]);
        }
    }

    // Page of each shot: 0 = score, 1 = court. Names are letters only (tools/screens.sh reads [a-z]+).
    hidden const EXTRA_SPORTS = [SPORT_BADMINTON, SPORT_VOLLEY, SPORT_TENNIS, SPORT_SQUASH, SPORT_TENNIS, SPORT_SQUASH];
    hidden const EXTRA_PAGES = [0, 0, 0, 0, 1, 1];
    hidden const EXTRA_NAMES = ["badminton", "volleyball", "tennis", "squash", "tenniscourt", "squashcourt"];
}

// Tennis: the same match as padel (set 1 won 6-4, set 2 at 3-2, game at 30-15).
// Badminton: game 1 won 21-17, game 2 at 18-15. Volleyball: set 1 won 25-22, set 2 at 19-17.
// Squash: games 11-6, 8-11, 11-9, game 4 at 9-7.
// Plan: per set [winner, points each, then points in a row for the winner].
(:screens)
function screensSportLog(sport as Number) as Array {
    if (sport == SPORT_TENNIS) {
        return screensLog();
    }
    var plan = [[US, 22, 3], [US, 17, 2]];
    if (sport == SPORT_BADMINTON) {
        plan = [[US, 17, 4], [US, 15, 3]];
    } else if (sport == SPORT_SQUASH) {
        plan = [[US, 6, 5], [THEM, 8, 3], [US, 9, 2], [US, 7, 2]];
    }
    var log = [] as Array;
    for (var g = 0; g < plan.size(); g++) {
        var set = plan[g] as Array<Number>;
        for (var i = 0; i < set[1]; i++) {
            log.addAll([US, THEM]);
        }
        for (var i = 0; i < set[2]; i++) {
            log.add(set[0]);
        }
    }
    return log;
}

// Animation mode for the README GIFs. Only in the build made with anims.jungle.
// For each sport it shows the score screen ("SHOT <n> <sport>"), then wins the next game or set
// once per scene of ANIM_PLAN. Before each scene it prints "ANIM <sport>-<scene> <ms>",
// so tools/anims.sh knows which part of its screen recording to cut.

(:anims)
const ANIM_PLAN = [
    [SPORT_PADEL, SC_SIGNATURE, SC_SLOWMO, SC_ARENA, SC_TROPHY],
    [SPORT_BADMINTON, SC_SIGNATURE, SC_SLOWMO, SC_SMASH],
    [SPORT_VOLLEY, SC_SIGNATURE, SC_SPIN, SC_FIREWORKS],
    [SPORT_TENNIS, SC_SMASH, SC_NETCORD, SC_LOB],
    [SPORT_SQUASH, SC_ZOOM, SC_COMET, SC_FIREWORKS]
];
(:anims)
const ANIM_SCENES = ["smash", "signature", "netcord", "rally", "lob", "bounce", "zoom", "comet", "spin",
    "fireworks", "duel", "slowmo", "arena", "second", "trophy", "final", "comeback", "saved", "run"];
(:anims)
const ANIM_SPORTS = ["padel", "badminton", "volleyball", "tennis", "squash"];

(:anims)
function screensStart() as [WatchUi.Views, WatchUi.InputDelegates]? {
    var d = new AnimDriver();
    var pair = d.makeView(0);
    d.start();
    return pair;
}

// Padel and tennis: set 1 won 6-4, set 2 at 3-2, game at 40-15. Badminton: 20-15. Volleyball: 24-20.
// Squash: 10-6. The next point of US wins a game (padel, tennis) or a set, which plays a scene.
(:anims)
function animLog(sport as Number) as Array {
    var log = [] as Array;
    if (sport == SPORT_PADEL || sport == SPORT_TENNIS) {
        var games = [US, THEM, US, THEM, US, THEM, US, THEM, US, US, US, THEM, THEM, US, US];
        for (var i = 0; i < games.size(); i++) {
            var w = games[i];
            var l = w == US ? THEM : US;
            log.addAll([w, l, w, l, w, w]);
        }
        log.addAll([US, THEM, US, US]);
        return log;
    }
    var both = 20;      // volleyball
    var lead = 4;
    if (sport == SPORT_BADMINTON) {
        both = 15;
        lead = 5;
    } else if (sport == SPORT_SQUASH) {
        both = 6;
        lead = 4;
    }
    for (var i = 0; i < both; i++) {
        log.addAll([US, THEM]);
    }
    for (var i = 0; i < lead; i++) {
        log.add(US);
    }
    return log;
}

// No vibration in the anims build: the haptics timer and the driver timer together
// pass the timer limit of the watch ("Too Many Timers"). It replaces the shared Haptics (haptics()).
(:anims)
class QuietHaptics extends Haptics {
    function initialize() {
        Haptics.initialize();
    }

    function play(steps as Array<Number>, extra as Array<Number>?) as Void {
    }
}

(:anims)
class AnimGame extends Game {
    function initialize(s as Number, r as Array<Number>?, firstServer as Number, savedLog as Array?, savedResults as Array?) {
        if (!(gHaptics instanceof QuietHaptics)) {
            gHaptics = new QuietHaptics();
        }
        Game.initialize(s, r, firstServer, savedLog, savedResults);
        _haptics = gHaptics as Haptics;
    }
}

(:anims)
class AnimDriver {
    hidden var _timer as Timer.Timer = new Timer.Timer();
    hidden var _sport as Number = 0;
    hidden var _step as Number = 0;     // 0: score shot, then one per scene
    hidden var _undo as Boolean = false;
    hidden var _game as Game?;

    function initialize() {
    }

    function makeView(i as Number) as [WatchUi.Views, WatchUi.InputDelegates] {
        var sport = (ANIM_PLAN[i] as Array<Number>)[0];
        var rules = defaultRules(sport);
        if (_game != null) {
            (_game as Game).discard();
        }
        var game = new AnimGame(sport, rules, US, animLog(sport), null);
        game.toastText = null;
        getApp().game = game;
        _game = game;
        var view = new ScoreView(game);
        return [view, new ScoreDelegate(game, view)];
    }

    function start() as Void {
        later(3000);
    }

    hidden function later(ms as Number) as Void {
        _timer.start(method(:onStep), ms, false);
    }

    function onStep() as Void {
        var plan = ANIM_PLAN[_sport] as Array<Number>;
        var game = _game as Game;
        if (_undo) {
            _undo = false;
            game.undo();
            game.toastText = null;
            later(1200);
            return;
        }
        if (_step == 0) {
            System.println("SHOT " + (_sport + 1) + " " + ANIM_SPORTS[_sport]);
            _step = 1;
            later(1000);
            return;
        }
        if (_step >= plan.size()) {
            _sport += 1;
            if (_sport >= ANIM_PLAN.size()) {
                System.println("SHOT done");
                return;
            }
            _step = 0;
            var pair = makeView(_sport);
            WatchUi.switchToView(pair[0], pair[1], WatchUi.SLIDE_IMMEDIATE);
            later(3000);
            return;
        }
        var sc = plan[_step];
        game.point(US);
        var fx = game.fx;
        var now = System.getTimer();
        fx.stop();
        fx.scene = sc;
        fx.side = US;
        fx.at = now;
        fx.dur = SCENE_MS[sc] as Number;
        game.overlayUntil = now + fx.dur + 2000;
        WatchUi.requestUpdate();
        System.println("ANIM " + ANIM_SPORTS[_sport] + "-" + ANIM_SCENES[sc] + " " + fx.dur);
        _step += 1;
        _undo = true;
        later(fx.dur + 2400);
    }
}
