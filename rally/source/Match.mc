import Toybox.Lang;

// Sport ids. Also stored in Application.Storage.
const SPORT_PADEL = 0;
const SPORT_BADMINTON = 1;
const SPORT_VOLLEY = 2;
const SPORT_TENNIS = 3;
const SPORT_SQUASH = 4;
const SPORT_COUNT = 5;    // valid ids are 0 .. SPORT_COUNT - 1

// Event levels returned by Match.point().
const EV_POINT = 1;
const EV_GAME = 2;
const EV_SET = 3;
const EV_MATCH = 4;

// Side ids. They are also the point entries of the log.
const US = 0;
const THEM = 1;
// Log entry: the server changes (coin toss, mistake). Not a point.
const LOG_SWAP = 2;
const LOG_END = 3;        // padel, tennis: the set was closed by hand ("End the set now")

// Padel and tennis deuce modes (rules[0]).
const DEUCE_ADV = 0;      // advantage, as long as needed
const DEUCE_GOLDEN = 1;   // at 40-40 the next point wins the game
const DEUCE_STAR = 2;     // advantage, but the 3rd deuce of a game is a deciding point
const DEUCE_SILVER = 3;   // advantage, but the 2nd deuce of a game is a deciding point

// Set kinds (third value of each finished set).
const SET_NORMAL = 0;
const SET_TIEBREAK = 1;   // set decided by a tiebreak (7-6)
const SET_SUPER = 2;      // super tiebreak to 10 (stored as points)
const SET_CUT = 3;        // closed by hand before its end: shown with a "*"

const SETS_OPEN = 0;      // rules[1] of padel and tennis: no set limit, the players decide when to stop
const SETS_PRO = 9;       // rules[1] of padel and tennis: one long set to 9 games, tiebreak at 8-8 (format D1 of the French federation)

// Rules of a match: 4 numbers, the meaning depends on the sport.
//   padel:      [deuce mode, sets (1, 3, SETS_OPEN or SETS_PRO), deciding set (0 full, 1 super tiebreak), labels (0 = 0-5-3-4, 1 = 0-15-30-40, default)]
//   tennis:     [deuce mode (advantage or golden = no-ad), sets (1, 3, SETS_OPEN or SETS_PRO), deciding set (0 full, 1 super tiebreak), 1]
//   badminton:  [points per game (21, 15, 11), games (1 or 3), 0, 0]
//   squash:     [11 (PAR-11, win by 2), games (5 or 3), 0, 0]
//   volleyball: [sets (5 or 3), 0, 0, 0]
function defaultRules(sport as Number) as Array<Number> {
    if (sport == SPORT_PADEL) {
        return [DEUCE_ADV, 3, 0, 1];
    }
    if (sport == SPORT_TENNIS) {
        return [DEUCE_ADV, 3, 1, 1];
    }
    if (sport == SPORT_BADMINTON) {
        return [21, 3, 0, 0];
    }
    if (sport == SPORT_SQUASH) {
        return [11, 5, 0, 0];
    }
    return [5, 0, 0, 0];
}

// Which deuce of a game is a deciding point: 1 golden, 2 silver, 3 star, 0 = none (advantage).
function decidingDeuce(mode as Number) as Number {
    if (mode == DEUCE_GOLDEN) {
        return 1;
    }
    return mode == DEUCE_SILVER ? 2 : (mode == DEUCE_STAR ? 3 : 0);
}

// Badminton and squash call a set a "game" (best of 3 / 5 games).
function setsAreGames(sport as Number) as Boolean {
    return sport == SPORT_BADMINTON || sport == SPORT_SQUASH;
}

// Saved rules can be old or broken: returns valid rules, never null.
function cleanRules(sport as Number, v as Object?) as Array<Number> {
    var r = defaultRules(sport);
    if (!(v instanceof Array) || v.size() < 4) {
        return r;
    }
    for (var i = 0; i < 4; i++) {
        if (!(v[i] instanceof Number)) {
            return r;
        }
    }
    var x = [v[0], v[1], v[2], v[3]] as Array<Number>;
    if (sport == SPORT_PADEL) {
        if (x[0] >= 0 && x[0] <= DEUCE_SILVER && (x[1] == 1 || x[1] == 3 || x[1] == SETS_OPEN || x[1] == SETS_PRO) && x[2] >= 0 && x[2] <= 1 && x[3] >= 0 && x[3] <= 1) {
            return x;
        }
    } else if (sport == SPORT_TENNIS) {
        if ((x[0] == DEUCE_ADV || x[0] == DEUCE_GOLDEN) && (x[1] == 1 || x[1] == 3 || x[1] == SETS_OPEN || x[1] == SETS_PRO) && x[2] >= 0 && x[2] <= 1) {
            return [x[0], x[1], x[2], 1];
        }
    } else if (sport == SPORT_SQUASH) {
        if (x[1] == 5 || x[1] == 3) {
            return [11, x[1], 0, 0];
        }
    } else if (sport == SPORT_BADMINTON) {
        if ((x[0] == 21 || x[0] == 15 || x[0] == 11) && (x[1] == 1 || x[1] == 3)) {
            return [x[0], x[1], 0, 0];
        }
    } else if (x[0] == 5 || x[0] == 3) {
        return [x[0], 0, 0, 0];
    }
    return r;
}

// Score state and rules for one match. No UI code here.
//
// Padel: deuce + advantage (or golden / silver / star point), sets to 6 games (2 clear), tiebreak to 7 (2 clear)
//        at 6-6, best of 3 or 1 set, optional super tiebreak to 10 as the deciding set. Serve changes every game;
//        in a tiebreak after the first point, then every 2 points. Change ends after odd games, every 6 tiebreak points.
// Tennis: the same engine as padel, labels 0-15-30-40. Golden point = no-ad. No star point.
// Badminton: rally point to 21 (2 clear, cap 30) or 15 / 11, best of 3 or 1. Winner of a rally serves.
// Squash (PAR-11): rally point to 11, 2 clear, no cap, best of 5 or 3. Winner of a rally serves,
//        also first in the next game. No interval, no change of ends.
// Volleyball: rally point to 25 (15 in the deciding set, 2 clear), best of 5 or 3. Teams take turns serving first in a set.
//
// Every log entry (a point, a server change, or a set closed by hand) is kept. The score is rebuilt from the log on undo or a
// correction, so the rules always stay right.
class Match {
    var sport as Number;
    var rev as Number = 0;       // +1 on every change of the log: a cache key for views
    var rules as Array<Number>;
    var first as Number;        // first server of the match

    var a as Number = 0;        // current points (padel, tennis: 0..3, 4 = advantage; or tiebreak points)
    var b as Number = 0;
    var ga as Number = 0;       // games in the current set (padel and tennis only)
    var gb as Number = 0;
    var sa as Number = 0;       // sets won
    var sb as Number = 0;
    var serve as Number = US;
    var wa as Number = 0;       // total points won
    var wb as Number = 0;
    var over as Number = 0;     // 0 = running, 1 = we won, 2 = they won

    // Set by the last point: the players should change ends / take the interval (badminton at 11).
    var changeEnds as Boolean = false;
    var interval as Boolean = false;
    // Points cut off because a correction ended the match earlier (0 when nothing was cut).
    var dropped as Number = 0;

    // Finished sets: [us, them, kind].
    var sets as Array<Array<Number> > = [] as Array<Array<Number> >;
    // Padel and tennis: winner of each game. Other sports: winner of each point.
    var winners as Array<Number> = [] as Array<Number>;

    hidden var _gp as Number = 0;        // padel: points played in the current game
    hidden var _deuces as Number = 0;    // padel: deuces in the current game
    hidden var _tbFirst as Number = US;  // first server of the current tiebreak
    hidden var _setFirst as Number = US; // first server of the current set
    // Padel and tennis doubles: which of us serves (0 = me, 1 = my partner). Not in the log: it changes no score.
    // First of us in each set, -1 = not said. A set without a choice goes on in turns from the set before.
    var ours as Array<Number> = [] as Array<Number>;
    hidden var _turns as Array<Number> = [] as Array<Number>;   // serve turns of our team in each finished set
    hidden var _run as Number = 0;       // squash: points the server won in a row since the serve came over
    hidden var _log as Array<Number> = [] as Array<Number>;
    hidden var _gameStart as Number = 0; // log index where the current game (padel) or set (others) started
    // The log before the last removeLast(), so the next undo puts that point back. Valid while rev == _undoRev.
    hidden var _undoLog as Array<Number>? = null;
    hidden var _undoRev as Number = -1;
    hidden var _undoSide as Number = -1;
    hidden const MAX_LOG = 1500;

    function initialize(sportId as Number, r as Array<Number>?, firstServer as Number) {
        sport = sportId;
        rules = cleanRules(sportId, r);
        first = firstServer == THEM ? THEM : US;
        reset();
    }

    // Padel and tennis: points make games, games make sets (15-30-40, tiebreak at 6-6, in a pro set at 8-8).
    function usesGames() as Boolean {
        return sport == SPORT_PADEL || sport == SPORT_TENNIS;
    }

    function isSuperTiebreak() as Boolean {
        return usesGames() && rules[2] == 1 && rules[1] == 3 && sa == 1 && sb == 1;
    }

    function isTiebreak() as Boolean {
        var at = rules[1] == SETS_PRO ? 8 : 6;
        return usesGames() && ((ga == at && gb == at) || isSuperTiebreak());
    }

    function tiebreakTarget() as Number {
        return isSuperTiebreak() ? 10 : 7;
    }

    function setsToWin() as Number {
        if (sport == SPORT_VOLLEY) {
            return rules[0] == 3 ? 2 : 3;
        }
        if (sport == SPORT_SQUASH) {
            return rules[1] == 3 ? 2 : 3;
        }
        if (isOpen()) {
            return 100000;   // never reached: the log is shorter
        }
        return rules[1] == 1 || rules[1] == SETS_PRO ? 1 : 2;
    }

    // Padel and tennis without a set limit. Such a match never ends by itself.
    function isOpen() as Boolean {
        return usesGames() && rules[1] == SETS_OPEN;
    }

    // The result when the match is left now: like over, but an open match counts its sets.
    // 0 = unfinished, 1 = we won, 2 = they won, 3 = draw.
    function result() as Number {
        if (over != 0 || !isOpen() || (sets.size() == 0 && ga + gb == 0)) {
            return over;
        }
        // The running set counts like a set closed by hand: the team with more games has it.
        var d = sa - sb + (ga > gb ? 1 : (gb > ga ? -1 : 0));
        return d > 0 ? 1 : (d < 0 ? 2 : 3);
    }

    function isDecidingSet() as Boolean {
        return sa == setsToWin() - 1 && sb == setsToWin() - 1;
    }

    function setNumber() as Number {
        // Not sa + sb: a set closed by hand on an equal score has no winner.
        return sets.size() + 1;
    }

    function canUndo() as Boolean {
        return _log.size() > 0 || undoRestores() >= 0;
    }

    // Side of the point that the next undo puts back (it was removed with removeLast), or -1 when undo
    // removes the last log entry as usual.
    function undoRestores() as Number {
        return _undoLog != null && _undoRev == rev ? _undoSide : -1;
    }

    // What the last log entry is (US, THEM, LOG_SWAP, LOG_END), or -1.
    function lastEntry() as Number {
        var n = _log.size();
        return n > 0 ? _log[n - 1] : -1;
    }

    function hasPoints() as Boolean {
        return wa + wb > 0;
    }

    // Adds a point for side. Returns the highest event (EV_*), or 0 if nothing changed.
    function point(side as Number) as Number {
        if (over != 0 || (side != US && side != THEM) || _log.size() >= MAX_LOG) {
            return 0;
        }
        _log.add(side);
        rev += 1;
        return step(_log.size() - 1);
    }

    // The other team serves now. Returns false when the match is over.
    function swapServe() as Boolean {
        if (over != 0 || _log.size() >= MAX_LOG) {
            return false;
        }
        _log.add(LOG_SWAP);
        rev += 1;
        step(_log.size() - 1);
        return true;
    }

    // True when the current set can be closed by hand: at least one game was played in it.
    // Not in a super tiebreak: that is one game for the match.
    function canEndSet() as Boolean {
        return over == 0 && canCut() && _log.size() < MAX_LOG;
    }

    // Equal games in a match of one set: closing it would leave no winner and start a second set.
    hidden function canCut() as Boolean {
        return usesGames() && !isSuperTiebreak() && ga + gb > 0 && !(ga == gb && setsToWin() == 1);
    }

    // Closes the set with the games of this moment, e.g. when the court time ends. The team with more games
    // wins it; on equal games nobody does. An unfinished game does not count. Returns EV_SET or EV_MATCH, 0 = not possible.
    function endSet() as Number {
        if (!canEndSet()) {
            return 0;
        }
        _log.add(LOG_END);
        rev += 1;
        return step(_log.size() - 1);
    }

    function isFull() as Boolean {
        return _log.size() >= MAX_LOG;
    }

    // Removes the last log entry. Returns false when there is nothing to undo.
    function undo() as Boolean {
        if (undoRestores() >= 0) {
            // Undo of a removed point: the log as it was before, with the later points that were cut.
            _log = _undoLog as Array<Number>;
            _undoLog = null;
            rev += 1;
            replay();
            return true;
        }
        _undoLog = null;
        var n = _log.size();
        if (n == 0) {
            return false;
        }
        var last = _log[n - 1];
        _log = _log.slice(0, n - 1);
        rev += 1;
        replay();
        if (last == LOG_END && ours.size() > sets.size() + 1) {
            // The set was closed by mistake: a choice made for the set after it does not count.
            ours = ours.slice(0, sets.size() + 1);
        }
        return true;
    }

    // True when side has a point in the current game (padel) or set (other sports).
    function canRemove(side as Number) as Boolean {
        return findRemovable(side) >= 0;
    }

    // Removes the last point of side, only inside the current game or set: older games stay as they were.
    function removeLast(side as Number) as Boolean {
        var i = findRemovable(side);
        if (i < 0) {
            return false;
        }
        var before = _log;
        var rest = _log.slice(0, i);
        rest.addAll(_log.slice(i + 1, null));
        _log = rest;
        rev += 1;
        replay();
        _undoLog = before;
        _undoSide = before[i];
        _undoRev = rev;
        return true;
    }

    hidden function findRemovable(side as Number) as Number {
        if (over != 0) {
            return -1;
        }
        for (var i = _log.size() - 1; i >= _gameStart && i >= 0; i--) {
            if (_log[i] == side) {
                return i;
            }
        }
        return -1;
    }

    // Serve turns our team had in this set before the current one (while they serve: before our next one).
    // In a set the teams serve in turns, and so do the partners. In a tiebreak a turn is 1 point, then 2 points each.
    hidden function ourTurn() as Number {
        var g = ga + gb;
        if (isTiebreak()) {
            var k = (a + b + 1) / 2;
            return g / 2 + (_tbFirst == US ? (k + 1) / 2 : k / 2);
        }
        // Did our team serve the first game of this set?
        var usFirst = (g % 2 == 0) == (serve == US);
        return usFirst ? (g + 1) / 2 : g / 2;
    }

    // Who of us serves now, or next while they serve: 0 = me, 1 = my partner, -1 = not known.
    function ourServer() as Number {
        if (!usesGames()) {
            return -1;
        }
        var s = -1;
        for (var i = 0; i <= sets.size(); i++) {
            if (i < ours.size() && ours[i] >= 0) {
                s = ours[i];
            } else if (s >= 0 && i > 0) {
                s = (s + _turns[i - 1]) % 2;
            }
        }
        return s < 0 ? -1 : (s + ourTurn()) % 2;
    }

    // Says who of us serves now (or next). The order in a set is fixed, so this corrects the whole set.
    function setOurServer(who as Number) as Void {
        if (!usesGames() || (who != 0 && who != 1)) {
            return;
        }
        var n = sets.size();
        var list = ours.slice(0, ours.size() < n ? ours.size() : n);
        while (list.size() < n) {
            list.add(-1);
        }
        list.add((who + ourTurn()) % 2);
        ours = list;
    }

    // Copy of the log, to save the match.
    function log() as Array<Number> {
        return _log.slice(0, null);
    }

    // Rebuilds the match from a saved log. Bad entries are skipped.
    function loadLog(saved as Array) as Void {
        var clean = [] as Array<Number>;
        for (var i = 0; i < saved.size() && clean.size() < MAX_LOG; i++) {
            var v = saved[i];
            if (v == US || v == THEM || v == LOG_SWAP || v == LOG_END) {
                clean.add(v as Number);
            }
        }
        _log = clean;
        rev += 1;
        replay();
        dropped = 0;
    }

    hidden function reset() as Void {
        a = 0;
        b = 0;
        ga = 0;
        gb = 0;
        sa = 0;
        sb = 0;
        serve = first;
        wa = 0;
        wb = 0;
        over = 0;
        changeEnds = false;
        interval = false;
        sets = [] as Array<Array<Number> >;
        winners = [] as Array<Number>;
        _turns = [] as Array<Number>;
        _gp = 0;
        _deuces = 0;
        _tbFirst = first;
        _setFirst = first;
        _run = 0;
        _gameStart = 0;
    }

    hidden function replay() as Void {
        reset();
        dropped = 0;
        var n = _log.size();
        for (var i = 0; i < n; i++) {
            if (over != 0) {
                // A correction ended the match earlier: later points do not count.
                for (var j = i; j < n; j++) {
                    if (_log[j] == US || _log[j] == THEM) {
                        dropped++;
                    }
                }
                _log = _log.slice(0, i);
                rev += 1;
                break;
            }
            step(i);
        }
        // Flags belong to a new point only.
        changeEnds = false;
        interval = false;
    }

    // Applies log entry i and keeps track of where the current game or set started.
    hidden function step(i as Number) as Number {
        var ev = apply(_log[i]);
        if ((usesGames() && ev >= EV_GAME) || ev >= EV_SET) {
            _gameStart = i + 1;
        }
        return ev;
    }

    // Points in order, for the Momentum page: [winner, event, server before the point, 1 if a tiebreak point else 0] each.
    // Server changes and closed sets are not points, so they are left out. A set closed by hand marks the last point
    // before it as the end of a set; in the middle of a game also as "tiebreak", so it never counts as a break.
    // The state is the same after the call.
    // One pass: the log is always valid (replay cuts it), so replaying it from the start ends in the same state.
    function timeline() as Array<Array<Number> > {
        var out = [] as Array<Array<Number> >;
        var n = _log.size();
        var ends = changeEnds;
        var iv = interval;
        reset();
        // Padel and tennis: the serve goes strictly in turns, so "Server" in the middle of a set says that it was
        // wrong from the start: the points before change too. Before the first point of a set it is a new choice.
        // Two presses there cancel each other.
        var from = 0;
        var before = -1;
        var setAt = 0;
        for (var i = 0; i < n && over == 0; i++) {
            var e = _log[i];
            var srv = serve;
            var tb = isTiebreak() ? 1 : 0;
            var ev = step(i);
            if (e == US || e == THEM) {
                out.add([e, ev, srv, tb]);
                if (ev >= EV_SET) {
                    setAt = out.size();
                }
            } else if (e == LOG_SWAP && usesGames()) {
                if (setAt == out.size()) {
                    if (from == setAt && before >= 0) {
                        from = before;
                        before = -1;
                    } else {
                        before = from;
                        from = setAt;
                    }
                    continue;
                }
                for (var k = from; k < out.size(); k++) {
                    out[k][2] = 1 - out[k][2];
                }
            } else if (e == LOG_END && ev != 0 && out.size() > 0) {
                var p = out[out.size() - 1];
                if (p[1] < EV_GAME) {
                    p[3] = 1;
                }
                p[1] = EV_SET;
                setAt = out.size();
            }
        }
        changeEnds = ends;
        interval = iv;
        return out;
    }

    // About the last point, when it ended a game or set: [points our team won in a row, lowest lead in that game (points),
    // lowest lead in that set (games), lowest lead in that set (points)]. Lead = us minus them, 0 when never behind.
    // One pass like timeline(), but without its big list: Game.point() needs it while a page may hold that list.
    function lastWin() as Array<Number> {
        var n = _log.size();
        var ends = changeEnds;
        var iv = interval;
        var run = 0;
        var d = [0, 0, 0] as Array<Number>;      // lead now: game points, set games, set points
        var low = [0, 0, 0] as Array<Number>;
        var out = [0, 0, 0, 0] as Array<Number>;
        reset();
        for (var i = 0; i < n && over == 0; i++) {
            var e = _log[i];
            var ev = step(i);
            if (e == US || e == THEM) {
                var w = e == US ? 1 : -1;
                run = w > 0 ? run + 1 : 0;
                d[0] += w;
                d[1] += ev >= EV_GAME ? w : 0;
                d[2] += w;
                for (var j = 0; j < 3; j++) {
                    low[j] = d[j] < low[j] ? d[j] : low[j];
                    out[j + 1] = low[j];
                }
                out[0] = run;
            }
            if (ev >= EV_GAME) {
                d[0] = 0;
                low[0] = 0;
            }
            if (ev >= EV_SET) {
                d = [0, 0, 0] as Array<Number>;
                low = [0, 0, 0] as Array<Number>;
            }
        }
        changeEnds = ends;
        interval = iv;
        return out;
    }

    // What one more point for side would cause, without changing the state.
    // Views ask this on every frame: the answer is kept until the log changes.
    hidden var _peekRev as Number = -1;
    hidden var _peek as Array<Number> = [0, 0] as Array<Number>;

    function peek(side as Number) as Number {
        if (_peekRev != rev) {
            _peek = [peekNow(US), peekNow(THEM)] as Array<Number>;
            _peekRev = rev;
        }
        return _peek[side == US ? 0 : 1];
    }

    hidden function peekNow(side as Number) as Number {
        if (over != 0) {
            return 0;
        }
        var snap = snapshot();
        var ev = apply(side);
        restore(snap);
        return ev;
    }

    // Text for the big score numbers.
    function pointLabel(side as Number) as String {
        var p = side == US ? a : b;
        if (usesGames() && !isTiebreak()) {
            var q = side == US ? b : a;
            var names = rules[3] == 1 ? ["0", "15", "30", "40"] : ["0", "5", "3", "4"];
            if (p == 4) {
                return "AD";
            }
            if (q == 4) {
                return names[3];
            }
            return names[p];
        }
        return p.toString();
    }

    // 40-40 with advantage play still to come. Squash: 10-10 or more, play on until 2 clear.
    function isDeuce() as Boolean {
        if (sport == SPORT_SQUASH) {
            return over == 0 && a == b && a >= 10;
        }
        return usesGames() && !isTiebreak() && a == 3 && b == 3 && !decidingAtDeuce();
    }

    // How many times this game was at 40-40.
    function deuces() as Number {
        return _deuces;
    }

    // 40-40 and the next point wins the game (golden, silver or star point).
    function isDecidingPoint() as Boolean {
        return usesGames() && !isTiebreak() && a == 3 && b == 3 && decidingAtDeuce();
    }

    // US or THEM when that side has the advantage, else -1.
    function advantage() as Number {
        if (!usesGames() || isTiebreak()) {
            return -1;
        }
        if (a == 4) {
            return US;
        }
        return b == 4 ? THEM : -1;
    }

    // Court side of the server as a code, not text (the views map it to their strings):
    // "R" (right / deuce court), "L" (left), or "" when the sport has no rule for it.
    // Padel and tennis: "" at a golden / star / no-ad point, because the receivers pick the side.
    // Squash: "P" when the server may pick the box (new game, or the serve just came over). Then the box
    // changes on every point the server wins; we assume the first pick was "R".
    function serveSide() as String {
        if (over != 0) {
            return "";
        }
        if (usesGames()) {
            if (isDecidingPoint()) {
                return "";
            }
            var n = isTiebreak() ? a + b : _gp;
            return n % 2 == 0 ? "R" : "L";
        }
        if (sport == SPORT_BADMINTON) {
            var own = serve == US ? a : b;
            return own % 2 == 0 ? "R" : "L";
        }
        if (sport == SPORT_SQUASH) {
            if (_run == 0) {
                return "P";
            }
            return _run % 2 == 1 ? "L" : "R";
        }
        return "";
    }

    // Finished sets, e.g. "6-4 3-6 [10-8]". A set closed by hand has a star: "4-2*".
    function scoreText() as String {
        return lastSets(sets.size());
    }

    // The last n finished sets, with "…" in front when there are more (an open match can have many).
    function lastSets(n as Number) as String {
        var from = sets.size() > n ? sets.size() - n : 0;
        var s = from > 0 ? "… " : "";
        for (var i = from; i < sets.size(); i++) {
            if (i > from) {
                s += " ";
            }
            s += setText(i);
        }
        return s;
    }

    function setText(i as Number) as String {
        var t = sets[i][0] + "-" + sets[i][1];
        if (sets[i][2] == SET_SUPER) {
            return "[" + t + "]";
        }
        return sets[i][2] == SET_CUT ? t + "*" : t;
    }

    // The score of a match that is left now. An open match ends here, so its last set gets the star of an unfinished set.
    function finalText() as String {
        return finalSets(3);
    }

    // The same with the last n finished sets.
    function finalSets(n as Number) as String {
        if (over != 0) {
            return scoreText();
        }
        if (!isOpen() || (sets.size() == 0 && ga + gb == 0)) {
            return liveText();
        }
        var s = lastSets(n);
        if (ga + gb > 0) {
            s += (s.length() > 0 ? " " : "") + ga + "-" + gb + "*";
        }
        return s;
    }

    // The whole score now, e.g. "6-4 · 3-2 · 40-15". For menus.
    function liveText() as String {
        // An open match can have many sets: the score of now must not be cut off.
        var s = isOpen() ? lastSets(2) : scoreText();
        if (over != 0) {
            return s;
        }
        var parts = s.length() > 0 ? s + " · " : "";
        if (usesGames() && !isSuperTiebreak()) {
            parts += ga + "-" + gb + " · ";
        }
        return parts + pointLabel(US) + "-" + pointLabel(THEM);
    }

    // ---- internal ----

    hidden function decidingAtDeuce() as Boolean {
        var n = decidingDeuce(rules[0]);
        return n > 0 && _deuces >= n;
    }

    hidden function apply(entry as Number) as Number {
        changeEnds = false;
        interval = false;
        if (entry == LOG_SWAP) {
            serve = 1 - serve;
            _run = 0;
            // In a tiebreak the serve order shifts by one: the first server of the tiebreak was the other team.
            // The next set starts with the team that received first, so this must follow the swap.
            if (isTiebreak()) {
                _tbFirst = 1 - _tbFirst;
            }
            if (a + b == 0 && ga + gb == 0) {
                _setFirst = serve;
            }
            return 0;
        }
        if (entry == LOG_END) {
            return cutSet();
        }
        if (entry == US) {
            wa++;
        } else {
            wb++;
        }
        if (usesGames()) {
            return applyPadel(entry);
        }
        return applyRally(entry);
    }

    hidden function applyPadel(side as Number) as Number {
        if (isTiebreak()) {
            if (side == US) {
                a++;
            } else {
                b++;
            }
            var n = a + b;
            // Serve changes after the first point, then every two points.
            if (n % 2 == 1) {
                serve = 1 - serve;
            }
            var x = side == US ? a : b;
            var y = side == US ? b : a;
            if (x >= tiebreakTarget() && x - y >= 2) {
                return winGame(side);
            }
            if (n % 6 == 0) {
                changeEnds = true;
            }
            return EV_POINT;
        }
        _gp++;
        var mine = side == US ? a : b;
        var other = side == US ? b : a;
        if (mine == 3 && other == 3 && decidingAtDeuce()) {
            return winGame(side);
        }
        if (mine == 4 || (mine == 3 && other < 3)) {
            // Advantage, or 40 against less than 40: game.
            return winGame(side);
        }
        if (other == 4) {
            // The other side loses the advantage: back to deuce.
            if (side == US) {
                b = 3;
            } else {
                a = 3;
            }
            _deuces++;
            return EV_POINT;
        }
        if (side == US) {
            a++;
        } else {
            b++;
        }
        if (a == 3 && b == 3) {
            _deuces++;
        }
        return EV_POINT;
    }

    hidden function winGame(side as Number) as Number {
        var wasTiebreak = isTiebreak();
        var wasSuper = isSuperTiebreak();
        var pa = a;
        var pb = b;
        // After a tiebreak the team that received first serves first.
        serve = wasTiebreak ? 1 - _tbFirst : 1 - serve;
        a = 0;
        b = 0;
        _gp = 0;
        _deuces = 0;
        winners.add(side);
        if (wasSuper) {
            return winSet(side, [pa, pb, SET_SUPER]);
        }
        if (side == US) {
            ga++;
        } else {
            gb++;
        }
        // Change ends after every odd game of a set (also when the set ends on an odd total).
        changeEnds = (ga + gb) % 2 == 1;
        var x = side == US ? ga : gb;
        var y = side == US ? gb : ga;
        if (wasTiebreak || (x >= (rules[1] == SETS_PRO ? 9 : 6) && x - y >= 2)) {
            var ends = changeEnds;
            var ev = winSet(side, [ga, gb, wasTiebreak ? SET_TIEBREAK : SET_NORMAL]);
            changeEnds = ends;
            return ev;
        }
        if (isTiebreak()) {
            _tbFirst = serve;
        }
        return EV_GAME;
    }

    // LOG_END. After a correction the set can be empty: then the entry does nothing.
    hidden function cutSet() as Number {
        if (!canCut()) {
            return 0;
        }
        if (isTiebreak()) {
            // The serve order of the games goes on, not the one inside the tiebreak.
            serve = _tbFirst;
        }
        // In the middle of a game the same team serves again: that game does not count.
        a = 0;
        b = 0;
        _gp = 0;
        _deuces = 0;
        var res = [ga, gb, SET_CUT] as Array<Number>;
        var ev;
        if (ga == gb) {
            _turns.add(ourTurn());
            sets.add(res);
            ga = 0;
            gb = 0;
            _setFirst = serve;
            ev = EV_SET;
        } else {
            ev = winSet(ga > gb ? US : THEM, res);
        }
        // The last finished game already asked for the change of ends, if there was one.
        changeEnds = false;
        return ev;
    }

    hidden function applyRally(side as Number) as Number {
        _run = side == serve ? _run + 1 : 0;
        if (side == US) {
            a++;
        } else {
            b++;
        }
        serve = side;
        winners.add(side);
        var x = side == US ? a : b;
        var y = side == US ? b : a;
        var target = 25;
        var cap = 0;
        if (sport == SPORT_BADMINTON) {
            target = rules[0];
            cap = target == 21 ? 30 : (target == 15 ? 21 : 15);
            // Interval when the leader first reaches 11 (8 / 6 in short games); change ends there in the last game.
            var mid = (target + 1) / 2;
            if (x == mid && y < mid) {
                interval = true;
                changeEnds = isDecidingSet();
            }
        } else if (sport == SPORT_SQUASH) {
            target = rules[0];
        } else if (isDecidingSet()) {
            target = 15;
            // Deciding set: change ends when the leader reaches 8.
            if (x == 8 && y < 8) {
                changeEnds = true;
            }
        }
        if ((x >= target && x - y >= 2) || (cap > 0 && x >= cap)) {
            var res = [a, b, SET_NORMAL];
            a = 0;
            b = 0;
            interval = false;
            _run = 0;
            var ev = winSet(side, res);
            changeEnds = ev != EV_MATCH && sport != SPORT_SQUASH;
            return ev;
        }
        return EV_POINT;
    }

    hidden function winSet(side as Number, res as Array<Number>) as Number {
        _turns.add(usesGames() ? ourTurn() : 0);
        sets.add(res);
        ga = 0;
        gb = 0;
        if (side == US) {
            sa++;
        } else {
            sb++;
        }
        if (sa == setsToWin()) {
            over = 1;
            return EV_MATCH;
        }
        if (sb == setsToWin()) {
            over = 2;
            return EV_MATCH;
        }
        if (sport == SPORT_VOLLEY) {
            // Volleyball: the team that received first in the last set serves first now.
            serve = 1 - _setFirst;
        }
        _setFirst = serve;
        if (isSuperTiebreak()) {
            _tbFirst = serve;
        }
        return EV_SET;
    }

    hidden function snapshot() as Array {
        return [a, b, ga, gb, sa, sb, serve, wa, wb, over, sets.size(), winners.size(),
            _gp, _deuces, _tbFirst, _setFirst, changeEnds, interval, _run];
    }

    hidden function restore(s as Array) as Void {
        a = s[0] as Number;
        b = s[1] as Number;
        ga = s[2] as Number;
        gb = s[3] as Number;
        sa = s[4] as Number;
        sb = s[5] as Number;
        serve = s[6] as Number;
        wa = s[7] as Number;
        wb = s[8] as Number;
        over = s[9] as Number;
        var ns = s[10] as Number;
        var nw = s[11] as Number;
        if (sets.size() > ns) {
            sets = sets.slice(0, ns);
            _turns = _turns.slice(0, ns);
        }
        if (winners.size() > nw) {
            winners = winners.slice(0, nw);
        }
        _gp = s[12] as Number;
        _deuces = s[13] as Number;
        _tbFirst = s[14] as Number;
        _setFirst = s[15] as Number;
        changeEnds = s[16] as Boolean;
        interval = s[17] as Boolean;
        _run = s[18] as Number;
    }
}
