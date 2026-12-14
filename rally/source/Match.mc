import Toybox.Lang;

// Sport ids. Also stored in Application.Storage as the last used sport.
const SPORT_PADEL = 0;
const SPORT_BADMINTON = 1;
const SPORT_VOLLEY = 2;

// Event levels returned by Match.point().
const EV_POINT = 1;
const EV_GAME = 2;
const EV_SET = 3;
const EV_MATCH = 4;

// Side ids.
const US = 0;
const THEM = 1;

// Score state and rules for one match. No UI code here.
//
// Padel: shown as 0/5/3/4 (our short form of 0/15/30/40), deuce and advantage, sets to 6 games (2 clear),
//        tiebreak to 7 (2 clear) at 6-6, best of 3 sets.
// Badminton: rally point to 21 (2 clear, cap 30), best of 3.
// Volleyball: rally point to 25 (15 in the 5th set, 2 clear), best of 5.
class Match {
    var sport as Number;

    var a as Number = 0;        // current points (padel: 0..3, 4 = advantage; or tiebreak points)
    var b as Number = 0;
    var ga as Number = 0;       // games in the current set (padel only)
    var gb as Number = 0;
    var sa as Number = 0;       // sets won
    var sb as Number = 0;
    var serve as Number = US;
    var wa as Number = 0;       // total points won
    var wb as Number = 0;
    var over as Number = 0;     // 0 = running, 1 = we won, 2 = they won

    var sets as Array<Array<Number> > = [] as Array<Array<Number> >;
    // Padel: winner of each game. Other sports: winner of each point.
    var winners as Array<Number> = [] as Array<Number>;

    // Undo history. Each entry: snapshot fields + the side that scored.
    hidden var _hist as Array<Array<Number> > = [] as Array<Array<Number> >;
    hidden const MAX_HIST = 600;

    function initialize(sportId as Number) {
        sport = sportId;
    }

    function isPadel() as Boolean {
        return sport == SPORT_PADEL;
    }

    function isTiebreak() as Boolean {
        return isPadel() && ga == 6 && gb == 6;
    }

    function setsToWin() as Number {
        return sport == SPORT_VOLLEY ? 3 : 2;
    }

    function setNumber() as Number {
        return sa + sb + 1;
    }

    function canUndo() as Boolean {
        return _hist.size() > 0;
    }

    // Adds a point for side. Returns the highest event (EV_*), or 0 if the match is over.
    function point(side as Number) as Number {
        if (over != 0) {
            return 0;
        }
        var snap = snapshot();
        snap.add(side);
        _hist.add(snap);
        if (_hist.size() > MAX_HIST) {
            _hist = _hist.slice(1, null);
        }
        return apply(side);
    }

    // Removes the last point. Returns false when there is nothing to undo.
    function undo() as Boolean {
        var n = _hist.size();
        if (n == 0) {
            return false;
        }
        restore(_hist[n - 1]);
        _hist = _hist.slice(0, n - 1);
        return true;
    }

    // Gives the last point to the other side. Returns the new side, or -1.
    function swapLast() as Number {
        var n = _hist.size();
        if (n == 0) {
            return -1;
        }
        var last = _hist[n - 1];
        var other = last[last.size() - 1] == US ? THEM : US;
        restore(last);
        last[last.size() - 1] = other;
        apply(other);
        return other;
    }

    // What one more point for side would cause, without changing the state.
    function peek(side as Number) as Number {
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
        if (isPadel() && !isTiebreak()) {
            var q = side == US ? b : a;
            if (p == 4) {
                return "AD";
            }
            if (q == 4) {
                return "4";
            }
            return ["0", "5", "3", "4"][p];
        }
        return p.toString();
    }

    function isDeuce() as Boolean {
        return isPadel() && !isTiebreak() && a == 3 && b == 3;
    }

    // US or THEM when that side has the advantage, else -1.
    function advantage() as Number {
        if (!isPadel() || isTiebreak()) {
            return -1;
        }
        if (a == 4) {
            return US;
        }
        return b == 4 ? THEM : -1;
    }

    // Finished sets, e.g. "6-4 3-6 7-6".
    function scoreText() as String {
        var s = "";
        for (var i = 0; i < sets.size(); i++) {
            if (i > 0) {
                s += " ";
            }
            s += sets[i][0] + "-" + sets[i][1];
        }
        return s;
    }

    // ---- internal ----

    hidden function apply(side as Number) as Number {
        if (side == US) {
            wa++;
        } else {
            wb++;
        }
        if (isPadel()) {
            return applyPadel(side);
        }
        return applyRally(side);
    }

    hidden function applyPadel(side as Number) as Number {
        if (isTiebreak()) {
            if (side == US) {
                a++;
            } else {
                b++;
            }
            // Serve changes after the first point, then every two points.
            if ((a + b) % 2 == 1) {
                serve = 1 - serve;
            }
            var x = side == US ? a : b;
            var y = side == US ? b : a;
            if (x >= 7 && x - y >= 2) {
                return winGame(side);
            }
            return EV_POINT;
        }
        var mine = side == US ? a : b;
        var other = side == US ? b : a;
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
            return EV_POINT;
        }
        if (side == US) {
            a++;
        } else {
            b++;
        }
        return EV_POINT;
    }

    hidden function winGame(side as Number) as Number {
        var wasTiebreak = isTiebreak();
        a = 0;
        b = 0;
        serve = 1 - serve;
        winners.add(side);
        if (side == US) {
            ga++;
        } else {
            gb++;
        }
        var x = side == US ? ga : gb;
        var y = side == US ? gb : ga;
        if (wasTiebreak || (x >= 6 && x - y >= 2)) {
            return winSet(side, [ga, gb]);
        }
        return EV_GAME;
    }

    hidden function applyRally(side as Number) as Number {
        if (side == US) {
            a++;
        } else {
            b++;
        }
        serve = side;
        winners.add(side);
        var target = 21;
        var cap = 30;
        if (sport == SPORT_VOLLEY) {
            target = (sa + sb == 4) ? 15 : 25;
            cap = 0;
        }
        var x = side == US ? a : b;
        var y = side == US ? b : a;
        if ((x >= target && x - y >= 2) || (cap > 0 && x >= cap)) {
            var res = [a, b];
            a = 0;
            b = 0;
            return winSet(side, res);
        }
        return EV_POINT;
    }

    hidden function winSet(side as Number, res as Array<Number>) as Number {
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
        return EV_SET;
    }

    hidden function snapshot() as Array<Number> {
        return [a, b, ga, gb, sa, sb, serve, wa, wb, over, sets.size(), winners.size()];
    }

    hidden function restore(s as Array<Number>) as Void {
        a = s[0];
        b = s[1];
        ga = s[2];
        gb = s[3];
        sa = s[4];
        sb = s[5];
        serve = s[6];
        wa = s[7];
        wb = s[8];
        over = s[9];
        if (sets.size() > s[10]) {
            sets = sets.slice(0, s[10]);
        }
        if (winners.size() > s[11]) {
            winners = winners.slice(0, s[11]);
        }
    }
}
