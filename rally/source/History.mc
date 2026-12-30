import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The last matches, kept on the watch after Save. The list of points is kept too (packed), so the
// stats of an old match can be made again.

const KEY_HIST = "hist";    // storage: saved matches, oldest first
const KEY_PAST = "past";    // storage: finished matches of the running session, not in the history yet
const MAX_HIST = 10;
const PACK = 15;            // log entries in one Number, 2 bits each

// Fields of one record.
const H_SPORT = 0;
const H_RESULT = 1;     // Match.result(): 0 unfinished, 1 won, 2 lost, 3 draw
const H_TEXT = 2;
const H_MS = 3;         // match time
const H_AT = 4;         // end of the match, seconds
const H_FIRST = 5;
const H_RULES = 6;
const H_COUNT = 7;      // number of log entries
const H_LOG = 8;

function matchRecord(m as Match, ms as Number, at as Number) as Array {
    var log = m.log();
    return [m.sport, m.result(), m.finalText(), ms, at, m.first, m.rules.slice(0, null), log.size(), packLog(log)];
}

function packLog(log as Array<Number>) as Array<Number> {
    var out = [] as Array<Number>;
    var v = 0;
    for (var i = 0; i < log.size(); i++) {
        v |= (log[i] & 3) << (2 * (i % PACK));
        if (i % PACK == PACK - 1) {
            out.add(v);
            v = 0;
        }
    }
    if (log.size() % PACK != 0) {
        out.add(v);
    }
    return out;
}

function unpackLog(packed as Array<Number>, count as Number) as Array<Number> {
    var out = [] as Array<Number>;
    for (var i = 0; i < count && i / PACK < packed.size(); i++) {
        out.add((packed[i / PACK] >> (2 * (i % PACK))) & 3);
    }
    return out;
}

// Only a good record comes back: a bad value from storage would end the app later.
function goodRecord(r as Object?) as Boolean {
    if (!(r instanceof Array) || r.size() < 9 || !(r[H_TEXT] instanceof String) || !(r[H_LOG] instanceof Array)) {
        return false;
    }
    var nums = [H_SPORT, H_RESULT, H_MS, H_AT, H_FIRST, H_COUNT];
    for (var i = 0; i < nums.size(); i++) {
        if (!(r[nums[i]] instanceof Number)) {
            return false;
        }
    }
    var log = r[H_LOG] as Array;
    for (var i = 0; i < log.size(); i++) {
        if (!(log[i] instanceof Number)) {
            return false;
        }
    }
    var sp = r[H_SPORT] as Number;
    return sp >= 0 && sp < SPORT_COUNT;
}

function loadRecords(key as String) as Array<Array> {
    var out = [] as Array<Array>;
    try {
        var v = Application.Storage.getValue(key);
        if (v instanceof Array) {
            for (var i = 0; i < v.size(); i++) {
                if (goodRecord(v[i])) {
                    out.add(v[i] as Array);
                }
            }
        }
    } catch (e) {
        dbg("records load failed");
    }
    return lastRecords(out);
}

function lastRecords(list as Array<Array>) as Array<Array> {
    return list.size() > MAX_HIST ? list.slice(list.size() - MAX_HIST, null) : list;
}

// An empty list removes the key. A full storage is no reason to stop a match: false = not written.
function storeRecords(key as String, list as Array<Array>) as Boolean {
    try {
        if (list.size() == 0) {
            Application.Storage.deleteValue(key);
        } else {
            Application.Storage.setValue(key, list as Array<Application.Storage.ValueType>);
        }
        return true;
    } catch (e) {
        dbg("records save failed");
    }
    return false;
}

function addHistory(list as Array<Array>) as Void {
    if (list.size() > 0) {
        var all = lastRecords(loadRecords(KEY_HIST).addAll(list) as Array<Array>);
        // No room: the oldest matches go first.
        while (!storeRecords(KEY_HIST, all) && all.size() > 1) {
            all = all.slice(all.size() / 2, null);
        }
    }
}

// The match of a record, played again from its log.
function recordMatch(r as Array) as Match {
    var sp = r[H_SPORT] as Number;
    var m = new Match(sp, cleanRules(sp, r[H_RULES]), r[H_FIRST] as Number);
    m.loadLog(unpackLog(r[H_LOG] as Array<Number>, r[H_COUNT] as Number));
    return m;
}

function resultWord(res as Number) as String {
    var ids = [Rez.Strings.Unfinished, Rez.Strings.WonWord, Rez.Strings.LostWord, Rez.Strings.DrawWord];
    return str(ids[res >= 1 && res <= 3 ? res : 0] as ResourceId);
}

function resultColor(res as Number) as Number {
    return res == 1 ? C_US : (res == 2 ? C_THEM : C_SOFT);
}

// ---- points won on serve and on return ----

const SERVE_MIN = 5;    // fewer points on one serve: no percent

// [points US served, won by US, points THEM served, won by THEM].
function serveStats(tl as Array<Array<Number> >) as Array<Number> {
    var out = [0, 0, 0, 0] as Array<Number>;
    for (var i = 0; i < tl.size(); i++) {
        var k = tl[i][2] == US ? 0 : 2;
        out[k] += 1;
        if (tl[i][0] == tl[i][2]) {
            out[k + 1] += 1;
        }
    }
    return out;
}

// "63%", or "--" when there are too few points.
function pctText(won as Number, total as Number) as String {
    return total < SERVE_MIN ? "--" : Lang.format(str(Rez.Strings.Percent), [(won * 100 + total / 2) / total]);
}

// [on serve US, on serve THEM, on return US, on return THEM] as texts.
function serveTexts(s as Array<Number>) as Array<String> {
    return [pctText(s[1], s[0]), pctText(s[3], s[2]), pctText(s[2] - s[3], s[2]), pctText(s[0] - s[1], s[0])];
}

// Volleyball has its own word for a point won when the other team serves.
function returnWord(sport as Number) as String {
    return str(sport == SPORT_VOLLEY ? Rez.Strings.SideOut : Rez.Strings.OnReturn);
}

// ---- list of the last matches (start menu) ----

function openHistory() as Void {
    var list = loadRecords(KEY_HIST);
    var menu = rmenu(new RTitle(null, str(Rez.Strings.LastMatches), C_WHITE));
    for (var i = list.size() - 1; i >= 0; i--) {
        var r = list[i];
        var res = r[H_RESULT] as Number;
        var sp = r[H_SPORT] as Number;
        var it = new RItem(i, r[H_TEXT] as String, resultWord(res) + " · " + savedWhen(r[H_AT] as Number) + " · " + sportName(sp),
            IC_BALL, resultColor(res));
        it.sport = sp;
        it.data = r;
        menu.addItem(it);
    }
    menu.addItem(new RItem(:clear, str(Rez.Strings.DeleteList), null, IC_X, C_WARN));
    WatchUi.switchToView(menu, new HistoryDelegate(), WatchUi.SLIDE_IMMEDIATE);
}

class HistoryDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        dbg("history.onSelect " + item.getId());
        if (item.getId() == :clear) {
            var ask = rmenu(new RTitle(str(Rez.Strings.LastMatches), str(Rez.Strings.DeleteList) + "?", C_WARN));
            ask.addItem(new RItem(:no, str(Rez.Strings.KeepSession), null, IC_PLAY, C_SOFT));
            ask.addItem(new RItem(:yes, str(Rez.Strings.DeleteList), null, IC_X, C_WARN));
            WatchUi.switchToView(ask, new HistoryClearDelegate(), WatchUi.SLIDE_IMMEDIATE);
            return;
        }
        var r = (item as RItem).data;
        if (r instanceof Array) {
            WatchUi.pushView(new RecordView(r), new WhatsNewDelegate(), WatchUi.SLIDE_IMMEDIATE);
        }
    }

    function onBack() as Void {
        openSportMenu();
    }
}

class HistoryClearDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :yes) {
            storeRecords(KEY_HIST, [] as Array<Array>);
            openSportMenu();
        } else {
            onBack();
        }
    }

    function onBack() as Void {
        openHistory();
    }
}

// One old match: result, sets, points, time, serve and return. BACK or START closes it (WhatsNewDelegate).
class RecordView extends WatchUi.View {
    hidden var _rec as Array;
    hidden var _m as Match;
    hidden var _head as String;
    hidden var _line1 as String;
    hidden var _line2 as String = "";
    hidden var _rows as Array<Array<String> >;   // [label, US value, THEM value]

    function initialize(rec as Array) {
        View.initialize();
        _rec = rec;
        _m = recordMatch(rec);
        _head = sportName(rec[H_SPORT] as Number) + " · " + savedWhen(rec[H_AT] as Number);
        // Every set, on two lines when an open match has more than 4.
        _line1 = _m.finalSets(100);
        var n = _m.sets.size();
        if (n > 4) {
            var cut = 0;
            for (var i = 0; i < (n + 1) / 2; i++) {
                cut += _m.setText(i).length() + 1;
            }
            _line2 = _line1.substring(cut, _line1.length()) as String;
            _line1 = _line1.substring(0, cut - 1) as String;
        }
        var tl = _m.timeline();
        var s = serveTexts(serveStats(tl));
        var runs = longestRuns(tl);
        _rows = [
            [str(Rez.Strings.PointsWon), _m.wa.toString(), _m.wb.toString()],
            [str(Rez.Strings.OnServe), s[0], s[1]],
            [returnWord(_m.sport), s[2], s[3]],
            [str(Rez.Strings.LongestRun), runs[0].toString(), runs[1].toString()]
        ] as Array<Array<String> >;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(C_WHITE, C_BG);
        dc.clear();
        try {
            if (dc has :setAntiAlias) {
                dc.setAntiAlias(true);
            }
            paint(dc);
        } catch (e) {
            dbg("record draw failed");
        }
    }

    hidden function paint(dc as Graphics.Dc) as Void {
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var res = _rec[H_RESULT] as Number;
        dc.setColor(sportColor(_m.sport), Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 52, Graphics.FONT_XTINY, _head, just, 0);
        dc.setColor(resultColor(res), Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 92, Graphics.FONT_SMALL, resultWord(res), just, 0);
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        if (_line2.length() == 0) {
            drawFit(dc, SX, 138, Graphics.FONT_MEDIUM, _line1, just, 0);
        } else {
            drawFit(dc, SX, 126, Graphics.FONT_TINY, _line1, just, 0);
            drawFit(dc, SX, 158, Graphics.FONT_TINY, _line2, just, 0);
        }
        for (var i = 0; i < _rows.size(); i++) {
            var y = 194 + i * 46;
            var r = _rows[i];
            dc.setColor(C_US, Graphics.COLOR_TRANSPARENT);
            drawFit(dc, SX - 136, y, Graphics.FONT_TINY, r[1], just, 76);
            dc.setColor(C_THEM, Graphics.COLOR_TRANSPARENT);
            drawFit(dc, SX + 136, y, Graphics.FONT_TINY, r[2], just, 76);
            dc.setColor(C_GRAY, Graphics.COLOR_TRANSPARENT);
            drawFit(dc, SX, y, Graphics.FONT_XTINY, r[0], just, 170);
        }
        dc.setColor(C_SOFT, Graphics.COLOR_TRANSPARENT);
        drawFit(dc, SX, 388, Graphics.FONT_TINY, durationText(_rec[H_MS] as Number), just, 0);
    }
}

// "1:02:03" or "42:05"; "--" when unknown.
function durationText(ms as Number) as String {
    if (ms < 0) {
        return "--";
    }
    var s = ms / 1000;
    var h = s / 3600;
    var mm = (s / 60) % 60;
    var ss = s % 60;
    if (h > 0) {
        return h + ":" + mm.format("%02d") + ":" + ss.format("%02d");
    }
    return mm + ":" + ss.format("%02d");
}
