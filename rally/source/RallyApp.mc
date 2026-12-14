import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class RallyApp extends Application.AppBase {
    var game as Game?;

    function initialize() {
        dbg("app.init");
        AppBase.initialize();
    }

    function onStop(state as Dictionary?) as Void {
        dbg("app.onStop");
        // App closed by the system while recording: keep the match.
        if (game != null) {
            (game as Game).saveIfRecording();
        }
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        dbg("app.getInitialView");
        return [buildSportMenu(), new SportMenuDelegate()];
    }
}

function getApp() as RallyApp {
    return Application.getApp() as RallyApp;
}

function sportColor(sport as Number) as Number {
    if (sport == SPORT_BADMINTON) {
        return 0xFFB23F;
    }
    if (sport == SPORT_VOLLEY) {
        return 0x5AA9FF;
    }
    return 0xC8F560;
}

function str(id as ResourceId) as String {
    return WatchUi.loadResource(id) as String;
}

// ---- sport menu ----

function buildSportMenu() as WatchUi.Menu2 {
    var menu = new WatchUi.CustomMenu(84, Graphics.COLOR_BLACK, {
        :title => new MenuTitle(),
        :focusItemHeight => 104
    });
    var last = Application.Storage.getValue("lastSport");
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
        dc.drawText(dc.getWidth() / 2, dc.getHeight() - 12, Graphics.FONT_SMALL, "R A L L Y",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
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
        var rules = [Rez.Strings.PadelRule, Rez.Strings.BadmintonRule, Rez.Strings.VolleyballRule];
        // The item area starts right of the menu's left gutter: find the screen center in it.
        var cx = w - System.getDeviceSettings().screenWidth / 2;
        var x = cx - 140;
        if (focused) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx - 170, 6, 340, h - 12, 24);
            dc.setColor(0x08090B, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + 14, h / 2, 9);
            dc.drawText(x + 40, h / 2 - 16, Graphics.FONT_MEDIUM, str(names[sport]), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(x + 40, h / 2 + 20, Graphics.FONT_XTINY, str(rules[sport]), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + 14, h / 2, 9);
            dc.setColor(0xD5D9E0, Graphics.COLOR_TRANSPARENT);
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
        var sport = (item as SportItem).sport;
        Application.Storage.setValue("lastSport", sport);
        var game = new Game(sport);
        getApp().game = game;
        var view = new ScoreView(game);
        WatchUi.switchToView(view, new ScoreDelegate(game, view), WatchUi.SLIDE_LEFT);
    }

    function onBack() as Void {
        dbg("sportMenu.onBack");
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// ---- pause menu ----

class PauseMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _game as Game;

    function initialize(game as Game) {
        Menu2InputDelegate.initialize();
        _game = game;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        dbg("pauseMenu.onSelect " + item.getId());
        var id = item.getId();
        if (id == :resume) {
            onBack();
        } else if (id == :save) {
            _game.save();
            System.exit();
        } else if (id == :discard) {
            WatchUi.pushView(new WatchUi.Confirmation(str(Rez.Strings.DiscardAsk)),
                new DiscardDelegate(_game), WatchUi.SLIDE_UP);
        }
    }

    function onBack() as Void {
        dbg("pauseMenu.onBack");
        _game.resume();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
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

function pushPauseMenu(game as Game) as Void {
    var menu = new WatchUi.Menu2({ :title => str(Rez.Strings.Paused) });
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Resume), null, :resume, {}));
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Save), game.match.scoreText(), :save, {}));
    menu.addItem(new WatchUi.MenuItem(str(Rez.Strings.Discard), null, :discard, {}));
    WatchUi.pushView(menu, new PauseMenuDelegate(game), WatchUi.SLIDE_UP);
}

// Debug log line: "hh:mm:ss <ms since boot> <msg>". Goes to GARMIN/APPS/LOGS/RALLY.TXT on the watch.
function dbg(msg as String) as Void {
    var t = System.getClockTime();
    System.println(t.hour.format("%02d") + ":" + t.min.format("%02d") + ":" + t.sec.format("%02d") +
        " " + System.getTimer() + " " + msg);
}
