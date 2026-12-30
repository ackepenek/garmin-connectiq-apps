import Toybox.Activity;
import Toybox.Application;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Math;

const KEY_LIVE = "live";
const SAVE_VERSION = 2;
const MAX_RESULTS = 60;
const FLUSH_MAX_MS = 2500;     // a change is written to storage after this time, also during an animation
const KEY_REC_END = "recEnd";    // storage: when the app last ended with recording on
const REC_REST_MS = 10000;     // a new recording soon after a save can freeze some watches: wait this long
const REC_RETRY_MS = 5000;     // time between two tries to start a recording that the watch refused

// One playing session: one FIT recording, many matches in a row (the current one is `match`).
// The activity is saved only when the user chooses Save.
class Game {
    var match as Match;
    var sport as Number;
    var rules as Array<Number>;
    // Finished (or left) matches of this session: [Match.result(), score text, sets us, sets them, points us, points them].
    var results as Array<Array> = [] as Array<Array>;

    // The last of them with their points, for the history (History.mc). Stored under KEY_PAST until Save.
    hidden var _past as Array<Array> = [] as Array<Array>;

    // UI feedback state, read by ScoreView.
    var toastText as String? = null;
    var toastColor as Number = C_WHITE;
    var toastUntil as Number = 0;
    var popSide as Number = -1;
    var popAt as Number = 0;
    var popKind as Number = 0;     // style of the point animation, changes on every point
    hidden var _savedAt as Number = 0;   // points played when we last saved a match point, 0 = none
    var overlayEv as Number = 0;       // EV_GAME or EV_SET while the "game won" card shows
    var overlaySide as Number = US;
    var overlayEnds as Boolean = false;
    var overlayUntil as Number = 0;
    // Win animations (game, set, match).
    var fx as Fx;
    // Match clock value (matchMs) of each point of this match in this run (not saved), for the average point time.
    var pointTimes as Array<Number> = [] as Array<Number>;

    // The user's choice when the game was made. False: this game never makes a recording.
    var recordOn as Boolean;
    // False while the FIT recording should run but does not: the score still works, the score page says it.
    var recordingOk as Boolean = true;
    // True while the match is played: false when the menu paused it and after Save or Discard.
    hidden var _playing as Boolean = true;
    // True from a start (new session, resume) until the recording was seen running once.
    hidden var _starting as Boolean = true;
    hidden var _recTryAt as Number = 0;      // System timer of the last try to start the recording again
    hidden var _startAt as Number? = null;   // the first start waits for this System timer value (REC_REST_MS)
    hidden var _dirtyAt as Number = 0;       // System timer of the first change that is not in storage yet
    // Set by save(): [matches played, won, lost, time ms or null, avg heart rate or null, kcal or null, results],
    // results = [Match.result(), score text] of each of these matches, the newest last,
    // or null when a FIT activity was wanted but not saved.
    var summary as Array? = null;

    hidden var _haptics as Haptics = haptics();
    // Match clock: play time of the current match without pauses. Saved, so Continue goes on from it.
    hidden var _clockMs as Number = 0;       // time before the current run of the clock
    hidden var _clockFrom as Number = -1;    // System timer when the clock started to run, -1 = stopped
    hidden var _pastMs as Number = 0;        // play time of the earlier matches of this session
    // True after Save or Discard: nothing may be written to storage again (onStop runs after exit).
    hidden var _closed as Boolean = false;
    hidden var _session as ActivityRecording.Session?;
    hidden var _fields as Array<FitContributor.Field?> = [] as Array<FitContributor.Field?>;
    // Totals [sets won, sets lost, points won, points lost, matches won, matches lost] already written
    // to a saved FIT (onStop saves, then Continue): the next FIT holds only what came after.
    hidden var _base as Array<Number> = [0, 0, 0, 0, 0, 0] as Array<Number>;
    // True when the last closeSession() saved a FIT (false when it had nothing new and discarded it).
    hidden var _fitSaved as Boolean = false;
    // The storage warning shows only once per run.
    hidden var _storeWarned as Boolean = false;

    function initialize(s as Number, r as Array<Number>?, firstServer as Number, savedLog as Array?, savedResults as Array?) {
        sport = s;
        recordOn = recordEnabled();
        fx = new Fx(s);
        rules = cleanRules(s, r);
        match = new Match(s, rules, firstServer);
        _clockFrom = System.getTimer();
        if (savedLog != null) {
            match.loadLog(savedLog);
        }
        if (savedResults != null) {
            loadResults(savedResults);
            loadBase();
            _past = loadRecords(KEY_PAST);
            if (_past.size() > results.size()) {
                // A crash between the two writes of a match end: the last one is still the current match.
                _past = _past.slice(0, results.size());
            }
        } else {
            // The user said "discard" to the session before (see SportMenuDelegate): its matches go too.
            storeRecords(KEY_PAST, _past);
        }
        if (recordOn) {
            checkRest();
            if (_startAt == null) {
                startSession();
            }
        }
        persist();
        if (!recordingOk) {
            showToast(str(Rez.Strings.NoRecording), C_WARN, 2500);
        }
    }

    // ---- scoring ----

    // Returns the event level (EV_*), or 0 when nothing changed.
    function point(side as Number) as Number {
        dbg("game.point " + side);
        if (_closed) {
            // Saved or discarded: a score page that is still there must not change anything.
            return 0;
        }
        if (match.over != 0) {
            showToast(str(Rez.Strings.MatchOverHint), C_WHITE, 2000);
            _haptics.play(VIBE_BLOCKED, null);
            return 0;
        }
        if (match.isFull()) {
            // No room left in the log: keep this match in the results and go on in a new one,
            // so scoring never stops and no point is lost.
            archive();
            var who = match.ourServer();
            _savedAt = 0;
            match = new Match(sport, rules, match.serve);
            match.setOurServer(who);
            restartClock();
            pointTimes = [] as Array<Number>;
            persist();
            showToast(str(Rez.Strings.LogFull), C_WARN, 3000);
        }
        // Their match point, and our team wins this point: saved.
        var saves = side == US && match.peek(THEM) == EV_MATCH;
        var ev = match.point(side);
        if (ev == 0) {
            return 0;
        }
        var played = match.wa + match.wb;
        if (saves) {
            _savedAt = played;
        }
        var now = System.getTimer();
        popSide = side;
        popAt = now;
        // A different flight than the last point.
        popKind = (popKind + 1 + Math.rand() % 3) % 4;
        _newPlay = true;
        pointTimes.add(matchMs());
        if (pointTimes.size() > 400) {
            pointTimes = pointTimes.slice(pointTimes.size() - 400, null);
        }
        toastText = null;
        overlayEv = 0;
        var ends = match.changeEnds;
        fx.stop();
        var wins = side == US && (ev >= EV_SET || (match.usesGames() && ev == EV_GAME));
        var wasSaved = _savedAt > 0;
        if (wins) {
            _savedAt = 0;
        }
        if (wins && animEnabled()) {
            var sp = specialMoment(match, ev, wasSaved);
            fx.next = sp[0];
            fx.moments = sp[1];
            // A won match after a save: its own scene, but the title says "you won".
            fx.nextTitle = sp[0] == MO_NONE || (sp[0] == MO_SAVED && ev == EV_MATCH) ? null : (sp[0] == MO_RUN ? Lang.format(str(Rez.Strings.RunUp), [sp[1]])
                : str(sp[0] == MO_SAVED ? Rez.Strings.SavedUp : Rez.Strings.ComebackUp));
        }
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
        } else if (saves && match.peek(THEM) != EV_MATCH) {
            // Only when no other match point waits: that banner is more important.
            showToast(str(Rez.Strings.SavedUp), C_GOLD, 2500);
        }
        var extra = ends ? VIBE_ENDS : null;
        var pointVibe = side == US ? VIBE_POINT_US : VIBE_POINT_THEM;
        if (ev == EV_MATCH) {
            _haptics.play(VIBE_MATCH, null);
        } else if (ev == EV_SET) {
            _haptics.play(VIBE_SET, extra);
        } else if (ev == EV_GAME && match.usesGames()) {
            _haptics.play(VIBE_GAME, extra);
        } else if (ends || match.interval) {
            _haptics.play(pointVibe, VIBE_ENDS);
        } else {
            _haptics.play(pointVibe, null);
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
        if (_closed || !match.removeLast(side)) {
            return false;
        }
        _savedAt = 0;   // the score before it was wrong, so maybe it was no match point
        // The removed point and the later points that no longer fit.
        var n = pointTimes.size() - 1 - match.dropped;
        pointTimes = pointTimes.slice(0, n > 0 ? n : 0);
        afterCorrection();
        return true;
    }

    function undo() as Boolean {
        dbg("game.undo");
        if (_closed) {
            return false;
        }
        if (_savedAt >= match.wa + match.wb && match.lastEntry() == US && match.undoRestores() < 0) {
            _savedAt = 0;   // the save itself is undone
        }
        // Undo after Fix > Remove point puts that point back (its time is not known: no point time).
        var back = match.undoRestores();
        var last = back >= 0 ? LOG_SWAP : match.lastEntry();
        if (!match.undo()) {
            return false;
        }
        if (back >= 0) {
            // No toast: there is no string for "point back" yet; the score shows it.
            afterCorrection();
            return true;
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
        } else if (last == LOG_END) {
            what = Rez.Strings.UndoneSet;
        }
        showToast(str(what), color, 1800);
        return true;
    }

    function swapServe() as Boolean {
        dbg("game.swapServe");
        if (_closed || !match.swapServe()) {
            return false;
        }
        showToast(str(Rez.Strings.ServerChanged), C_WHITE, 1800);
        _haptics.play(VIBE_SWAP, null);
        saved();
        return true;
    }

    // Doubles: who of us serves now or next (0 = me, 1 = my partner). quiet = at the start of a match.
    function setOurServer(who as Number, quiet as Boolean) as Void {
        if (_closed) {
            return;
        }
        match.setOurServer(who);
        if (!quiet) {
            showToast(str(Rez.Strings.OurServer) + ": " + str(who == 0 ? Rez.Strings.Me : Rez.Strings.Mate), C_US, 1800);
            _haptics.play(VIBE_SWAP, null);
        }
        saved();
    }

    // "End the set now": closes the set with the games of this moment. BACK undoes it like a point.
    function endSet() as Boolean {
        dbg("game.endSet");
        if (_closed) {
            return false;
        }
        var ev = match.endSet();
        if (ev == 0) {
            return false;
        }
        popSide = -1;
        overlayEv = 0;
        fx.stop();
        var text = str(Rez.Strings.SetEnded) + " · " + match.setText(match.sets.size() - 1);
        showToast(text, C_WHITE, 3500);
        _haptics.play(ev == EV_MATCH ? VIBE_MATCH : VIBE_SET, null);
        // The set may be new for the FIT also without a new point (closed right after Continue).
        _newPlay = true;
        saved();
        return true;
    }

    hidden function afterCorrection() as Void {
        popSide = -1;
        overlayEv = 0;
        fx.stop();
        _haptics.play(VIBE_UNDO, null);
        if (match.dropped > 0) {
            showToast(Lang.format(str(Rez.Strings.PointsDropped), [match.dropped]), C_WARN, 3000);
        }
        saved();
    }

    // Starts the next match of this session with the given rules and first server.
    function newMatch(r as Array<Number>, firstServer as Number) as Void {
        dbg("game.newMatch");
        archive();
        rules = cleanRules(sport, r);
        _savedAt = 0;
        match = new Match(sport, rules, firstServer);
        restartClock();
        // Now, not at the next quiet moment: after a crash the ended match must not be there twice.
        persist();
        pointTimes = [] as Array<Number>;
        popSide = -1;
        overlayEv = 0;
        fx.stop();
        toastText = null;
        _haptics.play(VIBE_INFO, null);
        saved();
    }

    // Play time of the current match in ms: pauses (menu open, app closed) do not count.
    function matchMs() as Number {
        return _clockMs + (_clockFrom >= 0 ? System.getTimer() - _clockFrom : 0);
    }

    // Sets the match clock, e.g. for the store pictures. The clock keeps its running state.
    function setMatchMs(ms as Number) as Void {
        _clockMs = ms > 0 ? ms : 0;
        if (_clockFrom >= 0) {
            _clockFrom = System.getTimer();
        }
    }

    // A new match: the clock starts at 0 and keeps its running state.
    hidden function restartClock() as Void {
        _pastMs += matchMs();
        setMatchMs(0);
    }

    // Average time between points in seconds (match clock, so pauses do not count),
    // without breaks over 3 minutes; -1 when unknown.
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
        _past = lastRecords(_past.add(matchRecord(match, matchMs(), Time.now().value())) as Array<Array>);
        storeRecords(KEY_PAST, _past);
        results.add([match.result(), match.finalText(), match.sa, match.sb, match.wa, match.wb]);
        if (results.size() > MAX_RESULTS) {
            results = results.slice(results.size() - MAX_RESULTS, null);
        }
    }

    // Matches won and lost in this session, with the current match when it is over.
    function tally() as Array<Number> {
        return tallyWith(match.over);
    }

    // The same, but as if the session ends now: an open match counts by its sets.
    hidden function finalTally() as Array<Number> {
        return tallyWith(match.result());
    }

    hidden function tallyWith(cur as Number) as Array<Number> {
        var w = 0;
        var l = 0;
        for (var i = 0; i < results.size(); i++) {
            if (results[i][0] == 1) {
                w++;
            } else if (results[i][0] == 2) {
                l++;
            }
        }
        if (cur == 1) {
            w++;
        } else if (cur == 2) {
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
            // Tennis calls it no-ad, padel golden point (or silver, star point).
            var id = m.rules[0] == DEUCE_STAR ? Rez.Strings.StarPoint
                : m.rules[0] == DEUCE_SILVER ? Rez.Strings.SilverPoint
                : (sport == SPORT_TENNIS ? Rez.Strings.NoAdPoint : Rez.Strings.GoldenPoint);
            return [str(id), C_WHITE, false];
        }
        var adv = m.advantage();
        if (adv >= 0) {
            return ownerBanner(Rez.Strings.Advantage, adv == US, adv == THEM, false);
        }
        if (m.isDeuce()) {
            // Squash at 10-10: no advantage words, the game goes on until one side is 2 points ahead.
            // Padel and tennis: also which deuce of this game it is.
            return [sport == SPORT_SQUASH ? str(Rez.Strings.WinBy2)
                : Lang.format(str(Rez.Strings.DeuceHint), [m.deuces()]), C_WHITE, false];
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
        // Storage is flash and the FIT fields cost time: write both on the next 1 s tick or when the view hides,
        // not on every press. Save and onStop write the fields again before the FIT closes.
        if (!_dirty) {
            _dirtyAt = System.getTimer();
        }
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
        if (!session.start()) {
            dbg("session.start failed");
            recordingOk = false;
        }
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
        var t = fitTotals();
        var text = fitScoreText();
        var values = [text, clampU8(t[0]), clampU8(t[1]), t[2], t[3], clampU8(t[4]), clampU8(t[5])];
        for (var i = 0; i < 7; i++) {
            var f = _fields[i];
            if (f != null) {
                // One try per field: a bad field does not stop the others.
                try {
                    f.setData(values[i]);
                } catch (e) {
                    dbg("setData failed " + i);
                }
            }
        }
    }

    // FIT "score" field: "<matches won>-<lost> | <score of the current or last match>", at most 31 bytes.
    function fitScoreText() as String {
        var t = fitTotals();
        var text = t[4] + "-" + t[5];
        // Finished sets of the current match and, while it runs, its games and points too.
        var cur = !match.hasPoints() ? "" : (_ending ? match.finalText() : match.liveText());
        if (cur.length() == 0 && results.size() > 0) {
            cur = results[results.size() - 1][1] as String;
        }
        if (cur.length() > 0) {
            text += " | " + cur;
        }
        // The FIT string field holds 32 bytes, one is the end byte. Cut by bytes: "·" and Cyrillic take 2.
        while (text.length() > 0 && text.toUtf8Array().size() > 31) {
            text = text.substring(0, text.length() - 1) as String;
        }
        return text;
    }

    // What is played until now is in a saved FIT (or was not recorded): a later FIT and its card do not count it.
    hidden function markBase() as Void {
        _base = totals();
        _basePlayed = results.size() + (match.over != 0 ? 1 : 0);
    }

    hidden var _basePlayed as Number = 0;

    // Totals for the FIT now recording: totals() without what a FIT saved before already holds.
    hidden function fitTotals() as Array<Number> {
        var t = totals();
        for (var i = 0; i < 6; i++) {
            t[i] = t[i] > _base[i] ? t[i] - _base[i] : 0;
        }
        return t;
    }

    // Session totals [sets won, sets lost, points won, points lost, matches won, matches lost]:
    // all matches of the session plus the current one.
    hidden function totals() as Array<Number> {
        var out = [match.sa, match.sb, match.wa, match.wb, 0, 0] as Array<Number>;
        for (var i = 0; i < results.size(); i++) {
            var r = results[i];
            for (var k = 0; k < 4; k++) {
                out[k] += r[k + 2] as Number;
            }
        }
        // Not finalTally() while the match can go on (the system closed the app, Continue): an open match
        // would be a win in this FIT and maybe a loss in the next one.
        var t = _ending ? finalTally() : tally();
        out[4] = t[0];
        out[5] = t[1];
        return out;
    }

    // True inside save(): the match ends now.
    hidden var _ending as Boolean = false;

    // True when the session has points that are not in a saved FIT yet.
    hidden var _newPlay as Boolean = false;    // a point since the last saved FIT (an undo can lower the totals)

    hidden function hasNewPoints() as Boolean {
        var t = totals();
        // At Save an open match gets its result: a win that is in no FIT yet.
        return _newPlay || (_ending && t[4] + t[5] > _base[4] + _base[5]) || t[2] + t[3] > _base[2] + _base[3];
    }

    hidden function hasNewWork() as Boolean {
        if (hasNewPoints()) {
            return true;
        }
        // No point, but more than a minute of recording: a warm-up counts too.
        try {
            var info = Activity.getActivityInfo();
            return info != null && info.timerTime != null && (info.timerTime as Number) > 60000;
        } catch (e) {
            return false;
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

    // True when a change waits too long for a quiet moment: a crash must not lose more than the last seconds.
    function flushDue(now as Number) as Boolean {
        return _dirty && now - _dirtyAt > FLUSH_MAX_MS;
    }

    // Writes the session if a point, undo or swap changed it since the last write.
    function flush() as Void {
        if (_dirty) {
            writeFields();
            persist();
        }
    }

    hidden function persist() as Void {
        _dirty = false;
        if (_closed) {
            return;
        }
        if (!recordOn) {
            // Points played without a recording never count in a later one (Continue with recording on).
            markBase();
        }
        try {
            Application.Storage.setValue(KEY_LIVE, {
                "v" => SAVE_VERSION,
                "sport" => sport,
                "rules" => rules as Array<Application.Storage.ValueType>,
                "first" => match.first,
                "ours" => match.ours as Array<Application.Storage.ValueType>,
                "log" => match.log() as Array<Application.Storage.ValueType>,
                "res" => results as Array<Application.Storage.ValueType>,
                "fit" => _base as Array<Application.Storage.ValueType>,
                "fitn" => _basePlayed,
                "mt" => matchMs(),
                "pt" => _pastMs,
                "at" => Time.now().value()
            } as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
        } catch (e) {
            dbg("persist failed");
            if (!_storeWarned) {
                _storeWarned = true;
                showToast(str(Rez.Strings.StorageFailed), C_WARN, 3000);
            }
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

    // Called when the app ends (RallyApp.onStop).
    function appEnds() as Void {
        if (!recordOn) {
            return;
        }
        try {
            Application.Storage.setValue(KEY_REC_END, Time.now().value());
        } catch (e) {
            dbg("appEnds failed");
        }
    }

    // Time of the whole session from the match clocks (used when there is no recording).
    function sessionMs() as Number {
        return _pastMs + matchMs();
    }

    // The app was closed a moment ago, maybe with a save: the first recording waits (see REC_REST_MS).
    hidden function checkRest() as Void {
        if (gSysClosed) {
            // The user has just answered the Resume / Save menu of the watch: count from now.
            _startAt = System.getTimer() + REC_REST_MS;
            return;
        }
        try {
            var v = Application.Storage.getValue(KEY_LIVE);
            var at = v instanceof Dictionary ? v.get("at") : null;
            // After Save or Discard the session is gone from storage, but the time of the exit is there.
            var end = Application.Storage.getValue(KEY_REC_END);
            if (end instanceof Number && (!(at instanceof Number) || end > at)) {
                at = end;
            }
            if (at instanceof Number) {
                var age = Time.now().value() - at;
                // Full seconds: the real age can be almost 1 s less, so wait 1 s more.
                if (age >= 0 && age <= REC_REST_MS / 1000) {
                    _startAt = System.getTimer() + REC_REST_MS - age * 1000 + 1000;
                }
            }
        } catch (e) {
            dbg("checkRest failed");
        }
    }

    // Totals of a FIT that onStop already saved for this session (see _base), and the match clocks.
    hidden function loadBase() as Void {
        try {
            var v = Application.Storage.getValue(KEY_LIVE);
            if (!(v instanceof Dictionary)) {
                return;
            }
            var o = v.get("ours");
            if (o instanceof Array) {
                var ours = [] as Array<Number>;
                for (var i = 0; i < o.size(); i++) {
                    ours.add(o[i] == 0 ? 0 : (o[i] == 1 ? 1 : -1));
                }
                match.ours = ours;
            }
            var mt = v.get("mt");
            if (mt instanceof Number && mt > 0) {
                setMatchMs(mt);
            }
            var pt = v.get("pt");
            if (pt instanceof Number && pt > 0) {
                _pastMs = pt;
            }
            var bn = v.get("fitn");
            if (bn instanceof Number && bn > 0) {
                _basePlayed = bn;
            }
            var b = v.get("fit");
            if (!(b instanceof Array) || b.size() != 6) {
                return;
            }
            var clean = [] as Array<Number>;
            for (var i = 0; i < 6; i++) {
                var n = b[i];
                if (!(n instanceof Number) || n < 0) {
                    return;
                }
                clean.add(n);
            }
            _base = clean;
            if (bn == null) {
                // Saved by 0.14.0 or older.
                _basePlayed = clean[4] + clean[5];
            }
        } catch (e) {
            dbg("loadBase failed");
        }
    }

    hidden function clearSaved() as Void {
        storeRecords(KEY_PAST, [] as Array<Array>);
        try {
            Application.Storage.deleteValue(KEY_LIVE);
        } catch (e) {
            dbg("clearSaved failed");
        }
    }

    // The menu stops only the match clock. The recording goes on: when the user leaves an app with a stopped
    // recording, the watch can crash or freeze (Garmin bug CIQQA-4836, user decision 2026-12-29).
    function pause() as Void {
        dbg("game.pause");
        _playing = false;
        if (_clockFrom >= 0) {
            _clockMs += System.getTimer() - _clockFrom;
            _clockFrom = -1;
        }
        // The stopped clock is saved on the next flush.
        saved();
    }

    function resume() as Void {
        dbg("game.resume");
        if (_clockFrom < 0) {
            _clockFrom = System.getTimer();
        }
        _playing = true;
        _starting = true;
        startAgain();
    }

    // Called every second by the score page: makes the start that had to wait, and tries a refused start again.
    // A recording that ran and then stopped was stopped by the system (e.g. the watch is off the wrist and locked):
    // never start it from here, that would work against the lock screen. The score page says it, the menu resumes it.
    function checkRecording(now as Number) as Void {
        if (_closed || !recordOn || !_playing) {
            return;
        }
        if (_startAt != null) {
            if (now - (_startAt as Number) >= 0) {
                _startAt = null;
                startAgain();
            }
            return;
        }
        if (isRecording()) {
            recordingOk = true;
            _starting = false;
        } else if (!_starting) {
            recordingOk = false;
        } else if (now - _recTryAt >= REC_RETRY_MS) {
            startAgain();
        }
    }

    hidden function startAgain() as Void {
        if (_closed || !recordOn || _startAt != null) {
            return;
        }
        _recTryAt = System.getTimer();
        try {
            if (_session == null) {
                startSession();
            } else if (!isRecording()) {
                (_session as ActivityRecording.Session).start();
            }
        } catch (e) {
            dbg("start again failed");
        }
        recordingOk = isRecording();
    }

    // User chose Save: close the FIT session and forget the session in storage.
    // Returns false when the FIT could not be saved: then the session stays (in storage too), so Save can be tried again.
    function save() as Boolean {
        dbg("game.save");
        _haptics.stop();
        _ending = true;
        // Points but no recording (rest time after Continue, or it could not be made): try once more now.
        // If that is not possible, keep the match: "Try again" or Exit, never a silent loss.
        if (recordOn && _session == null && hasNewPoints()) {
            if (_startAt == null || System.getTimer() - (_startAt as Number) >= 0) {
                _startAt = null;
                startAgain();
            }
            if (_session == null) {
                _ending = false;
                showToast(str(Rez.Strings.SaveFailed), C_WARN, 3000);
                return false;
            }
        }
        var sum = makeSummary();
        if (!closeSession()) {
            _ending = false;
            showToast(str(Rez.Strings.SaveFailed), C_WARN, 3000);
            return false;
        }
        summary = _fitSaved || !recordOn ? sum : null;
        // If the delete below fails, the kept session must not count this FIT again after Continue.
        if (_fitSaved) {
            markBase();
        }
        persist();
        _closed = true;
        if (match.hasPoints()) {
            _past.add(matchRecord(match, matchMs(), Time.now().value()));
        }
        addHistory(_past);
        clearSaved();
        return true;
    }

    // [matches played, won, lost, time ms, avg heart rate, kcal] for the card after Save; null values are unknown.
    // Counts only what this FIT holds: matches in a FIT that onStop saved before (Continue) are taken off.
    // Without a recording: the whole session, and the time of the match clocks.
    function makeSummary() as Array {
        var played = results.size() + (match.hasPoints() ? 1 : 0);
        if (recordOn) {
            played = played > _basePlayed ? played - _basePlayed : 0;
            // A match that was over in the earlier FIT, then undone and played on.
            if (played == 0 && _newPlay && match.hasPoints()) {
                played = 1;
            }
        }
        // Won and lost are counted from the lines of the card, so they always agree.
        var list = lastResults(played);
        var won = 0;
        var lost = 0;
        for (var i = 0; i < list.size(); i++) {
            if (list[i][0] == 1) {
                won++;
            } else if (list[i][0] == 2) {
                lost++;
            }
        }
        var out = [played, won, lost, null, null, null, list] as Array;
        if (!recordOn) {
            out[3] = sessionMs();
            return out;
        }
        try {
            var info = Activity.getActivityInfo();
            if (info != null) {
                out[3] = info.timerTime;
                out[4] = info.averageHeartRate;
                out[5] = info.calories;
            }
        } catch (e) {
            dbg("summary info failed");
        }
        return out;
    }

    // [Match.result(), score text] of the last n matches, with the current one.
    hidden function lastResults(n as Number) as Array<Array> {
        var out = [] as Array<Array>;
        for (var i = 0; i < results.size(); i++) {
            out.add([results[i][0], results[i][1]]);
        }
        if (match.hasPoints()) {
            out.add([match.result(), match.finalText()]);
        }
        return n < out.size() ? out.slice(out.size() - (n > 0 ? n : 0), null) : out;
    }

    // Saves the FIT session, or discards it when nothing new was played since the last saved FIT
    // (no empty activity). Returns false only when the save failed; the session is then kept.
    hidden function closeSession() as Boolean {
        _fitSaved = false;
        if (_session == null) {
            return true;
        }
        note("close: rec " + isRecording() + " new " + hasNewWork());
        var s = _session as ActivityRecording.Session;
        writeFields();
        var ok = false;
        try {
            if (s.isRecording()) {
                var stopped = s.stop();
                note("close: stop " + stopped);
            }
            if (hasNewWork()) {
                ok = s.save();
                note("close: save " + ok);
                _fitSaved = ok;
                if (ok) {
                    _newPlay = false;
                }
            } else {
                s.discard();
                ok = true;
            }
        } catch (e) {
            note("close: exception");
        }
        if (ok) {
            _session = null;
        }
        return ok;
    }

    // The system ended the app (e.g. wrist-off lock): save the activity, keep the session for "Continue".
    // The saved totals are kept as the base, so a FIT after "Continue" does not count them again.
    function saveIfRecording() as Void {
        dbg("game.saveIfRecording");
        _haptics.stop();
        if (_closed) {
            return;
        }
        // The app ends: nothing may start a recording after this.
        _playing = false;
        var ok = closeSession();
        if (_fitSaved) {
            markBase();
        }
        persist();
        // Not when the user left with Exit after a failed save.
        if ((_fitSaved || !ok || _startAt != null) && !gQuit) {
            setSystemClosed();
        }
    }

    function discard() as Void {
        dbg("game.discard");
        discardRecording();
        clearSaved();
    }

    // Drops the FIT recording only; storage keeps the session (also used when "Continue" fails).
    function discardRecording() as Void {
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
    }
}
