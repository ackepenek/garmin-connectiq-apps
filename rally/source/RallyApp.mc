import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// View flow (only one or two views on the stack, so BACK can never get lost):
//   sport menu -> setup (rules) -> who serves first -> score view
//   first time only: sport menu -> wrist tip -> setup (each replaces the one before)
//   score view + START -> menu (pushed) -> new match: setup -> who serves first -> back to the score view
class RallyApp extends Application.AppBase {
    var game as Game?;

    function initialize() {
        AppBase.initialize();
        printNotes();
        note("app.init " + APP_VERSION);
        initLayout();
    }

    function onStop(state as Dictionary?) as Void {
        note("app.onStop");
        // App closed by the system while recording: save the activity, keep the session for "Continue".
        try {
            if (game != null) {
                (game as Game).saveIfRecording();
                (game as Game).appEnds();
            }
        } catch (e) {
            note("onStop failed");
        }
        note("app.onStop end");
        releaseAll();
    }

    // AMOLED: the display mode changed (on, low power, off). Views read System.getDisplayMode() in onUpdate.
    function onDisplayModeChanged() as Void {
        WatchUi.requestUpdate();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        dbg("app.getInitialView");
        // Always read, so an old flag does not stay.
        gSysClosed = takeSystemClosed();
        var shots = screensStart();
        if (shots != null) {
            return shots;
        }
        // An unfinished session: straight to the menu with "Continue", no intro first.
        if (animEnabled() && savedSession() == null) {
            var intro = new IntroView(lastSport());
            return [intro, new IntroDelegate(intro)];
        }
        var menu = buildSportMenu();
        return [menu, new SportMenuDelegate(menu)];
    }
}

var gQuit as Boolean = false;
var gSysClosed as Boolean = false;   // the system closed Rally during the last recording

// The only way out of the app. One press can arrive as more than one event: the app must exit once only.
function quitApp() as Void {
    if (gQuit) {
        return;
    }
    gQuit = true;
    releaseAll();
    System.exit();
}

// Nothing of Rally may go on after the exit: no vibration pattern, no pictures in the shared graphics memory.
function releaseAll() as Void {
    haptics().stop();
    gSprites = {} as Dictionary<String, Graphics.BufferedBitmapReference>;
    gSprWant = {} as Dictionary<String, Array>;
}

function getApp() as RallyApp {
    return Application.getApp() as RallyApp;
}

// Sport colors are for the menu and the header only. They never mean a side (US blue / THEM orange),
// so none of them is close to those two or to the padel lime: tennis is cream, squash is tan.
function sportColor(sport as Number) as Number {
    if (sport == SPORT_BADMINTON) {
        return 0xB79CFF;
    }
    if (sport == SPORT_VOLLEY) {
        return 0xFF7AB6;
    }
    if (sport == SPORT_TENNIS) {
        return 0xF2E8C9;
    }
    if (sport == SPORT_SQUASH) {
        return 0xD9B38C;
    }
    return 0xC8F560;
}

// Strings already loaded, by resource id. Pages and effects call str() on every frame;
// loadResource each time is slow. The language does not change while the app runs.
var gStrs as Dictionary<ResourceId, String> = {} as Dictionary<ResourceId, String>;

function str(id as ResourceId) as String {
    var c = gStrs.get(id);
    if (c != null) {
        return c;
    }
    try {
        var v = WatchUi.loadResource(id);
        if (v instanceof String) {
            gStrs.put(id, v);
            return v;
        }
    } catch (e) {
        dbg("loadResource failed");
    }
    return "";
}

// A session that was not saved or discarded (app closed, crash or watch restart):
// [sport, rules, first server, log, results, saved at (seconds, null in old saves)] or null.
function savedSession() as Array? {
    try {
        var v = Application.Storage.getValue(KEY_LIVE);
        if (v instanceof Dictionary) {
            var sp = v.get("sport");
            var log = v.get("log");
            if (!(sp instanceof Number) || sp < 0 || sp >= SPORT_COUNT || !(log instanceof Array)) {
                return null;
            }
            // A newer save format (after a downgrade) is not read; a missing "v" is the first format.
            var ver = v.get("v");
            if (ver != null && (!(ver instanceof Number) || ver > SAVE_VERSION)) {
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
            var at = v.get("at");
            return [sp, cleanRules(sp, v.get("rules")), (first instanceof Number && first == THEM) ? THEM : US, log, res,
                at instanceof Number ? at : null];
        }
    } catch (e) {
        dbg("savedSession failed");
    }
    return null;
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
    WatchUi.switchToView(view, new ScoreDelegate(game, view), WatchUi.SLIDE_IMMEDIATE);
}

// ---- sport menu ----

const STALE_SEC = 12 * 3600;   // an unfinished session older than this is not the first row any more

function buildSportMenu() as WatchUi.Menu2 {
    var saved = savedSession();
    var closed = gSysClosed && saved != null;
    var menu = rmenuWithFooter(closed ? new RTitle(str(Rez.Strings.WatchClosed), str(Rez.Strings.MatchSaved), C_WARN) :
        new RTitle(null, "R A L L Y", C_WHITE));
    var cont = null;
    var stale = false;
    if (saved != null) {
        var text = "";
        try {
            var m = new Match(saved[0] as Number, saved[1] as Array<Number>, saved[2] as Number);
            m.loadLog(saved[3] as Array);
            var before = (saved[4] as Array).size();
            // The match number only when there is more than one: a long score needs the room.
            text = (before > 0 ? str(Rez.Strings.MatchShort) + (before + 1) + " · " : "") + (m.hasPoints() ? m.liveText() : "0-0");
        } catch (e) {
            dbg("continue text failed");
        }
        var at = saved[5];
        if (at instanceof Number) {
            var when = savedWhen(at);
            if (when.length() > 0) {
                text += " · " + when;
            }
            // After a system close "Continue" is always the first row.
            stale = !closed && Time.now().value() - at > STALE_SEC;
        }
        var c = new RItem(:continue, str(Rez.Strings.Continue), text, IC_PLAY, sportColor(saved[0] as Number));
        c.data = saved;
        cont = c;
        if (!stale) {
            menu.addItem(c);
        }
        if (closed) {
            menu.addItem(new RItem(:recordOff, "", null, IC_X, C_WARN));
        }
    }
    var last = null;
    try {
        last = Application.Storage.getValue("lastSport");
    } catch (e) {
        dbg("lastSport failed");
    }
    var order = [SPORT_PADEL, SPORT_TENNIS, SPORT_BADMINTON, SPORT_SQUASH, SPORT_VOLLEY];
    if (last instanceof Number && last >= 0 && last < SPORT_COUNT) {
        order.remove(last);
        order = [last].addAll(order);
    }
    var names = sportNameIds();
    for (var i = 0; i < order.size(); i++) {
        var s = order[i] as Number;
        // The rules text is made once here, not on every frame of the scroll.
        var it = new RItem(s, str(names[s] as ResourceId), rulesSummary(s, savedRules(s)), IC_BALL, sportColor(s));
        it.sport = s;
        menu.addItem(it);
        if (i == 0 && stale) {
            // An old session (from yesterday or so): a new match of the last sport comes first, "Continue" second.
            menu.addItem(cont as RItem);
        }
    }
    var past = loadRecords(KEY_HIST);
    if (past.size() > 0) {
        var r = past[past.size() - 1];
        menu.addItem(new RItem(:history, str(Rez.Strings.LastMatches), resultWord(r[H_RESULT] as Number) + " · " + r[H_TEXT],
            IC_RULE, sportColor(SPORT_PADEL)));
    }
    // Read when a match starts, so this switch is not in the pause menu.
    menu.addItem(new RItem(:record, str(Rez.Strings.RecordActivity), null, IC_SAVE, sportColor(SPORT_PADEL)));
    showRecord(menu);
    // The animations switch is here too: it also turns off the intro before this menu.
    var anim = new RItem(:anim, str(Rez.Strings.Animations), null, IC_ANIM, sportColor(SPORT_PADEL));
    anim.on = animEnabled();
    menu.addItem(anim);
    // Last row: a button cannot focus the footer (onFooter is touch only), so "What's new" is a row.
    // After an update the row says NEW until the card is opened once.
    var fresh = whatsNewUnseen();
    menu.addItem(new RItem(:whatsNew, str(Rez.Strings.WhatsNew),
        fresh ? str(Rez.Strings.WhatsNewBadge) + " · " + versionText() : versionText(), IC_ANIM, fresh ? sportColor(SPORT_PADEL) : C_SOFT));
    return menu;
}

// Replaces the current view with the start menu.
function openSportMenu() as Void {
    var menu = buildSportMenu();
    WatchUi.switchToView(menu, new SportMenuDelegate(menu), WatchUi.SLIDE_IMMEDIATE);
}

// Shows the recording setting on its rows of the start menu.
function showRecord(menu as WatchUi.Menu2) as Void {
    var on = recordEnabled();
    var i = menu.findItemById(:record);
    if (i >= 0) {
        var row = menu.getItem(i) as RItem;
        row.on = on;
    }
    i = menu.findItemById(:recordOff);
    if (i >= 0) {
        var it = menu.getItem(i) as RItem;
        it.label = str(on ? Rez.Strings.TurnRecordOff : Rez.Strings.RecordIsOff);
        it.sub = str(Rez.Strings.NoSaveMenu);
    }
}

// "14:05" or "2:05", as set on the watch.
function hourText(h as Number, m as Number) as String {
    return hourTextAs(h, m, System.getDeviceSettings().is24Hour);
}

function hourTextAs(h as Number, m as Number, is24 as Boolean) as String {
    if (!is24) {
        h = h % 12 == 0 ? 12 : h % 12;
    }
    return h + ":" + m.format("%02d");
}

// When a session was saved, short and in the watch language: "14:05" today, else "12 Dec".
function savedWhen(at as Number) as String {
    try {
        var t = Gregorian.info(new Time.Moment(at), Time.FORMAT_MEDIUM);
        var now = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        if (t.day == now.day && t.month.equals(now.month) && t.year == now.year) {
            return hourText(t.hour, t.min);
        }
        return t.day + " " + t.month;
    } catch (e) {
        dbg("savedWhen failed");
    }
    return "";
}

// True when this version's "What's new" card was not opened yet. A fresh install (no sport picked yet) counts as seen.
function whatsNewUnseen() as Boolean {
    try {
        var seen = Application.Storage.getValue("seenVer");
        if (seen == null && Application.Storage.getValue("lastSport") == null) {
            Application.Storage.setValue("seenVer", APP_VERSION);
            return false;
        }
        return !APP_VERSION.equals(seen);
    } catch (e) {
        dbg("seenVer failed");
    }
    return false;
}

function pickSport(sport as Number) as Void {
    try {
        Application.Storage.setValue("lastSport", sport);
    } catch (e) {
        dbg("sportMenu failed");
    }
    openSetup(sport, null, null);
}

class SportMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _menu as WatchUi.Menu2;

    function initialize(menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        dbg("sportMenu.onSelect " + item.getId());
        var id = item.getId();
        if (id == :continue) {
            var d = (item as RItem).data as Array;
            try {
                startGame(d[0] as Number, d[1] as Array<Number>, d[2] as Number, d[3] as Array, d[4] as Array);
            } catch (e) {
                // Only a Lang.Exception lands here (savedSession() already checked the types).
                // No stray FIT recording; storage keeps the session, the menu stays and says why.
                dbg("continue failed");
                var g = getApp().game;
                if (g != null) {
                    getApp().game = null;
                    g.discardRecording();
                }
                uiVibe(VIBE_BLOCKED);
                try {
                    if (WatchUi has :showToast) {
                        WatchUi.showToast(Rez.Strings.CannotContinue, null);
                    }
                } catch (e2) {
                    dbg("continue toast failed");
                }
            }
            return;
        }
        if (id == :anim) {
            var a = item as RItem;
            a.on = !animEnabled();
            setAnimEnabled(a.on as Boolean);
            WatchUi.requestUpdate();
            return;
        }
        if (id == :record || id == :recordOff) {
            setRecordEnabled(id == :record && !recordEnabled());
            showRecord(_menu);
            WatchUi.requestUpdate();
            return;
        }
        if (id == :history) {
            openHistory();
            return;
        }
        if (id == :whatsNew) {
            var it = item as RItem;
            it.sub = versionText();
            it.color = C_SOFT;
            onFooter();
            return;
        }
        if (savedSession() != null) {
            // A new session would replace the unfinished one: ask first, No is first.
            var sport = id as Number;
            var ask = rmenu(new RTitle(str(Rez.Strings.SessionUp), str(Rez.Strings.DiscardIt), C_WARN));
            ask.addItem(new RItem(:no, str(Rez.Strings.KeepSession), null, IC_PLAY, sportColor(sport)));
            ask.addItem(new RItem(:yes, str(Rez.Strings.StartNew), sportName(sport), IC_X, C_WARN));
            WatchUi.switchToView(ask, new ReplaceAskDelegate(sport), WatchUi.SLIDE_IMMEDIATE);
            return;
        }
        pickSport(id as Number);
    }

    // A tap on the version footer (touch watches) opens the same card as the "What's new" row.
    function onFooter() as Void {
        dbg("sportMenu.whatsNew");
        try {
            Application.Storage.setValue("seenVer", APP_VERSION);
        } catch (e) {
            dbg("seenVer save failed");
        }
        WatchUi.pushView(new WhatsNewView(), new WhatsNewDelegate(), WatchUi.SLIDE_IMMEDIATE);
    }

    function onBack() as Void {
        dbg("sportMenu.onBack");
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}

// "SESSION / Discard it?" on the sport menu. It replaces the sport menu; No and BACK bring it back.
class ReplaceAskDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _sport as Number;

    function initialize(sport as Number) {
        Menu2InputDelegate.initialize();
        _sport = sport;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        dbg("replaceAsk.onSelect " + item.getId());
        if (item.getId() == :yes) {
            // The old session is forgotten only when the new match really starts (serve screen).
            pickSport(_sport);
        } else {
            onBack();
        }
    }

    function onBack() as Void {
        openSportMenu();
    }
}

// ---- "What's new": a title, two notes and the known issues, BACK closes it ----
// The notes come from CHANGELOG.md (tools/gen_version.py), in English for every language.
// The known issues are translated and stay in every version, until the watch software is fixed (CIQQA-4693).

class WhatsNewView extends WatchUi.View {
    hidden var _title as String;
    hidden var _notes as Array<String> = [] as Array<String>;
    hidden var _head as Number;             // index of the "Known issues" line in _notes
    hidden var _fit as Array? = null;       // [y, font, text, color] per line, measured on the first draw only

    function initialize() {
        View.initialize();
        _title = str(Rez.Strings.WhatsNew);
        _notes.addAll(WHATS_NEW as Array<String>);
        if (_notes.size() == 0) {
            _notes.add(versionText());   // no changelog: show at least the version
        }
        if (_notes.size() > 2) {
            _notes = _notes.slice(0, 2) as Array<String>;   // room for the known issues
        }
        _head = _notes.size();
        _notes.add(str(Rez.Strings.KnownIssues));
        _notes.add(str(Rez.Strings.WristTitle) + ". " + str(Rez.Strings.WristTip));
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        try {
            paint(dc);
        } catch (e) {
            dbg("whatsNew draw failed");
        }
    }

    hidden function paint(dc as Graphics.Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        if (_fit == null) {
            _fit = layout(dc, w, h);
        }
        var fit = _fit as Array;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        for (var i = 0; i < fit.size(); i++) {
            var f = fit[i] as Array;
            dc.setColor(f[3] as Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, f[0] as Number, f[1] as Graphics.FontType, f[2] as String, just);
        }
        // Thin rule under the title.
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(w / 2 - w / 8, h * 34 / 100, w / 4, 2, 1);
    }

    // The title and the wrapped notes, for any round screen size: the biggest font where all lines fit.
    hidden function layout(dc as Graphics.Dc, w as Number, h as Number) as Array {
        var y = h * 26 / 100;
        var ft = fitText(dc, _title, Graphics.FONT_SMALL, freeWidth(w, h, y, 0), 14);
        var out = [[y, ft[0], ft[1], sportColor(SPORT_PADEL)]] as Array;
        var fonts = [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array;
        for (var px = h * 7 / 100; px > 14; px -= 2) {
            var v = fitVector(px);
            if (v == null) {
                break;
            }
            fonts.add(v);
        }
        for (var i = 0; i < fonts.size(); i++) {
            var lines = wrapNotes(dc, fonts[i] as Graphics.FontType, w, h, false);
            if (lines != null) {
                return out.addAll(lines);
            }
        }
        // Still too much text: one line per note, cut with "…".
        return out.addAll(wrapNotes(dc, Graphics.FONT_XTINY, w, h, true) as Array);
    }

    // [y, font, text, color] per line, wrapped at spaces. null when the lines do not fit on the screen.
    // cut = one line per note, always fits.
    hidden function wrapNotes(dc as Graphics.Dc, font as Graphics.FontType, w as Number, h as Number, cut as Boolean) as Array? {
        var out = [] as Array;
        var lh = dc.getFontHeight(font);
        var y = h * 38 / 100 + lh / 2;
        for (var i = 0; i < _notes.size(); i++) {
            var rest = _notes[i] as String?;
            while (rest != null) {
                var free = freeWidth(w, h, y, lh);
                var line = rest as String;
                rest = null;
                if (cut) {
                    line = fitEllipsis(dc, line, font, free)[1] as String;
                }
                // Move words to the next line until this one fits.
                while (dc.getTextWidthInPixels(line, font) > free) {
                    var at = lastSpace(line);
                    if (at == null) {
                        return null;
                    }
                    var word = line.substring(at + 1, line.length()) as String;
                    rest = rest == null ? word : word + " " + rest;
                    line = line.substring(0, at) as String;
                }
                if (!cut && y + lh / 2 > h * 92 / 100) {
                    return null;
                }
                out.add([y, font, line, i == _head ? C_WARN : C_WHITE]);
                y += lh;
            }
            y += i == _head ? 0 : lh * 3 / 10;   // a gap between two notes
        }
        return out;
    }

    // Free width of the round screen for a line of height lh at y, minus a margin for the bezel.
    hidden function freeWidth(w as Number, h as Number, y as Number, lh as Number) as Number {
        var d = (y - h / 2).abs() + lh / 3;
        var r = w / 2;
        return r * r > d * d ? toN(2 * Math.sqrt(r * r - d * d)) - w / 10 : w / 2;
    }

    hidden function lastSpace(text as String) as Number? {
        for (var i = text.length() - 1; i > 0; i--) {
            if (" ".equals(text.substring(i, i + 1))) {
                return i;
            }
        }
        return null;
    }
}

class WhatsNewDelegate extends WatchUi.BehaviorDelegate {
    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

    function onSelect() as Boolean {
        return onBack();
    }
}

// ---- rules: one menu item per rule, select = next value ----

// [title, values, labels] of rule slot i of a sport, or null when the sport has no such rule.
function ruleOption(sport as Number, i as Number) as Array? {
    if (sport == SPORT_PADEL) {
        if (i == 0) {
            return [Rez.Strings.RuleDeuce, [DEUCE_ADV, DEUCE_GOLDEN, DEUCE_SILVER, DEUCE_STAR],
                [Rez.Strings.Advantage2, Rez.Strings.Golden2, Rez.Strings.Silver2, Rez.Strings.Star2]];
        }
        if (i == 1) {
            return [Rez.Strings.RuleSets, [3, 1, SETS_PRO, SETS_OPEN], [Rez.Strings.BestOf3, Rez.Strings.OneSet, Rez.Strings.ProSet, Rez.Strings.OpenMatch]];
        }
        if (i == 2) {
            return [Rez.Strings.RuleDecider, [0, 1], [Rez.Strings.FullSet, Rez.Strings.SuperTb]];
        }
        if (i == 3) {
            return [Rez.Strings.RuleLabels, [1, 0], [Rez.Strings.Labels15, Rez.Strings.Labels0534]];
        }
    } else if (sport == SPORT_TENNIS) {
        // No star point and no score style: tennis always shows 0-15-30-40.
        if (i == 0) {
            return [Rez.Strings.RuleDeuce, [DEUCE_ADV, DEUCE_GOLDEN], [Rez.Strings.Advantage2, Rez.Strings.NoAd]];
        }
        if (i == 1) {
            return [Rez.Strings.RuleSets, [3, 1, SETS_PRO, SETS_OPEN], [Rez.Strings.BestOf3, Rez.Strings.OneSet, Rez.Strings.ProSet, Rez.Strings.OpenMatch]];
        }
        if (i == 2) {
            return [Rez.Strings.RuleDecider, [1, 0], [Rez.Strings.SuperTb, Rez.Strings.FullSet]];
        }
    } else if (sport == SPORT_SQUASH) {
        // PAR-11 is fixed: only the number of games can change.
        if (i == 1) {
            return [Rez.Strings.RuleGames, [5, 3], [Rez.Strings.BestOf5, Rez.Strings.BestOf3]];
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

// The value on the rules menu. Padel also says how a deuce ends, e.g. "Silver: 2nd deuce".
// At most about 20 characters: the row of the smallest watches has no room for more.
function ruleSub(sport as Number, i as Number, value as Number) as String {
    if (sport == SPORT_PADEL && i == 0) {
        var ids = [Rez.Strings.AdvHow, Rez.Strings.GoldenHow, Rez.Strings.SilverHow, Rez.Strings.StarHow];
        return str(ids[decidingDeuce(value)] as ResourceId);
    }
    return ruleLabel(sport, i, value);
}

// Short text of the rules, e.g. "Golden point · best of 3".
function rulesSummary(sport as Number, rules as Array<Number>) as String {
    if (sport == SPORT_SQUASH) {
        return str(Rez.Strings.P11) + " · " + ruleLabel(sport, 1, rules[1]);
    }
    var s = ruleLabel(sport, 0, rules[0]);
    if (sport != SPORT_VOLLEY) {
        s += " · " + ruleLabel(sport, 1, rules[1]);
    }
    if ((sport == SPORT_PADEL || sport == SPORT_TENNIS) && rules[1] == 3 && rules[2] == 1) {
        s += " · " + str(Rez.Strings.SuperTbShort);
    }
    return s;
}

// game == null: a new session from the sport menu. Else: the next match of the running session.
function openSetup(sport as Number, game as Game?, view as ScoreView?) as Void {
    var rules = game != null ? (game as Game).rules : savedRules(sport);
    WatchUi.switchToView(setupMenu(sport, rules), new SetupDelegate(sport, rules.slice(0, null), game, view), WatchUi.SLIDE_IMMEDIATE);
}

// True for rule slot i when it means nothing now: "Deciding set" with one set only or without a limit.
function ruleHidden(sport as Number, i as Number, rules as Array<Number>) as Boolean {
    return i == 2 && (sport == SPORT_PADEL || sport == SPORT_TENNIS) && rules[1] != 3;
}

function setupMenu(sport as Number, rules as Array<Number>) as WatchUi.Menu2 {
    var menu = rmenu(new RTitle(sportUpper(sport), str(Rez.Strings.NewMatch), sportColor(sport)));
    menu.addItem(new RItem(:start, str(Rez.Strings.StartMatch), str(Rez.Strings.ThenServe), IC_PLAY, sportColor(sport)));
    for (var i = 0; i < 4; i++) {
        var o = ruleOption(sport, i);
        if (o != null && !ruleHidden(sport, i, rules)) {
            menu.addItem(new RItem(i, str(o[0] as ResourceId), ruleSub(sport, i, rules[i]), IC_RULE, sportColor(sport)));
        }
    }
    return menu;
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
            var sd = new ServeDelegate(_sport, _rules, _game, _view);
            sd.page = view;
            WatchUi.switchToView(view, sd, WatchUi.SLIDE_IMMEDIATE);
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
            if (i == 1 && ruleOption(_sport, 2) != null) {
                // The number of sets shows or hides "Deciding set": make the menu again, focus stays on Sets.
                var menu = setupMenu(_sport, _rules);
                var at = menu.findItemById(1);
                if (at >= 0) {
                    menu.setFocus(at);
                }
                WatchUi.switchToView(menu, new SetupDelegate(_sport, _rules, _game, _view), WatchUi.SLIDE_IMMEDIATE);
                return;
            }
            (item as RItem).sub = ruleSub(_sport, i, _rules[i]);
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
            uiVibe(VIBE_RESUME);
            if (_view != null) {
                (_view as ScoreView).changed();
            }
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else {
            openSportMenu();
        }
    }
}

// ---- who serves first: UP = them, DOWN = us (the same buttons as the score); touch-only: tap a box ----

const SERVE_ANIM_MS = 14000;   // 10 trips of the ball on the serve screen, then it rests
// UP and DOWN button angles (0 = 3 o'clock, counter-clockwise). From the simulator.json button
// positions: every watch of this app with these buttons has UP at 178-182 and DOWN at 206-211.
const SERVE_ANG_UP = 180;
const SERVE_ANG_DOWN = 210;

// True when the watch has UP and DOWN buttons (the same test as the score screen).
// Touch-only watches (Venu, vivoactive) pick by a tap on the box.
function upDownKeys() as Boolean {
    try {
        var ds = System.getDeviceSettings();
        if (ds.isTouchScreen && (ds has :inputButtons)) {
            return (ds.inputButtons & (System.BUTTON_INPUT_UP | System.BUTTON_INPUT_DOWN)) != 0;
        }
    } catch (e) {
        dbg("input check failed");
    }
    return true;
}

// [font, text]: the first system font of fonts in which the text fits in maxW (no vector font
// needed, so it works on every watch), else fitText with the last one (smaller condensed font or "…").
function fitServe(dc as Graphics.Dc, text as String, fonts as Array, maxW as Number) as Array {
    var n = fonts.size();
    for (var i = 0; i < n - 1; i++) {
        if (dc.getTextWidthInPixels(text, fonts[i] as Graphics.FontType) <= maxW) {
            return [fonts[i], text];
        }
    }
    return fitText(dc, text, fonts[n - 1] as Graphics.FontType, maxW, 14);
}

class ServeView extends WatchUi.View {
    hidden var _sport as Number;
    hidden var _game as Game?;
    hidden var _timer as Timer.Timer?;
    hidden var _start as Number = 0;
    // The ball rests after SERVE_ANIM_MS: the screen can stay open long, and a timer costs battery.
    hidden var _resting as Boolean = false;
    // Header and the two fitted texts ([font, text]), made once per show: this screen does not change.
    hidden var _head as String? = null;
    hidden var _headFit as Array? = null;
    hidden var _askFit as Array? = null;
    hidden var _hintFit as Array? = null;
    hidden var _keys as Boolean;

    function initialize(sport as Number, game as Game?) {
        View.initialize();
        _sport = sport;
        _game = game;
        _keys = upDownKeys();
    }

    // A small ball goes back and forth between the two choices (only while this screen shows).
    function onShow() as Void {
        _start = System.getTimer();
        _resting = false;
        _head = null;
        if (!animEnabled()) {
            return;
        }
        try {
            // One timer only: a second onShow must not leave an old redraw loop running.
            if (_timer == null) {
                _timer = new Timer.Timer();
            } else {
                (_timer as Timer.Timer).stop();
            }
            // 100 ms is smooth enough for the small ball and leaves time for the buttons.
            (_timer as Timer.Timer).start(method(:onFrame), 100, true);
        } catch (e) {
            dbg("serve timer failed");
        }
    }

    function onHide() as Void {
        rest();
    }

    // Stops the ball. The delegate calls it before the next page comes: that page starts its own timers,
    // and a fourth timer would stop the app (a watch allows only 3, and that error can not be caught).
    function rest() as Void {
        try {
            if (_timer != null) {
                (_timer as Timer.Timer).stop();
            }
        } catch (e) {
            dbg("serve timer stop failed");
        }
    }

    function onFrame() as Void {
        if (System.getTimer() - _start >= SERVE_ANIM_MS) {
            // Last frame: the ball at the US box, then no more frames.
            _resting = true;
            try {
                (_timer as Timer.Timer).stop();
            } catch (e) {
                dbg("serve timer stop failed");
            }
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        try {
            draw(dc);
        } catch (e) {
            dbg("ServeView draw failed");
            dc.setColor(C_WHITE, C_BG);
            dc.clear();
            dText(dc, SX, SY, Graphics.FONT_SMALL, str(_keys ? Rez.Strings.UpDown : Rez.Strings.ServeHintTap), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden function draw(dc as Graphics.Dc) as Void {
        var cx = SX;
        var cy = SY;
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        if (_head == null) {
            var names = sportUpperIds();
            var head = str(names[_sport]);
            if (_game != null) {
                head += " · " + str(Rez.Strings.MatchShort) + (_game as Game).matchNumber();
            }
            _head = head;
            // Each text fits the round screen at its line: a smaller system font first, then a
            // condensed one or "…" (no vector font on vivoactive5 and others).
            _headFit = fitServe(dc, head, [Graphics.FONT_XTINY], S(rowWidth(60, 28)));
            _askFit = fitServe(dc, str(Rez.Strings.WhoServes), [Graphics.FONT_SMALL, Graphics.FONT_TINY], S(rowWidth(112, 44)));
            var tip = str(_keys ? Rez.Strings.ServeHintKeys : Rez.Strings.ServeHintTap);
            _hintFit = wholeOrNothing(fitServe(dc, tip, [Graphics.FONT_XTINY], S(rowWidth(388, 32))), tip);
        }
        var head = _headFit as Array;
        var ask = _askFit as Array;
        var hint = _hintFit as Array;
        dc.setColor(sportColor(_sport), Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 60, head[0] as Graphics.FontType, head[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 112, ask[0] as Graphics.FontType, ask[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Arcs next to the UP and DOWN buttons. A touch-only watch has no such buttons: no arcs.
        if (_keys && (dc has :drawArc)) {
            pen(dc, 8);
            // Same order as the score screen: UP = them (top), DOWN = us (bottom).
            dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(S(cx), S(cy), S(cx - 5), Graphics.ARC_COUNTER_CLOCKWISE, SERVE_ANG_UP - 11, SERVE_ANG_UP + 11);
            dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(S(cx), S(cy), S(cx - 5), Graphics.ARC_COUNTER_CLOCKWISE, SERVE_ANG_DOWN - 11, SERVE_ANG_DOWN + 11);
            pen(dc, 1);
        }
        // Ball position: 0 = at the US box, 1 = at the THEM box.
        var ph = _resting ? 0.0 : ((System.getTimer() - _start) % 1400) / 1400.0;
        var v = ph < 0.5 ? easeInOut(ph * 2.0) : easeInOut(2.0 - ph * 2.0);
        var on = animEnabled();
        drawChoice(dc, cx, 316, on ? mix(C_US, C_WHITE, 0.45 * (1.0 - seg(v, 0.0, 0.25))) : C_US, str(Rez.Strings.Us));
        drawChoice(dc, cx, 206, on ? mix(C_THEM, C_WHITE, 0.45 * seg(v, 0.75, 1.0)) : C_THEM, str(Rez.Strings.Them));
        if (on) {
            var bx = cx + 118 + 14 * Math.sin(v * PI_F);
            var by = 316 - 110 * v;
            for (var g = 3; g >= 1; g--) {
                var vg = clamp01(v + (ph < 0.5 ? -g : g) * 0.05);
                dc.setColor(fade(C_SOFT, 0.45 + g * 0.15), Graphics.COLOR_TRANSPARENT);
                fCirc(dc, cx + 118 + 14 * Math.sin(vg * PI_F), 316 - 110 * vg, 7 - g);
            }
            drawBall(dc, _sport, bx, by, 11, ph * 12.0, ph < 0.5 ? -PI_F / 2 : PI_F / 2);
        }
        dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
        dText(dc, cx, 388, hint[0] as Graphics.FontType, hint[1] as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function drawChoice(dc as Graphics.Dc, cx as Number, y as Number, color as Number, text as String) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        pen(dc, 3);
        dc.drawRoundedRectangle(S(cx - 150), S(y - 38), S(300), S(76), S(38));
        pen(dc, 1);
        // Room for the ball at the right, on both sides because the text is centered.
        var font = dc.getTextWidthInPixels(text, Graphics.FONT_MEDIUM) > S(196) ? Graphics.FONT_SMALL : Graphics.FONT_MEDIUM;
        dText(dc, cx, y, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class ServeDelegate extends WatchUi.BehaviorDelegate {
    hidden var _sport as Number;
    hidden var _rules as Array<Number>;
    hidden var _game as Game?;
    hidden var _view as ScoreView?;
    hidden var _done as Boolean = false;
    var page as ServeView?;                  // the page of this delegate, to stop its timer in time
    var rematch as Boolean = false;          // opened by Rematch: BACK goes back to the result
    // Button watches pick only with UP / DOWN: a swipe or a tap alone does nothing there.
    hidden var _keys as Boolean;
    hidden var _pressAt as Dictionary<Number, Number> = {} as Dictionary<Number, Number>;
    hidden var _pending as Array? = null;    // [side, key, ms]: a behavior that waits for its key press
    hidden var _try as Array? = null;        // [side, ms]: the last behavior without a key press
    hidden const PRESS_MS = 1200;    // a behavior must follow its key press within this time
    hidden const PENDING_MS = 400;   // or its key press must follow within this time
    hidden const AGAIN_MS = 3000;    // the same side twice in this time always picks (never stuck)

    function initialize(sport as Number, rules as Array<Number>, game as Game?, view as ScoreView?) {
        BehaviorDelegate.initialize();
        _sport = sport;
        _rules = rules;
        _game = game;
        _view = view;
        _keys = upDownKeys();
    }

    function onKeyPressed(evt as WatchUi.KeyEvent) as Boolean {
        try {
            var k = evt.getKey();
            if (k == WatchUi.KEY_UP || k == WatchUi.KEY_DOWN) {
                var now = System.getTimer();
                _pressAt.put(k, now);
                var p = _pending;
                if (p != null && p[1] == k && now - (p[2] as Number) < PENDING_MS) {
                    _pending = null;
                    choose(p[0] as Number);
                    return true;
                }
            }
        } catch (e) {
            dbg("serve key failed");
        }
        return false;
    }

    function onPreviousPage() as Boolean {
        gate(THEM, WatchUi.KEY_UP);
        return true;
    }

    function onNextPage() as Boolean {
        gate(US, WatchUi.KEY_DOWN);
        return true;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        try {
            // The line between the THEM box (y 206) and the US box (y 316).
            var y = evt.getCoordinates()[1];
            gate(y < S(261) ? THEM : US, -1);
        } catch (e) {
            dbg("serve tap failed");
        }
        return true;
    }

    // Picks at once on touch-only watches. On button watches only after a real UP / DOWN press,
    // or when the same side comes twice in a short time (in case a watch sends no key press).
    hidden function gate(side as Number, key as Number) as Void {
        if (!_keys) {
            choose(side);
            return;
        }
        var now = System.getTimer();
        var t = _pressAt.get(key);
        if (t != null && now - t < PRESS_MS) {
            _pressAt.put(key, -100000);
            choose(side);
            return;
        }
        var a = _try;
        if (a != null && a[0] == side && now - (a[1] as Number) < AGAIN_MS) {
            _try = null;
            choose(side);
            return;
        }
        _try = [side, now];
        _pending = key >= 0 ? [side, key, now] : null;
    }

    // A tap also arrives here first, before onTap. Return false so the tap goes on to onTap,
    // and a real START press goes on to onKey (checked in the simulator on venu3).
    function onSelect() as Boolean {
        return false;
    }

    // START does not pick a side (too easy to press by mistake): a short "no" buzz and a hint.
    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        var k = evt.getKey();
        if (k != WatchUi.KEY_ENTER && k != WatchUi.KEY_START) {
            return false;
        }
        uiVibe(VIBE_BLOCKED);
        try {
            if (WatchUi has :showToast) {
                WatchUi.showToast(Rez.Strings.ServeToast, null);
            }
        } catch (e) {
            dbg("serve hint failed");
        }
        return true;
    }

    function onMenu() as Boolean {
        return true;
    }

    function onBack() as Boolean {
        dbg("serve.onBack");
        if (_done) {
            return true;
        }
        if (page != null) {
            (page as ServeView).rest();
        }
        if (rematch && _game != null) {
            // Rematch came from the result: BACK goes back there, not to the rules.
            (_game as Game).resume();
            uiVibe(VIBE_RESUME);
            if (_view != null) {
                (_view as ScoreView).changed();
            }
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else {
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
        if (page != null) {
            (page as ServeView).rest();
        }
        try {
            if (askPartner(_sport)) {
                WatchUi.switchToView(partnerMenu(_sport), new PartnerDelegate(_sport, _rules, _game, _view, first, rematch), WatchUi.SLIDE_IMMEDIATE);
            } else {
                beginMatch(_sport, _rules, _game, _view, first, -1);
            }
        } catch (e) {
            dbg("serve.choose failed");
            _done = false;
        }
    }
}

// Starts the match, in the running session or in a new one. who = who of us serves first, -1 = not said.
function beginMatch(sport as Number, rules as Array<Number>, game as Game?, view as ScoreView?, first as Number, who as Number) as Void {
    if (game != null) {
        game.newMatch(rules, first);
        game.setOurServer(who, true);
        game.resume();
        if (view != null) {
            view.changed();
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return;
    }
    // A new session replaces the unfinished one: the new Game writes its own session
    // over it. If the start fails, the old session is still there for "Continue".
    startGame(sport, rules, first, null, null);
    var g = getApp().game;
    if (g != null) {
        g.setOurServer(who, true);
    }
}

// ---- doubles: who of us serves first ----

// True when the question comes at the start of a match: padel and tennis, until the user skips it once.
// "Our server" in the menu of a match turns it on again.
function askPartner(sport as Number) as Boolean {
    if (sport != SPORT_PADEL && sport != SPORT_TENNIS) {
        return false;
    }
    try {
        var v = Application.Storage.getValue("partner" + sport);
        return !(v instanceof Boolean) || v;
    } catch (e) {
        return false;
    }
}

function setAskPartner(sport as Number, on as Boolean) as Void {
    try {
        Application.Storage.setValue("partner" + sport, on);
    } catch (e) {
        dbg("partner setting failed");
    }
}

function partnerMenu(sport as Number) as WatchUi.Menu2 {
    var menu = rmenu(new RTitle(sportUpper(sport), str(Rez.Strings.AskPartner), sportColor(sport)));
    menu.addItem(new RItem(0, str(Rez.Strings.Me), null, IC_PLAY, C_US));
    menu.addItem(new RItem(1, str(Rez.Strings.Mate), null, IC_PLAY, C_US));
    menu.addItem(new RItem(:skip, str(Rez.Strings.SkipAsk), str(Rez.Strings.SkipHow), IC_X, sportColor(sport)));
    return menu;
}

class PartnerDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _sport as Number;
    hidden var _rules as Array<Number>;
    hidden var _game as Game?;
    hidden var _view as ScoreView?;
    hidden var _first as Number;
    hidden var _rematch as Boolean;
    hidden var _done as Boolean = false;
    hidden var _openAt as Number = System.getTimer();

    function initialize(sport as Number, rules as Array<Number>, game as Game?, view as ScoreView?, first as Number, rematch as Boolean) {
        Menu2InputDelegate.initialize();
        _sport = sport;
        _rules = rules;
        _game = game;
        _view = view;
        _first = first;
        _rematch = rematch;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        dbg("partner.onSelect " + id);
        // A double tap on "Who serves first?" must not answer this question too.
        if (_done || System.getTimer() - _openAt < 400) {
            return;
        }
        _done = true;
        try {
            if (id == :skip) {
                setAskPartner(_sport, false);
            }
            beginMatch(_sport, _rules, _game, _view, _first, id == :skip ? -1 : id as Number);
        } catch (e) {
            dbg("partner.onSelect failed");
            _done = false;
        }
    }

    // Back to "Who serves first?".
    function onBack() as Void {
        dbg("partner.onBack");
        if (_done) {
            return;
        }
        var sv = new ServeView(_sport, _game);
        var sd = new ServeDelegate(_sport, _rules, _game, _view);
        sd.rematch = _rematch;
        sd.page = sv;
        WatchUi.switchToView(sv, sd, WatchUi.SLIDE_IMMEDIATE);
    }
}

// ---- menu (START) ----

// Texts of the pause menu, loaded on the first open only: later opens make no loadResource call.
const PT_OVER = 0;
const PT_MATCHES = 2;
const PT_NEW = 3;
const PT_SAVE = 4;
const PT_TO_RESULT = 5;
const PT_RESUME = 6;
const PT_FIX = 7;
const PT_SWAP = 8;
const PT_SERVING = 9;
const PT_ANIM = 10;
const PT_DISCARD = 11;
const PT_US = 12;
const PT_THEM = 13;
const PT_END_SET = 14;

var gPauseText as Array<String>? = null;
var gPauseRules as Array? = null;   // [sport, rules copy, sport name, rules summary] of the last open

function pauseText() as Array<String> {
    if (gPauseText == null) {
        var ids = [Rez.Strings.MatchOver, Rez.Strings.Paused, Rez.Strings.MatchesShort, Rez.Strings.NewMatch,
            Rez.Strings.Save, Rez.Strings.BackToResult, Rez.Strings.Resume, Rez.Strings.FixScore,
            Rez.Strings.ChangeServer, Rez.Strings.Serving, Rez.Strings.Animations, Rez.Strings.Discard,
            Rez.Strings.Us, Rez.Strings.Them, Rez.Strings.EndSet];
        var t = [] as Array<String>;
        for (var i = 0; i < ids.size(); i++) {
            t.add(str(ids[i] as ResourceId));
        }
        gPauseText = t;
    }
    return gPauseText as Array<String>;
}

// [sport name, rules summary]: made again only when the sport or the rules change.
function pauseRules(game as Game) as Array {
    var c = gPauseRules;
    var r = game.rules;
    if (c == null || c[0] != game.sport || !sameRules(c[1] as Array<Number>, r)) {
        c = [game.sport, r.slice(0, null), sportUpper(game.sport), rulesSummary(game.sport, r)];
        gPauseRules = c;
    }
    return [c[2], c[3]];
}

function sameRules(a as Array<Number>, b as Array<Number>) as Boolean {
    if (a.size() != b.size()) {
        return false;
    }
    for (var i = 0; i < a.size(); i++) {
        if (a[i] != b[i]) {
            return false;
        }
    }
    return true;
}

function pushPauseMenu(game as Game, view as ScoreView) as Void {
    WatchUi.pushView(pauseMenu(game, view), new PauseMenuDelegate(game, view), WatchUi.SLIDE_IMMEDIATE);
}

// The pause menu, made from the game as it is now (also again after "Fix score").
function pauseMenu(game as Game, view as ScoreView) as WatchUi.Menu2 {
    var m = game.match;
    var t = game.tally();
    var sc = sportColor(game.sport);
    var tx = pauseText();
    var pr = pauseRules(game);
    var summary = pr[1] as String;
    // The small line is the sport, the big one the score.
    var menu = rmenu(new RTitle(pr[0] as String,
        m.over != 0 ? tx[PT_OVER] : (m.hasPoints() ? m.liveText() : "0-0"), sc));
    var saveSub = tx[PT_MATCHES] + " " + t[0] + "-" + t[1];
    if (m.over != 0) {
        // First row, so "START · rematch" on the result screen is two presses of START.
        menu.addItem(new RItem(:rematch, str(Rez.Strings.Rematch), summary, IC_PLAY, sc));
        menu.addItem(new RItem(:new, tx[PT_NEW], summary, IC_PLUS, sc));
        menu.addItem(new RItem(:save, tx[PT_SAVE], saveSub, IC_SAVE, sc));
        menu.addItem(new RItem(:resume, tx[PT_TO_RESULT], null, IC_PLAY, sc));
    } else {
        menu.addItem(new RItem(:resume, tx[PT_RESUME], null, IC_PLAY, sc));
        menu.addItem(new RItem(:fix, tx[PT_FIX], m.hasPoints() ? m.liveText() : null, IC_FIX, sc));
        menu.addItem(new RItem(:swap, tx[PT_SWAP], tx[PT_SERVING] + " " + tx[m.serve == US ? PT_US : PT_THEM], IC_SWAP, sc));
        if (m.usesGames()) {
            var who = m.ourServer();
            menu.addItem(new RItem(:ours, str(Rez.Strings.OurServer), who < 0 ? "–" : str(who == 0 ? Rez.Strings.Me : Rez.Strings.Mate), IC_SWAP, sc));
        }
        if (m.canEndSet()) {
            menu.addItem(new RItem(:endSet, tx[PT_END_SET], m.ga + "-" + m.gb, IC_FIX, sc));
        }
        menu.addItem(new RItem(:new, tx[PT_NEW], summary, IC_PLUS, sc));
        menu.addItem(new RItem(:save, tx[PT_SAVE], saveSub, IC_SAVE, sc));
    }
    var anim = new RItem(:anim, tx[PT_ANIM], null, IC_ANIM, sc);
    anim.on = animEnabled();
    menu.addItem(anim);
    menu.addItem(new RItem(:discard, tx[PT_DISCARD], null, IC_X, C_WARN));
    return menu;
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
            } else if (id == :rematch) {
                // Same rules, straight to "who serves first".
                var sd = new ServeDelegate(_game.sport, _game.rules.slice(0, null), _game, _view);
                sd.rematch = true;
                var sv = new ServeView(_game.sport, _game);
                sd.page = sv;
                WatchUi.switchToView(sv, sd, WatchUi.SLIDE_IMMEDIATE);
            } else if (id == :fix) {
                openFixMenu(_game, _view);
            } else if (id == :swap) {
                _game.swapServe();
                // No resume buzz here: it would cut the swap pattern.
                close();
            } else if (id == :ours) {
                // The other one of us. The question at the start comes back too.
                _game.setOurServer(_game.match.ourServer() == 0 ? 1 : 0, false);
                setAskPartner(_game.sport, true);
                close();
            } else if (id == :endSet) {
                _game.endSet();
                // No resume buzz: it would cut the set pattern.
                close();
            } else if (id == :new) {
                if (_game.match.over == 0 && _game.match.hasPoints()) {
                    // Our own small menu (not a Confirmation), so the view stack stays simple: it replaces this menu.
                    var ask = rmenu(new RTitle(sportUpper(_game.sport), str(Rez.Strings.NewMatchAsk), sportColor(_game.sport)));
                    ask.addItem(new RItem(:no, str(Rez.Strings.No), null, IC_PLAY, sportColor(_game.sport)));
                    ask.addItem(new RItem(:yes, str(Rez.Strings.YesNewMatch), _game.match.liveText(), IC_PLUS, C_WARN));
                    WatchUi.switchToView(ask, new NewMatchAskDelegate(_game, _view), WatchUi.SLIDE_IMMEDIATE);
                } else {
                    openSetup(_game.sport, _game, _view);
                }
            } else if (id == :save) {
                if (_game.save()) {
                    afterSave(_game);
                } else {
                    openSaveFailed(_game, _view);
                }
            } else if (id == :anim) {
                var it = item as RItem;
                it.on = !animEnabled();
                setAnimEnabled(it.on as Boolean);
                WatchUi.requestUpdate();
                if (!animEnabled()) {
                    _game.fx.stop();
                }
            } else if (id == :discard) {
                var ask = rmenu(new RTitle(str(Rez.Strings.SessionUp), str(Rez.Strings.DiscardIt), C_WARN));
                ask.addItem(new RItem(:no, str(Rez.Strings.No), null, IC_PLAY, sportColor(_game.sport)));
                ask.addItem(new RItem(:yes, str(Rez.Strings.Discard), null, IC_X, C_WARN));
                WatchUi.pushView(ask, new DiscardDelegate(_game), WatchUi.SLIDE_IMMEDIATE);
            }
        } catch (e) {
            dbg("pauseMenu failed");
        }
    }

    function onBack() as Void {
        dbg("pauseMenu.onBack");
        close();
        uiVibe(VIBE_RESUME);
    }

    hidden function close() as Void {
        _game.resume();
        _view.changed();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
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
        uiVibe(VIBE_RESUME);
        _view.changed();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}

// ---- fix score: remove (current game only) or add a point for one side ----

class FixMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _game as Game;
    hidden var _view as ScoreView;
    hidden var _menu as WatchUi.Menu2;
    hidden var _title as RTitle;

    function initialize(game as Game, view as ScoreView, menu as WatchUi.Menu2, title as RTitle) {
        Menu2InputDelegate.initialize();
        _game = game;
        _view = view;
        _menu = menu;
        _title = title;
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
            // The score view (and its 1 s storage write) is hidden under this menu.
            _game.flush();
            _title.text = _game.match.liveText();
            updateFixLabels(_menu, _game);
            WatchUi.requestUpdate();
        } catch (e) {
            dbg("fix failed");
        }
    }

    // Back to a new pause menu: the fix can end the match (then Rematch shows) or change the server.
    function onBack() as Void {
        dbg("fixMenu.onBack");
        var menu = pauseMenu(_game, _view);
        var at = menu.findItemById(:fix);
        if (at >= 0) {
            menu.setFocus(at);
        }
        WatchUi.switchToView(menu, new PauseMenuDelegate(_game, _view), WatchUi.SLIDE_IMMEDIATE);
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
                (it as RItem).sub = fixLabel(game, ids[i]);
            }
        }
    }
}

// It replaces the pause menu, so the view stack stays: score view + one menu.
function openFixMenu(game as Game, view as ScoreView) as Void {
    var title = game.match.hasPoints() ? game.match.liveText() : str(Rez.Strings.FixScore);
    var t = new RTitle(str(Rez.Strings.FixScore), title, sportColor(game.sport));
    var menu = rmenu(t);
    menu.addItem(new RItem(:remUs, str(Rez.Strings.RemoveUs), fixLabel(game, :remUs), IC_MINUS, C_US));
    menu.addItem(new RItem(:remThem, str(Rez.Strings.RemoveThem), fixLabel(game, :remThem), IC_MINUS, C_THEM));
    menu.addItem(new RItem(:addUs, str(Rez.Strings.AddUs), fixLabel(game, :addUs), IC_PLUS, C_US));
    menu.addItem(new RItem(:addThem, str(Rez.Strings.AddThem), fixLabel(game, :addThem), IC_PLUS, C_THEM));
    WatchUi.switchToView(menu, new FixMenuDelegate(game, view, menu, t), WatchUi.SLIDE_IMMEDIATE);
}

// After a good Save: the summary card, or exit when no FIT was written.
function afterSave(game as Game) as Void {
    if (game.summary != null) {
        var card = new SummaryView(game.summary as Array, game.sport);
        WatchUi.switchToView(card, new SummaryDelegate(card), WatchUi.SLIDE_IMMEDIATE);
    } else {
        quitApp();
    }
}

// ---- save failed: try again, or exit and keep the session for "Continue" ----

function openSaveFailed(game as Game, view as ScoreView) as Void {
    var menu = rmenu(new RTitle(sportUpper(game.sport), str(Rez.Strings.SaveFailed), C_WARN));
    menu.addItem(new RItem(:retry, str(Rez.Strings.TryAgain), null, IC_SAVE, sportColor(game.sport)));
    menu.addItem(new RItem(:exit, str(Rez.Strings.ExitKeep), null, IC_X, C_SOFT));
    WatchUi.switchToView(menu, new SaveFailedDelegate(game, view), WatchUi.SLIDE_IMMEDIATE);
}

class SaveFailedDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _game as Game;
    hidden var _view as ScoreView;

    function initialize(game as Game, view as ScoreView) {
        Menu2InputDelegate.initialize();
        _game = game;
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        dbg("saveFailed.onSelect " + id);
        try {
            if (id == :retry) {
                if (_game.save()) {
                    afterSave(_game);
                } else {
                    uiVibe(VIBE_BLOCKED);
                }
            } else if (id == :exit) {
                // onStop saves what it can and keeps the session in storage for "Continue".
                quitApp();
            }
        } catch (e) {
            dbg("saveFailed failed");
        }
    }

    // BACK: back to the match, as after the pause menu.
    function onBack() as Void {
        _game.resume();
        uiVibe(VIBE_RESUME);
        _view.changed();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}

class DiscardDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _game as Game;

    function initialize(game as Game) {
        Menu2InputDelegate.initialize();
        _game = game;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        dbg("discard.onSelect " + item.getId());
        if (item.getId() == :yes) {
            _game.discard();
            quitApp();
            return;
        }
        onBack();
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}

// Debug log line: "hh:mm:ss <ms since boot> <msg>". Goes to GARMIN/APPS/LOGS/RALLY.TXT on the watch.
// Off in store builds (user decision 2026-12-18). Set to true only for a local debug build.
// When off, dbg() returns at once: no clock read, no string building inside it.
// (Call sites that join strings, like "x " + id, still build that one string before the call.)
const DEBUG = false;

function dbg(msg as String) as Void {
    if (!DEBUG) {
        return;
    }
    var t = System.getClockTime();
    System.println(t.hour.format("%02d") + ":" + t.min.format("%02d") + ":" + t.sec.format("%02d") +
        " " + System.getTimer() + " " + msg);
}

// Black box (DEBUG only): the last events, kept in storage. The log file can be lost when the watch freezes.
// The storage files of a watch are not readable on a computer, so the next start prints it to the log.
const NOTE_MAX = 45;

function printNotes() as Void {
    if (!DEBUG) {
        return;
    }
    try {
        var v = Application.Storage.getValue("bb");
        if (v instanceof Array) {
            System.println("== black box");
            for (var i = 0; i < v.size(); i++) {
                System.println("= " + v[i]);
            }
            System.println("== end");
        }
    } catch (e) {
        dbg("printNotes failed");
    }
}

function note(msg as String) as Void {
    if (!DEBUG) {
        return;
    }
    dbg(msg);
    try {
        var t = System.getClockTime();
        var line = t.hour.format("%02d") + ":" + t.min.format("%02d") + ":" + t.sec.format("%02d") + " " + msg + watchState();
        var v = Application.Storage.getValue("bb");
        var a = v instanceof Array ? v as Array : [] as Array;
        a.add(line);
        if (a.size() > NOTE_MAX) {
            a = a.slice(a.size() - NOTE_MAX, null);
        }
        Application.Storage.setValue("bb", a as Array<Application.Storage.ValueType>);
    } catch (e) {
        dbg("note failed");
    }
}

// Heart rate, timer state (0 off, 1 stopped, 2 paused, 3 on), timer time, free memory.
function watchState() as String {
    var s = "";
    try {
        var info = Activity.getActivityInfo();
        if (info != null) {
            s = " |hr " + info.currentHeartRate + " st " + info.timerState + " t " + info.timerTime;
        }
        s += " m " + System.getSystemStats().freeMemory;
    } catch (e) {
        s += " ?";
    }
    return s;
}
