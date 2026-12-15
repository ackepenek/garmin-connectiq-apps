import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// View flow (only one or two views on the stack, so BACK can never get lost):
//   sport menu -> setup (rules) -> who serves first -> score view
//   score view + START -> menu (pushed) -> new match: setup -> who serves first -> back to the score view
class RallyApp extends Application.AppBase {
    var game as Game?;

    function initialize() {
        dbg("app.init");
        AppBase.initialize();
    }

    function onStop(state as Dictionary?) as Void {
        dbg("app.onStop");
        // App closed by the system while recording: save the activity, keep the session for "Continue".
        try {
            if (game != null) {
                (game as Game).saveIfRecording();
            }
        } catch (e) {
            dbg("onStop failed");
        }
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        dbg("app.getInitialView");
        var shots = screensStart();
        if (shots != null) {
            return shots;
        }
        if (animEnabled()) {
            var intro = new IntroView(lastSport());
            return [intro, new IntroDelegate(intro)];
        }
        return [buildSportMenu(), new SportMenuDelegate()];
    }
}

function getApp() as RallyApp {
    return Application.getApp() as RallyApp;
}

// Sport colors are for the menu and the header only. They never mean a side (US blue / THEM orange).
function sportColor(sport as Number) as Number {
    if (sport == SPORT_BADMINTON) {
        return 0xB79CFF;
    }
    if (sport == SPORT_VOLLEY) {
        return 0xFF7AB6;
    }
    return 0xC8F560;
}

function str(id as ResourceId) as String {
    try {
        var v = WatchUi.loadResource(id);
        if (v instanceof String) {
            return v;
        }
    } catch (e) {
        dbg("loadResource failed");
    }
    return "";
}

function sideName(side as Number) as String {
    return str(side == US ? Rez.Strings.Us : Rez.Strings.Them);
}

// A session that was not saved or discarded (app closed, crash or watch restart):
// [sport, rules, first server, log, results] or null.
function savedSession() as Array? {
    try {
        var v = Application.Storage.getValue(KEY_LIVE);
        if (v instanceof Dictionary) {
            var sp = v.get("sport");
            var log = v.get("log");
            if (!(sp instanceof Number) || sp < 0 || sp > 2 || !(log instanceof Array)) {
                return null;
            }
            var first = v.get("first");
            var res = v.get("res");
            if (!(res instanceof Array)) {
                res = [] as Array;
            }
            if (log.size() == 0 && res.size() == 0) {
                return null;
            }
            return [sp, cleanRules(sp, v.get("rules")), (first instanceof Number && first == THEM) ? THEM : US, log, res];
        }
    } catch (e) {
        dbg("savedSession failed");
    }
    return null;
}

function forgetSession() as Void {
    try {
        Application.Storage.deleteValue(KEY_LIVE);
    } catch (e) {
        dbg("forget failed");
    }
}

function savedRules(sport as Number) as Array<Number> {
    try {
        return cleanRules(sport, Application.Storage.getValue("rules" + sport));
    } catch (e) {
        return defaultRules(sport);
    }
}

function startGame(sport as Number, rules as Array<Number>, first as Number, log as Array?, results as Array?) as Void {
    var game = new Game(sport, rules, first, log, results);
    getApp().game = game;
    var view = new ScoreView(game);
    WatchUi.switchToView(view, new ScoreDelegate(game, view), WatchUi.SLIDE_LEFT);
}

// ---- sport menu ----

function buildSportMenu() as WatchUi.Menu2 {
    var menu = new WatchUi.CustomMenu(84, Graphics.COLOR_BLACK, {
        :title => new MenuTitle(),
        :focusItemHeight => 104
    });
    var saved = savedSession();
    if (saved != null) {
        menu.addItem(new ContinueItem(saved));
    }
    var last = null;
    try {
        last = Application.Storage.getValue("lastSport");
    } catch (e) {
        dbg("lastSport failed");
    }
    var order = [SPORT_PADEL, SPORT_BADMINTON, SPORT_VOLLEY];
    if (last instanceof Number && last >= 0 && last <= 2) {
        order.remove(last);
        order = [last].addAll(order);
    }
    for (var i = 0; i < order.size(); i++) {
        menu.addItem(new SportItem(order[i] as Number));
    }
    return menu;
}

class MenuTitle extends WatchUi.Drawable {
    function initialize() {
        Drawable.initialize({});
    }

    function draw(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        // The title area is short and the first menu item covers its bottom edge:
        // pick a font that fits and keep the text clear of both edges.
        var h = dc.getHeight();
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
        var font = fonts[2];
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getFontHeight(fonts[i]) + 20 <= h) {
                font = fonts[i];
                break;
            }
        }
        var fh = dc.getFontHeight(font);
        var y = h - fh / 2 - 12;
        if (y < fh / 2) {
            y = h / 2;
        }
        dc.drawText(dc.getWidth() / 2, y, font, "R A L L Y",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class ContinueItem extends WatchUi.CustomMenuItem {
    var data as Array;
    hidden var _text as String = "";

    function initialize(d as Array) {
        CustomMenuItem.initialize(:continue, {});
        data = d;
        try {
            var m = new Match(d[0] as Number, d[1] as Array<Number>, d[2] as Number);
            m.loadLog(d[3] as Array);
            var n = (d[4] as Array).size() + 1;
            _text = str(Rez.Strings.MatchShort) + n + " · " + (m.hasPoints() ? m.liveText() : "0-0");
        } catch (e) {
            dbg("continue text failed");
        }
    }

    function draw(dc as Graphics.Dc) as Void {
        var h = dc.getHeight();
        var cx = dc.getWidth() - System.getDeviceSettings().screenWidth / 2;
        var color = sportColor(data[0] as Number);
        if (isFocused()) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx - 170, 6, 340, h - 12, 24);
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        }
        dc.drawText(cx, h / 2 - 16, Graphics.FONT_SMALL, str(Rez.Strings.Continue), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        drawFit(dc, cx, h / 2 + 20, Graphics.FONT_XTINY, _text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 300);
    }
}

class SportItem extends WatchUi.CustomMenuItem {
    var sport as Number;

    function initialize(s as Number) {
        CustomMenuItem.initialize(s, {});
        sport = s;
    }

    function draw(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var color = sportColor(sport);
        var focused = isFocused();
        var names = [Rez.Strings.Padel, Rez.Strings.Badminton, Rez.Strings.Volleyball];
        // The item area starts right of the menu's left gutter: find the screen center in it.
        var cx = w - System.getDeviceSettings().screenWidth / 2;
        var x = cx - 140;
        if (focused) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx - 170, 6, 340, h - 12, 24);
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + 14, h / 2, 17);
            drawBall(dc, sport, x + 14, h / 2, 14, 0.5, -0.7);
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + 40, h / 2 - 16, Graphics.FONT_MEDIUM, str(names[sport]), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            drawFit(dc, x + 40, h / 2 + 20, Graphics.FONT_XTINY, rulesSummary(sport, savedRules(sport)), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER, 254);
        } else {
            drawBall(dc, sport, x + 14, h / 2, 11, 0.5, -0.7);
            dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + 40, h / 2, Graphics.FONT_SMALL, str(names[sport]), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}

class SportMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        dbg("sportMenu.onSelect " + item.getId());
        try {
            if (item instanceof ContinueItem) {
                var d = item.data;
                startGame(d[0] as Number, d[1] as Array<Number>, d[2] as Number, d[3] as Array, d[4] as Array);
                return;
            }
            var sport = (item as SportItem).sport;
            Application.Storage.setValue("lastSport", sport);
        } catch (e) {
            dbg("sportMenu failed");
        }
        if (item instanceof SportItem) {
            openSetup(item.sport, null, null);
        }
    }

    function onBack() as Void {
        dbg("sportMenu.onBack");
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// ---- rules: one menu item per rule, select = next value ----

// [title, values, labels] of rule slot i of a sport, or null when the sport has no such rule.
function ruleOption(sport as Number, i as Number) as Array? {
    if (sport == SPORT_PADEL) {
        if (i == 0) {
            return [Rez.Strings.RuleDeuce, [DEUCE_ADV, DEUCE_GOLDEN, DEUCE_STAR],
                [Rez.Strings.Advantage2, Rez.Strings.Golden2, Rez.Strings.Star2]];
        }
        if (i == 1) {
            return [Rez.Strings.RuleSets, [3, 1], [Rez.Strings.BestOf3, Rez.Strings.OneSet]];
        }
        if (i == 2) {
            return [Rez.Strings.RuleDecider, [0, 1], [Rez.Strings.FullSet, Rez.Strings.SuperTb]];
        }
        if (i == 3) {
            return [Rez.Strings.RuleLabels, [0, 1], [Rez.Strings.Labels0534, Rez.Strings.Labels15]];
        }
    } else if (sport == SPORT_BADMINTON) {
        if (i == 0) {
            return [Rez.Strings.RulePoints, [21, 15, 11], [Rez.Strings.P21, Rez.Strings.P15, Rez.Strings.P11]];
        }
        if (i == 1) {
            return [Rez.Strings.RuleGames, [3, 1], [Rez.Strings.BestOf3, Rez.Strings.OneGame]];
        }
    } else if (i == 0) {
        return [Rez.Strings.RuleSets, [5, 3], [Rez.Strings.BestOf5, Rez.Strings.BestOf3]];
    }
    return null;
}

function ruleLabel(sport as Number, i as Number, value as Number) as String {
    var o = ruleOption(sport, i);
    if (o == null) {
        return "";
    }
    var values = o[1] as Array<Number>;
    var labels = o[2] as Array<ResourceId>;
    for (var k = 0; k < values.size(); k++) {
        if (values[k] == value) {
            return str(labels[k]);
        }
    }
    return "";
}

// Short text of the rules, e.g. "Golden point · best of 3".
function rulesSummary(sport as Number, rules as Array<Number>) as String {
    var s = ruleLabel(sport, 0, rules[0]);
    if (sport != SPORT_VOLLEY) {
        s += " · " + ruleLabel(sport, 1, rules[1]);
    }
    if (sport == SPORT_PADEL && rules[1] == 3 && rules[2] == 1) {
        s += " · " + str(Rez.Strings.SuperTbShort);
    }
    return s;
}

// game == null: a new session from the sport menu. Else: the next match of the running session.
function openSetup(sport as Number, game as Game?, view as ScoreView?) as Void {
    var rules = game != null ? (game as Game).rules : savedRules(sport);
    var menu = new WatchUi.Menu2({ :title => str(Rez.Strings.NewMatch) });
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.StartMatch), str(Rez.Strings.ThenServe), :start, {}));
    for (var i = 0; i < 4; i++) {
        var o = ruleOption(sport, i);
        if (o != null) {
            menu.addItem(new WatchUi.MenuItem(str(o[0] as ResourceId), ruleLabel(sport, i, rules[i]), i, {}));
        }
    }
    WatchUi.switchToView(menu, new SetupDelegate(sport, rules.slice(0, null), game, view), WatchUi.SLIDE_LEFT);
}

class SetupDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _sport as Number;
    hidden var _rules as Array<Number>;
    hidden var _game as Game?;
    hidden var _view as ScoreView?;

    function initialize(sport as Number, rules as Array<Number>, game as Game?, view as ScoreView?) {
        Menu2InputDelegate.initialize();
        _sport = sport;
        _rules = rules;
        _game = game;
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        dbg("setup.onSelect " + id);
        if (id == :start) {
            try {
                Application.Storage.setValue("rules" + _sport, _rules as Array<Application.Storage.ValueType>);
            } catch (e) {
                dbg("rules save failed");
            }
            var view = new ServeView(_sport, _game);
            WatchUi.switchToView(view, new ServeDelegate(_sport, _rules, _game, _view), WatchUi.SLIDE_LEFT);
            return;
        }
        try {
            var i = id as Number;
            var o = ruleOption(_sport, i);
            if (o == null) {
                return;
            }
            var values = o[1] as Array<Number>;
            var k = values.indexOf(_rules[i]);
            _rules[i] = values[(k + 1) % values.size()];
            _rules = cleanRules(_sport, _rules);
            item.setSubLabel(ruleLabel(_sport, i, _rules[i]));
            WatchUi.requestUpdate();
        } catch (e) {
            dbg("rule change failed");
        }
    }

    function onBack() as Void {
        dbg("setup.onBack");
        if (_game != null) {
            // Back to the running session.
            (_game as Game).resume();
            if (_view != null) {
                (_view as ScoreView).changed();
            }
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        } else {
            WatchUi.switchToView(buildSportMenu(), new SportMenuDelegate(), WatchUi.SLIDE_RIGHT);
        }
    }
}

// ---- who serves first: UP = us, DOWN = them (the same buttons as the score) ----

class ServeView extends WatchUi.View {
    hidden var _sport as Number;
    hidden var _game as Game?;
    hidden var _timer as Timer.Timer?;
    hidden var _start as Number = 0;

    function initialize(sport as Number, game as Game?) {
        View.initialize();
        _sport = sport;
        _game = game;
    }

    // A small ball goes back and forth between the two choices (only while this screen shows).
    function onShow() as Void {
        _start = System.getTimer();
        if (!animEnabled()) {
            return;
        }
        try {
            _timer = new Timer.Timer();
            (_timer as Timer.Timer).start(method(:onFrame), FRAME_MS, true);
        } catch (e) {
            dbg("serve timer failed");
        }
    }

    function onHide() as Void {
        try {
            if (_timer != null) {
                (_timer as Timer.Timer).stop();
            }
        } catch (e) {
            dbg("serve timer stop failed");
        }
    }

    function onFrame() as Void {
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        try {
            draw(dc);
        } catch (e) {
            dbg("ServeView draw failed");
            dc.setColor(C_WHITE, C_BG);
            dc.clear();
            dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_SMALL, "UP / DOWN",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden function draw(dc as Graphics.Dc) as Void {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var names = [Rez.Strings.PadelUp, Rez.Strings.BadmintonUp, Rez.Strings.VolleyballUp];
        var head = str(names[_sport]);
        if (_game != null) {
            head += " · " + str(Rez.Strings.MatchShort) + (_game as Game).matchNumber();
        }
        dc.setColor(sportColor(_sport), Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 60, Graphics.FONT_XTINY, head, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, cx, 112, Graphics.FONT_SMALL, str(Rez.Strings.WhoServes), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 0);

        // Arcs next to the UP and DOWN buttons, rows at the same height.
        if (dc has :drawArc) {
            dc.setPenWidth(8);
            // Same order as the score screen: UP = them (top), DOWN = us (bottom).
            dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, cx - 5, Graphics.ARC_COUNTER_CLOCKWISE, ANG_UP - 11, ANG_UP + 11);
            dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, cx - 5, Graphics.ARC_COUNTER_CLOCKWISE, ANG_DOWN - 11, ANG_DOWN + 11);
            dc.setPenWidth(1);
        }
        // Ball position: 0 = at the US box, 1 = at the THEM box.
        var ph = ((System.getTimer() - _start) % 1400) / 1400.0;
        var v = ph < 0.5 ? easeInOut(ph * 2.0) : easeInOut(2.0 - ph * 2.0);
        var on = animEnabled();
        drawChoice(dc, cx, 316, on ? mix(C_US, C_WHITE, 0.45 * (1.0 - seg(v, 0.0, 0.25))) : C_US, str(Rez.Strings.Us));
        drawChoice(dc, cx, 206, on ? mix(C_THEM, C_WHITE, 0.45 * seg(v, 0.75, 1.0)) : C_THEM, str(Rez.Strings.Them));
        if (on) {
            var bx = cx + 104 + 18 * Math.sin(v * PI_F);
            var by = 316 - 110 * v;
            for (var g = 3; g >= 1; g--) {
                var vg = clamp01(v + (ph < 0.5 ? -g : g) * 0.05);
                dc.setColor(fade(C_SOFT, 0.45 + g * 0.15), Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(toN(cx + 104 + 18 * Math.sin(vg * PI_F)), toN(206 + 110 * vg), 7 - g);
            }
            drawBall(dc, _sport, bx, by, 11, ph * 12.0, ph < 0.5 ? -PI_F / 2 : PI_F / 2);
        }
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, cx, 400, Graphics.FONT_XTINY, str(Rez.Strings.ServeHint), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 0);
    }

    hidden function drawChoice(dc as Graphics.Dc, cx as Number, y as Number, color as Number, text as String) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRoundedRectangle(cx - 150, y - 38, 300, 76, 38);
        dc.setPenWidth(1);
        dc.drawText(cx, y, Graphics.FONT_MEDIUM, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class ServeDelegate extends WatchUi.BehaviorDelegate {
    hidden var _sport as Number;
    hidden var _rules as Array<Number>;
    hidden var _game as Game?;
    hidden var _view as ScoreView?;
    hidden var _done as Boolean = false;

    function initialize(sport as Number, rules as Array<Number>, game as Game?, view as ScoreView?) {
        BehaviorDelegate.initialize();
        _sport = sport;
        _rules = rules;
        _game = game;
        _view = view;
    }

    function onPreviousPage() as Boolean {
        choose(THEM);
        return true;
    }

    function onNextPage() as Boolean {
        choose(US);
        return true;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        try {
            var y = evt.getCoordinates()[1];
            choose(y < System.getDeviceSettings().screenHeight / 2 + 30 ? THEM : US);
        } catch (e) {
            dbg("serve tap failed");
        }
        return true;
    }

    function onSelect() as Boolean {
        return true;
    }

    function onMenu() as Boolean {
        return true;
    }

    function onBack() as Boolean {
        dbg("serve.onBack");
        if (!_done) {
            openSetup(_sport, _game, _view);
        }
        return true;
    }

    hidden function choose(first as Number) as Void {
        if (_done) {
            return;
        }
        _done = true;
        dbg("serve.choose " + first);
        try {
            if (_game != null) {
                var g = _game as Game;
                g.newMatch(_rules, first);
                g.resume();
                if (_view != null) {
                    (_view as ScoreView).changed();
                }
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            } else {
                // A new session replaces the unfinished one.
                forgetSession();
                startGame(_sport, _rules, first, null, null);
            }
        } catch (e) {
            dbg("serve.choose failed");
            _done = false;
        }
    }
}

// ---- menu (START) ----

function pushPauseMenu(game as Game, view as ScoreView) as Void {
    var m = game.match;
    var t = game.tally();
    var menu = new WatchUi.Menu2({ :title => str(m.over != 0 ? Rez.Strings.MatchOver : Rez.Strings.Paused) });
    var saveSub = str(Rez.Strings.MatchesShort) + " " + t[0] + "-" + t[1];
    if (m.over != 0) {
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.NewMatch), rulesSummary(game.sport, game.rules), :new, {}));
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Save), saveSub, :save, {}));
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.BackToResult), null, :resume, {}));
    } else {
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Resume), m.hasPoints() ? m.liveText() : null, :resume, {}));
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.FixScore), m.hasPoints() ? m.liveText() : null, :fix, {}));
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.ChangeServer),
            str(Rez.Strings.Serving) + " " + sideName(m.serve), :swap, {}));
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.NewMatch), rulesSummary(game.sport, game.rules), :new, {}));
        menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Save), saveSub, :save, {}));
    }
    menu.addItem(new WatchUi.ToggleMenuItem(str(Rez.Strings.Animations),
        { :enabled => str(Rez.Strings.On), :disabled => str(Rez.Strings.Off) }, :anim, animEnabled(), {}));
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Discard), null, :discard, {}));
    WatchUi.pushView(menu, new PauseMenuDelegate(game, view), WatchUi.SLIDE_UP);
}

class PauseMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _game as Game;
    hidden var _view as ScoreView;

    function initialize(game as Game, view as ScoreView) {
        Menu2InputDelegate.initialize();
        _game = game;
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        dbg("pauseMenu.onSelect " + id);
        try {
            if (id == :resume) {
                onBack();
            } else if (id == :fix) {
                pushFixMenu(_game);
            } else if (id == :swap) {
                _game.swapServe();
                onBack();
            } else if (id == :new) {
                if (_game.match.over == 0 && _game.match.hasPoints()) {
                    // Our own small menu (not a Confirmation), so the view stack stays simple: it replaces this menu.
                    var ask = new WatchUi.Menu2({ :title => str(Rez.Strings.NewMatchAsk) });
                    ask.addItem(new WatchUi.MenuItem(str(Rez.Strings.No), null, :no, {}));
                    ask.addItem(new WatchUi.MenuItem(str(Rez.Strings.YesNewMatch), _game.match.liveText(), :yes, {}));
                    WatchUi.switchToView(ask, new NewMatchAskDelegate(_game, _view), WatchUi.SLIDE_LEFT);
                } else {
                    openSetup(_game.sport, _game, _view);
                }
            } else if (id == :save) {
                _game.save();
                System.exit();
            } else if (id == :anim) {
                setAnimEnabled((item as WatchUi.ToggleMenuItem).isEnabled());
                if (!animEnabled()) {
                    _game.fx.stop();
                }
            } else if (id == :discard) {
                WatchUi.pushView(new WatchUi.Confirmation(str(Rez.Strings.DiscardAsk)),
                    new DiscardDelegate(_game), WatchUi.SLIDE_UP);
            }
        } catch (e) {
            dbg("pauseMenu failed");
        }
    }

    function onBack() as Void {
        dbg("pauseMenu.onBack");
        _game.resume();
        _view.changed();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

// "End this match?" No is first, so a fast double press cannot end a match.
class NewMatchAskDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _game as Game;
    hidden var _view as ScoreView;

    function initialize(game as Game, view as ScoreView) {
        Menu2InputDelegate.initialize();
        _game = game;
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        dbg("newMatchAsk.onSelect " + item.getId());
        if (item.getId() == :yes) {
            openSetup(_game.sport, _game, _view);
        } else {
            onBack();
        }
    }

    function onBack() as Void {
        _game.resume();
        _view.changed();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// ---- fix score: remove (current game only) or add a point for one side ----

class FixMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _game as Game;
    hidden var _menu as WatchUi.Menu2;

    function initialize(game as Game, menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _game = game;
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        dbg("fixMenu.onSelect " + id);
        try {
            if (id == :remUs) {
                _game.remove(US);
            } else if (id == :remThem) {
                _game.remove(THEM);
            } else if (id == :addUs) {
                _game.point(US);
            } else if (id == :addThem) {
                _game.point(THEM);
            }
            _menu.setTitle(_game.match.liveText());
            updateFixLabels(_menu, _game);
            WatchUi.requestUpdate();
        } catch (e) {
            dbg("fix failed");
        }
    }

    function onBack() as Void {
        dbg("fixMenu.onBack");
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

function fixLabel(game as Game, id as Symbol) as String {
    var m = game.match;
    if (id == :remUs || id == :remThem) {
        var side = id == :remUs ? US : THEM;
        return m.canRemove(side) ? m.pointLabel(side) : str(Rez.Strings.NothingToRemove);
    }
    return m.over != 0 ? str(Rez.Strings.MatchOver) : m.pointLabel(id == :addUs ? US : THEM);
}

function updateFixLabels(menu as WatchUi.Menu2, game as Game) as Void {
    var ids = [:remUs, :remThem, :addUs, :addThem];
    for (var i = 0; i < ids.size(); i++) {
        var idx = menu.findItemById(ids[i]);
        if (idx >= 0) {
            var it = menu.getItem(idx);
            if (it != null) {
                it.setSubLabel(fixLabel(game, ids[i]));
            }
        }
    }
}

function pushFixMenu(game as Game) as Void {
    var title = game.match.hasPoints() ? game.match.liveText() : str(Rez.Strings.FixScore);
    var menu = new WatchUi.Menu2({ :title => title });
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.RemoveUs), fixLabel(game, :remUs), :remUs, {}));
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.RemoveThem), fixLabel(game, :remThem), :remThem, {}));
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.AddUs), fixLabel(game, :addUs), :addUs, {}));
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.AddThem), fixLabel(game, :addThem), :addThem, {}));
    WatchUi.pushView(menu, new FixMenuDelegate(game, menu), WatchUi.SLIDE_UP);
}

class DiscardDelegate extends WatchUi.ConfirmationDelegate {
    hidden var _game as Game;

    function initialize(game as Game) {
        ConfirmationDelegate.initialize();
        _game = game;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        dbg("discard.onResponse " + response);
        if (response == WatchUi.CONFIRM_YES) {
            _game.discard();
            System.exit();
        }
        return true;
    }
}

// Debug log line: "hh:mm:ss <ms since boot> <msg>". Goes to GARMIN/APPS/LOGS/RALLY.TXT on the watch.
// Debug logs stay on until the passcode freeze is understood. Set to false for a store release.
const DEBUG = true;

function dbg(msg as String) as Void {
    if (!DEBUG) {
        return;
    }
    var t = System.getClockTime();
    System.println(t.hour.format("%02d") + ":" + t.min.format("%02d") + ":" + t.sec.format("%02d") +
        " " + System.getTimer() + " " + msg);
}
