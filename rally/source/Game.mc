import Toybox.Activity;
import Toybox.Application;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.System;
import Toybox.Math;

const KEY_LIVE = "live";
const SAVE_VERSION = 2;
const MAX_RESULTS = 60;

// One playing session: one FIT recording, many matches in a row (the current one is `match`).
// The activity is saved only when the user chooses Save.
class Game {
    var match as Match;
    var sport as Number;
    var rules as Array<Number>;
    // Finished (or left) matches of this session: [over, score text, sets us, sets them, points us, points them].
    var results as Array<Array> = [] as Array<Array>;

    // UI feedback state, read by ScoreView.
    var toastText as String? = null;
    var toastColor as Number = C_WHITE;
    var toastUntil as Number = 0;
    var popSide as Number = -1;
    var popAt as Number = 0;
    var popKind as Number = 0;     // style of the point animation, changes on every point
    var overlayEv as Number = 0;       // EV_GAME or EV_SET while the "game won" card shows
    var overlaySide as Number = US;
    var overlayEnds as Boolean = false;
    var overlayUntil as Number = 0;
    // Win animations (game, set, match).
    var fx as Fx;
    var lastPointAt as Number = 0;
    // Timer value of each point of this match in this run (not saved), for the average point time.
    var pointTimes as Array<Number> = [] as Array<Number>;
    // When the current match started in this run.
    var matchStartAt as Number = 0;

    // False when the FIT recording could not start: the score still works.
    var recordingOk as Boolean = true;

    hidden var _haptics as Haptics = new Haptics();
    // True after Save or Discard: nothing may be written to storage again (onStop runs after exit).
    hidden var _closed as Boolean = false;
    hidden var _session as ActivityRecording.Session?;
    hidden var _fields as Array<FitContributor.Field?> = [] as Array<FitContributor.Field?>;

    function initialize(s as Number, r as Array<Number>?, firstServer as Number, savedLog as Array?, savedResults as Array?) {
        sport = s;
        fx = new Fx(s);
        rules = cleanRules(s, r);
        match = new Match(s, rules, firstServer);
        matchStartAt = System.getTimer();
        if (savedLog != null) {
            match.loadLog(savedLog);
        }
        if (savedResults != null) {
            loadResults(savedResults);
        }
        startSession();
        persist();
        if (!recordingOk) {
            showToast(str(Rez.Strings.NoRecording), C_WARN, 2500);
        }
    }

    // ---- scoring ----

    // Returns the event level (EV_*), or 0 when nothing changed.
    function point(side as Number) as Number {
        dbg("game.point " + side);
        if (match.over != 0) {
            showToast(str(Rez.Strings.MatchOverHint), C_WHITE, 2000);
            _haptics.play(VIBE_BLOCKED, null);
            return 0;
        }
        if (match.isFull()) {
            showToast(str(Rez.Strings.LogFull), C_WARN, 2000);
            _haptics.play(VIBE_BLOCKED, null);
            return 0;
        }
        var ev = match.point(side);
        if (ev == 0) {
            return 0;
        }
        var now = System.getTimer();
        popSide = side;
        popAt = now;
        // A different flight than the last point.
        popKind = (popKind + 1 + Math.rand() % 3) % 4;
        lastPointAt = now;
        pointTimes.add(now);
        if (pointTimes.size() > 400) {
            pointTimes = pointTimes.slice(pointTimes.size() - 400, null);
        }
        toastText = null;
        overlayEv = 0;
        var ends = match.changeEnds;
        fx.stop();
        if ((match.usesGames() && ev == EV_GAME) || ev == EV_SET) {
            overlayEv = ev;
            overlaySide = side;
            overlayEnds = ends;
            // The scene plays first, then the score card.
            overlayUntil = now + fx.play(ev, side, now) + (ev == EV_SET ? 2800 : 2000);
        } else if (ev == EV_MATCH) {
            fx.play(ev, side, now);
        } else if (ends && ev == EV_POINT) {
            showToast(str(Rez.Strings.ChangeEnds), C_WHITE, 3500);
        } else if (match.interval) {
            showToast(str(Rez.Strings.Interval), C_WHITE, 3500);
        }
        var extra = ends ? VIBE_ENDS : null;
        if (ev == EV_MATCH) {
            _haptics.play(VIBE_MATCH, null);
        } else if (ev == EV_SET) {
            _haptics.play(VIBE_SET, extra);
        } else if (ev == EV_GAME && match.usesGames()) {
            _haptics.play(VIBE_GAME, extra);
        } else if (ends || match.interval) {
            _haptics.play(VIBE_POINT, VIBE_ENDS);
        } else {
            _haptics.play(VIBE_POINT, null);
        }
        saved();
        return ev;
    }

    // A press that came too fast after the last point.
    function blocked() as Void {
        _haptics.play(VIBE_BLOCKED, null);
    }

    // Removes the last point of one side in the current game (score correction).
    function remove(side as Number) as Boolean {
        dbg("game.remove " + side);
        if (!match.removeLast(side)) {
            return false;
        }
        afterCorrection();
        return true;
    }

    function undo() as Boolean {
        dbg("game.undo");
        var last = match.lastEntry();
        if (!match.undo()) {
            return false;
        }
        if ((last == US || last == THEM) && pointTimes.size() > 0) {
            pointTimes = pointTimes.slice(0, pointTimes.size() - 1);
        }
        afterCorrection();
        var what = Rez.Strings.UndoneServe;
        var color = C_WHITE;
        if (last == US) {
            what = Rez.Strings.UndoneUs;
            color = C_US;
        } else if (last == THEM) {
            what = Rez.Strings.UndoneThem;
            color = C_THEM;
        }
        showToast(str(what), color, 1800);
        return true;
    }

    function swapServe() as Boolean {
        dbg("game.swapServe");
        if (!match.swapServe()) {
            return false;
        }
        showToast(str(Rez.Strings.ServerChanged), C_WHITE, 1800);
        _haptics.play(VIBE_SWAP, null);
        saved();
        return true;
    }

    hidden function afterCorrection() as Void {
        popSide = -1;
        overlayEv = 0;
        fx.stop();
        _haptics.play(VIBE_UNDO, null);
        if (match.dropped > 0) {
            showToast(match.dropped + " " + str(Rez.Strings.PointsDropped), C_WARN, 3000);
        }
        saved();
    }

    // Starts the next match of this session with the given rules and first server.
    function newMatch(r as Array<Number>, firstServer as Number) as Void {
        dbg("game.newMatch");
        archive();
        rules = cleanRules(sport, r);
        match = new Match(sport, rules, firstServer);
        matchStartAt = System.getTimer();
        pointTimes = [] as Array<Number>;
        popSide = -1;
        overlayEv = 0;
        fx.stop();
        toastText = null;
        _haptics.play(VIBE_INFO, null);
        saved();
    }

    // Average time between points in seconds, without breaks over 3 minutes; -1 when unknown.
    function avgPointSec() as Number {
        var sum = 0;
        var n = 0;
        for (var i = 1; i < pointTimes.size(); i++) {
            var d = pointTimes[i] - pointTimes[i - 1];
            if (d > 0 && d < 180000) {
                sum += d;
                n++;
            }
        }
        return n > 0 ? (sum / n + 500) / 1000 : -1;
    }

    // Keeps the current match in the session results when it has any point.
    hidden function archive() as Void {
        if (!match.hasPoints()) {
            return;
        }
        var text = match.over != 0 ? match.scoreText() : match.liveText();
        results.add([match.over, text, match.sa, match.sb, match.wa, match.wb]);
        if (results.size() > MAX_RESULTS) {
            results = results.slice(results.size() - MAX_RESULTS, null);
        }
    }

    // Matches won and lost in this session, with the current match when it is over.
    function tally() as Array<Number> {
        var w = 0;
        var l = 0;
        for (var i = 0; i < results.size(); i++) {
            if (results[i][0] == 1) {
                w++;
            } else if (results[i][0] == 2) {
                l++;
            }
        }
        if (match.over == 1) {
            w++;
        } else if (match.over == 2) {
            l++;
        }
        return [w, l];
    }

    // Number of the current match in this session (1 = first).
    function matchNumber() as Number {
        return results.size() + 1;
    }

    // Last banner and the match state it was made for: the score page asks for it on every frame.
    hidden var _bn as Array? = null;
    hidden var _bnMatch as Match? = null;
    hidden var _bnRev as Number = -1;

    // Banner under the header: [text, color, filled] or null. One at a time, the most important first.
    // Made again only when the log changes (rev) or a new match starts, so no string loads per frame.
    function banner() as Array? {
        if (_bnMatch != match || _bnRev != match.rev) {
            _bn = makeBanner();
            _bnMatch = match;
            _bnRev = match.rev;
        }
        return _bn;
    }

    hidden function makeBanner() as Array? {
        var m = match;
        if (m.over != 0) {
            return null;
        }
        var up = m.peek(US);
        var down = m.peek(THEM);
        var setWord = setsAreGames(sport) ? Rez.Strings.GamePoint : Rez.Strings.SetPoint;
        if (up == EV_MATCH || down == EV_MATCH) {
            return ownerBanner(Rez.Strings.MatchPoint, up == EV_MATCH, down == EV_MATCH, true);
        }
        if (up == EV_SET || down == EV_SET) {
            return ownerBanner(setWord, up == EV_SET, down == EV_SET, true);
        }
        if (m.isDecidingPoint()) {
            // Tennis calls it no-ad, padel golden point (or star point).
            var id = m.rules[0] == DEUCE_STAR ? Rez.Strings.StarPoint
                : (sport == SPORT_TENNIS ? Rez.Strings.NoAdPoint : Rez.Strings.GoldenPoint);
            return [str(id), C_WHITE, false];
        }
        var adv = m.advantage();
        if (adv >= 0) {
            return ownerBanner(Rez.Strings.Advantage, adv == US, adv == THEM, false);
        }
        if (m.isDeuce()) {
            // Squash at 10-10: no advantage words, the game goes on until one side is 2 points ahead.
            return [str(sport == SPORT_SQUASH ? Rez.Strings.WinBy2 : Rez.Strings.DeuceHint), C_WHITE, false];
        }
        // Padel and tennis: a game point of the server is normal and shows in the numbers. Only the receiver's one (break point) gets a banner.
        if (m.usesGames()) {
            var rcv = 1 - m.serve;
            if ((rcv == US ? up : down) == EV_GAME) {
                return ownerBanner(Rez.Strings.BreakPoint, rcv == US, rcv == THEM, false);
            }
        }
        return null;
    }

    // The color says whose state it is, so no " · US" suffix (it made long languages cut the text).
    hidden function ownerBanner(id as ResourceId, us as Boolean, them as Boolean, filled as Boolean) as Array {
        return [str(id), us && them ? C_WHITE : (us ? C_US : C_THEM), filled];
    }

    hidden function showToast(text as String, color as Number, ms as Number) as Void {
        toastText = text;
        toastColor = color;
        toastUntil = System.getTimer() + ms;
    }

    hidden function saved() as Void {
        writeFields();
        // Storage is flash: write on the next 1 s tick or when the view hides, not on every press.
        _dirty = true;
    }

    // ---- recording ----

    hidden function startSession() as Void {
        dbg("game.startSession");
        var subSport = Activity.SUB_SPORT_PADEL;
        var mainSport = Activity.SPORT_RACKET;
        var name = "Padel";
        if (sport == SPORT_BADMINTON) {
            subSport = Activity.SUB_SPORT_BADMINTON;
            name = "Badminton";
        } else if (sport == SPORT_TENNIS) {
            mainSport = Activity.SPORT_TENNIS;
            subSport = Activity.SUB_SPORT_GENERIC;
            name = "Tennis";
        } else if (sport == SPORT_SQUASH) {
            subSport = Activity.SUB_SPORT_SQUASH;
            name = "Squash";
        } else if (sport == SPORT_VOLLEY) {
            mainSport = Activity.SPORT_VOLLEYBALL;
            subSport = Activity.SUB_SPORT_GENERIC;
            name = str(Rez.Strings.Volleyball);
        }
        try {
            createSession(mainSport, subSport, name);
        } catch (e) {
            dbg("startSession failed: " + e.getErrorMessage());
            recordingOk = false;
            _session = null;
        }
    }

    hidden function createSession(mainSport as Activity.Sport, subSport as Activity.SubSport, name as String) as Void {
        var session = ActivityRecording.createSession({
            :name => name,
            :sport => mainSport,
            :subSport => subSport
        });
        var opts = { :mesgType => FitContributor.MESG_TYPE_SESSION };
        _fields = [
            session.createField("score", 0, FitContributor.DATA_TYPE_STRING,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :count => 32 }),
            session.createField("sets_won", 1, FitContributor.DATA_TYPE_UINT8, opts),
            session.createField("sets_lost", 2, FitContributor.DATA_TYPE_UINT8, opts),
            session.createField("points_won", 3, FitContributor.DATA_TYPE_UINT16, opts),
            session.createField("points_lost", 4, FitContributor.DATA_TYPE_UINT16, opts),
            session.createField("matches_won", 5, FitContributor.DATA_TYPE_UINT8, opts),
            session.createField("matches_lost", 6, FitContributor.DATA_TYPE_UINT8, opts)
        ] as Array<FitContributor.Field?>;
        _session = session;
        writeFields();
        session.start();
    }

    hidden function writeFields() as Void {
        if (_session == null || _fields.size() < 7) {
            return;
        }
        try {
            setFields();
        } catch (e) {
            dbg("writeFields failed");
        }
    }

    // Session totals: all matches of the session plus the current one.
    hidden function setFields() as Void {
        var sw = match.sa;
        var sl = match.sb;
        var pw = match.wa;
        var pl = match.wb;
        for (var i = 0; i < results.size(); i++) {
            var r = results[i];
            sw += r[2] as Number;
            sl += r[3] as Number;
            pw += r[4] as Number;
            pl += r[5] as Number;
        }
        var t = tally();
        var text = t[0] + "-" + t[1];
        var cur = match.hasPoints() ? match.scoreText() : "";
        if (cur.length() == 0 && results.size() > 0) {
            cur = results[results.size() - 1][1] as String;
        }
        if (cur.length() > 0) {
            text += " | " + cur;
        }
        if (text.length() > 31) {
            // The FIT string field holds 32 bytes, one is the end byte.
            text = text.substring(0, 31) as String;
        }
        var values = [text, clampU8(sw), clampU8(sl), pw, pl, clampU8(t[0]), clampU8(t[1])];
        for (var i = 0; i < 7; i++) {
            var f = _fields[i];
            if (f != null) {
                f.setData(values[i]);
            }
        }
    }

    hidden function clampU8(v as Number) as Number {
        return v > 250 ? 250 : v;
    }

    function isRecording() as Boolean {
        try {
            return _session != null && (_session as ActivityRecording.Session).isRecording();
        } catch (e) {
            return false;
        }
    }

    // ---- crash safety: the whole session is kept in storage until save or discard ----

    hidden var _dirty as Boolean = false;

    // Writes the session if a point, undo or swap changed it since the last write.
    function flush() as Void {
        if (_dirty) {
            persist();
        }
    }

    hidden function persist() as Void {
        _dirty = false;
        if (_closed) {
            return;
        }
        try {
            Application.Storage.setValue(KEY_LIVE, {
                "v" => SAVE_VERSION,
                "sport" => sport,
                "rules" => rules as Array<Application.Storage.ValueType>,
                "first" => match.first,
                "log" => match.log() as Array<Application.Storage.ValueType>,
                "res" => results as Array<Application.Storage.ValueType>
            } as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
        } catch (e) {
            dbg("persist failed");
        }
    }

    hidden function loadResults(saved as Array) as Void {
        var clean = [] as Array<Array>;
        for (var i = 0; i < saved.size() && i < MAX_RESULTS; i++) {
            var r = saved[i];
            if (r instanceof Array && r.size() >= 6 && r[0] instanceof Number && r[1] instanceof String &&
                    r[2] instanceof Number && r[3] instanceof Number && r[4] instanceof Number && r[5] instanceof Number) {
                clean.add([r[0], r[1], r[2], r[3], r[4], r[5]]);
            }
        }
        results = clean;
    }

    hidden function clearSaved() as Void {
        try {
            Application.Storage.deleteValue(KEY_LIVE);
        } catch (e) {
            dbg("clearSaved failed");
        }
    }

    // Stopping the recording on the pause menu is on purpose, same as native Garmin activities (user decision 2026-12-18).
    function pause() as Void {
        dbg("game.pause");
        try {
            if (isRecording()) {
                (_session as ActivityRecording.Session).stop();
            }
        } catch (e) {
            dbg("pause failed");
        }
    }

    function resume() as Void {
        dbg("game.resume");
        try {
            if (_session != null && !isRecording()) {
                (_session as ActivityRecording.Session).start();
            }
        } catch (e) {
            dbg("resume failed");
        }
    }

    // User chose Save: close the FIT session and forget the session in storage.
    function save() as Void {
        dbg("game.save");
        _haptics.stop();
        _closed = true;
        closeSession();
        clearSaved();
    }

    // Saves the FIT session. Storage keeps the session, so it can continue.
    hidden function closeSession() as Void {
        if (_session != null) {
            var s = _session as ActivityRecording.Session;
            writeFields();
            _session = null;
            try {
                if (s.isRecording()) {
                    s.stop();
                }
                s.save();
            } catch (e) {
                dbg("save failed");
            }
        }
    }

    // The system ended the app (e.g. wrist-off lock): save the activity, keep the session for "Continue".
    function saveIfRecording() as Void {
        dbg("game.saveIfRecording");
        _haptics.stop();
        if (_closed) {
            return;
        }
        persist();
        closeSession();
    }

    function discard() as Void {
        dbg("game.discard");
        _haptics.stop();
        _closed = true;
        if (_session != null) {
            var s = _session as ActivityRecording.Session;
            _session = null;
            try {
                if (s.isRecording()) {
                    s.stop();
                }
                s.discard();
            } catch (e) {
                dbg("discard failed");
            }
        }
        clearSaved();
    }
}
