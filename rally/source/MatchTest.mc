import Toybox.Lang;
import Toybox.Test;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.System;
import Toybox.Time;

// Padel with the 0-5-3-4 labels when rules is null (the default is 0-15-30-40): the older tests use them.
function padel(rules as Array<Number>?) as Match {
    return new Match(SPORT_PADEL, rules == null ? [DEUCE_ADV, 3, 0, 0] : rules, US);
}

(:test)
function padelDeuceAndAdvantage(logger as Logger) as Boolean {
    var m = padel(null);
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "5");
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "3");
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "4");
    m.point(THEM);
    m.point(THEM);
    m.point(THEM);
    Test.assert(m.isDeuce());
    Test.assert(!m.isDecidingPoint());
    Test.assertEqual(m.point(US), EV_POINT);
    Test.assertEqual(m.pointLabel(US), "AD");
    Test.assertEqual(m.pointLabel(THEM), "4");
    Test.assertEqual(m.advantage(), US);
    Test.assertEqual(m.point(THEM), EV_POINT);
    Test.assert(m.isDeuce());
    m.point(THEM);
    Test.assertEqual(m.advantage(), THEM);
    Test.assertEqual(m.point(THEM), EV_GAME);
    Test.assertEqual(m.gb, 1);
    Test.assertEqual(m.a + m.b, 0);
    return true;
}

(:test)
function padelLabels15(logger as Logger) as Boolean {
    var m = padel([DEUCE_ADV, 3, 0, 1]);
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "15");
    m.point(US);
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "40");
    Test.assertEqual(m.pointLabel(THEM), "0");
    Test.assertEqual(m.liveText(), "0-0 · 40-0");
    return true;
}

(:test)
function padelGoldenPoint(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 0, 0]);
    for (var i = 0; i < 3; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assert(m.isDecidingPoint());
    Test.assert(!m.isDeuce());
    Test.assertEqual(m.peek(THEM), EV_GAME);
    Test.assertEqual(m.point(THEM), EV_GAME);
    Test.assertEqual(m.gb, 1);
    return true;
}

(:test)
function padelStarPoint(logger as Logger) as Boolean {
    var m = padel([DEUCE_STAR, 3, 0, 0]);
    for (var i = 0; i < 3; i++) {
        m.point(US);
        m.point(THEM);
    }
    // 1st deuce: advantage play.
    Test.assert(m.isDeuce());
    m.point(US);
    m.point(THEM);
    // 2nd deuce: advantage play again.
    Test.assert(m.isDeuce());
    m.point(THEM);
    m.point(US);
    // 3rd deuce: the next point wins.
    Test.assert(m.isDecidingPoint());
    Test.assertEqual(m.point(US), EV_GAME);
    Test.assertEqual(m.ga, 1);
    return true;
}

(:test)
function padelSetAndTiebreak(logger as Logger) as Boolean {
    var m = padel(null);
    // 6-6 in games.
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
    Test.assert(m.isTiebreak());
    Test.assertEqual(m.tiebreakTarget(), 7);
    for (var i = 0; i < 6; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assertEqual(m.pointLabel(US), "6");
    m.point(US);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assertEqual(m.scoreText(), "7-6");
    Test.assertEqual(m.sets[0][2], SET_TIEBREAK);
    Test.assertEqual(m.sa, 1);
    // 13 games in the set: change ends.
    Test.assert(m.changeEnds);
    return true;
}

// After a tiebreak the team that received first serves first, whatever the tiebreak score.
(:test)
function padelServerAfterTiebreak(logger as Logger) as Boolean {
    var scores = [[7, 0], [7, 2], [7, 5], [9, 7]];
    for (var f = 0; f < 2; f++) {
        for (var s = 0; s < scores.size(); s++) {
            var m = new Match(SPORT_PADEL, null, f);
            for (var g = 0; g < 6; g++) {
                winGame(m, US);
                winGame(m, THEM);
            }
            var tbFirst = m.serve;
            var x = scores[s][0];
            var y = scores[s][1];
            // Lose y points first (but never reach 7 before us), then win x points.
            for (var i = 0; i < y; i++) {
                m.point(THEM);
                if (i < x - 2) {
                    m.point(US);
                }
            }
            while (m.sa == 0) {
                m.point(US);
            }
            Test.assertEqual(m.serve, 1 - tbFirst);
        }
    }
    return true;
}

(:test)
function padelServeRotationAndSide(logger as Logger) as Boolean {
    var m = new Match(SPORT_PADEL, null, THEM);
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.serveSide(), "R");
    m.point(US);
    Test.assertEqual(m.serveSide(), "L");
    m.point(US);
    Test.assertEqual(m.serveSide(), "R");
    m.point(US);
    m.point(US);
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.serveSide(), "R");
    // Game 1 ended: change ends. Game 2: no change.
    Test.assert(m.changeEnds);
    winGame(m, US);
    Test.assert(!m.changeEnds);
    return true;
}

(:test)
function padelSuperTiebreak(logger as Logger) as Boolean {
    var m = padel([DEUCE_ADV, 3, 1, 0]);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
    }
    for (var g = 0; g < 6; g++) {
        winGame(m, THEM);
    }
    Test.assert(m.isSuperTiebreak());
    Test.assert(m.isTiebreak());
    Test.assertEqual(m.tiebreakTarget(), 10);
    for (var i = 0; i < 8; i++) {
        m.point(US);
        m.point(THEM);
    }
    m.point(US);
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.scoreText(), "6-0 0-6 [10-8]");
    Test.assertEqual(m.over, 1);
    return true;
}

(:test)
function padelOneSet(logger as Logger) as Boolean {
    var m = padel([DEUCE_ADV, 1, 1, 0]);
    for (var g = 0; g < 5; g++) {
        winGame(m, THEM);
    }
    m.point(THEM);
    m.point(THEM);
    m.point(THEM);
    Test.assertEqual(m.peek(THEM), EV_MATCH);
    winGame(m, THEM);
    Test.assertEqual(m.over, 2);
    Test.assert(!m.isSuperTiebreak());
    return true;
}

(:test)
function padelMatchAndUndo(logger as Logger) as Boolean {
    var m = padel(null);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
    }
    Test.assertEqual(m.scoreText(), "6-0");
    for (var g = 0; g < 5; g++) {
        winGame(m, US);
    }
    m.point(US);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(m.point(US), 0);
    Test.assert(m.undo());
    Test.assertEqual(m.over, 0);
    Test.assertEqual(m.ga, 5);
    Test.assertEqual(m.sets.size(), 1);
    return true;
}

(:test)
function removeLastOfOneSide(logger as Logger) as Boolean {
    var m = padel(null);
    m.point(US);
    m.point(THEM);
    m.point(US);
    // Remove their only point: we keep both of ours.
    Test.assert(m.removeLast(THEM));
    Test.assertEqual(m.pointLabel(US), "3");
    Test.assertEqual(m.pointLabel(THEM), "0");
    Test.assertEqual(m.wb, 0);
    Test.assert(!m.removeLast(THEM));
    // Undo puts the removed point back, then removes the log entries as usual.
    Test.assert(m.undo());
    Test.assertEqual(m.pointLabel(US), "3");
    Test.assertEqual(m.pointLabel(THEM), "5");
    Test.assert(m.undo());
    Test.assertEqual(m.pointLabel(US), "5");
    Test.assert(m.undo());
    Test.assert(m.undo());
    Test.assert(!m.canUndo());
    Test.assert(!m.undo());
    return true;
}

// "− point" only works inside the current game: an older game is never taken back.
(:test)
function removeLastOnlyInCurrentGame(logger as Logger) as Boolean {
    var m = padel(null);
    winGame(m, US);
    m.point(THEM);
    Test.assertEqual(m.ga, 1);
    Test.assert(!m.canRemove(US));
    Test.assert(!m.removeLast(US));
    Test.assertEqual(m.ga, 1);
    Test.assert(m.removeLast(THEM));
    Test.assertEqual(m.ga, 1);
    Test.assertEqual(m.pointLabel(THEM), "0");
    // Saved log gives the same match.
    var copy = padel(null);
    copy.loadLog(m.log());
    Test.assertEqual(copy.ga, m.ga);
    Test.assertEqual(copy.wa, m.wa);
    // Bad saved data is skipped.
    var bad = padel(null);
    bad.loadLog([US, 7, null, "x", THEM, LOG_SWAP] as Array);
    Test.assertEqual(bad.wa + bad.wb, 2);
    return true;
}

(:test)
function swapServeAndUndo(logger as Logger) as Boolean {
    var m = padel(null);
    Test.assertEqual(m.serve, US);
    Test.assert(m.swapServe());
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.lastEntry(), LOG_SWAP);
    Test.assert(!m.hasPoints());
    winGame(m, US);
    Test.assertEqual(m.serve, US);
    // The swap is replayed from the log.
    var copy = padel(null);
    copy.loadLog(m.log());
    Test.assertEqual(copy.serve, US);
    Test.assert(m.undo());
    Test.assert(m.undo());
    Test.assert(m.undo());
    Test.assert(m.undo());
    Test.assert(m.undo());
    Test.assertEqual(m.serve, US);
    Test.assert(!m.canUndo());
    return true;
}

(:test)
function badmintonDeuceAndCap(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, null, US);
    for (var i = 0; i < 20; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assertEqual(m.point(US), EV_POINT);   // 21-20, no win
    m.point(THEM);                              // 21-21
    for (var i = 0; i < 8; i++) {
        m.point(US);
        m.point(THEM);
    }
    // 29-29: the next point wins at the cap of 30.
    Test.assertEqual(m.peek(THEM), EV_SET);
    Test.assertEqual(m.point(THEM), EV_SET);
    Test.assertEqual(m.scoreText(), "29-30");
    Test.assertEqual(m.serve, THEM);
    Test.assert(m.changeEnds);
    return true;
}

(:test)
function badmintonIntervalAndSide(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, null, US);
    Test.assertEqual(m.serveSide(), "R");
    m.point(US);
    Test.assertEqual(m.serveSide(), "L");
    for (var i = 0; i < 9; i++) {
        m.point(US);
    }
    Test.assert(!m.interval);
    m.point(US);
    // Leader reaches 11: interval, no change of ends in game 1.
    Test.assert(m.interval);
    Test.assert(!m.changeEnds);
    m.point(THEM);
    Test.assert(!m.interval);
    return true;
}

(:test)
function badmintonShortGames(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, [15, 1, 0, 0], US);
    for (var i = 0; i < 20; i++) {
        m.point(US);
        m.point(THEM);
    }
    // 20-20 at 15 points: cap 21.
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.scoreText(), "21-20");
    return true;
}

(:test)
function volleyballFifthSetTo15(logger as Logger) as Boolean {
    var m = new Match(SPORT_VOLLEY, null, US);
    for (var s = 0; s < 2; s++) {
        winRallySet(m, US, 25);
        winRallySet(m, THEM, 25);
    }
    Test.assertEqual(m.setNumber(), 5);
    for (var i = 0; i < 7; i++) {
        m.point(US);
    }
    Test.assert(!m.changeEnds);
    m.point(US);
    // Deciding set: change ends at 8.
    Test.assert(m.changeEnds);
    for (var i = 0; i < 6; i++) {
        m.point(US);
    }
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(m.scoreText(), "25-0 0-25 25-0 0-25 15-0");
    return true;
}

// Volleyball: teams take turns serving first in a set, whoever won the last rally.
(:test)
function volleyballFirstServerAlternates(logger as Logger) as Boolean {
    var m = new Match(SPORT_VOLLEY, [3, 0, 0, 0], US);
    winRallySet(m, US, 25);
    Test.assertEqual(m.serve, THEM);
    winRallySet(m, US, 10);
    winRallySet(m, THEM, 25);
    // Set 3 is the deciding set of a best of 3: to 15, and US serves first again.
    Test.assertEqual(m.serve, US);
    Test.assert(m.isDecidingSet());
    winRallySet(m, US, 15);
    Test.assertEqual(m.over, 1);
    return true;
}

(:test)
function rulesAreCleaned(logger as Logger) as Boolean {
    Test.assertEqual(cleanRules(SPORT_PADEL, null)[1], 3);
    Test.assertEqual(cleanRules(SPORT_PADEL, [9, 3, 0, 0])[0], DEUCE_ADV);
    Test.assertEqual(cleanRules(SPORT_PADEL, [1, 1, 1, 1])[0], DEUCE_GOLDEN);
    Test.assertEqual(cleanRules(SPORT_BADMINTON, [12, 3, 0, 0])[0], 21);
    Test.assertEqual(cleanRules(SPORT_VOLLEY, [3, 7, 7, 7])[1], 0);
    Test.assertEqual(cleanRules(SPORT_VOLLEY, "x")[0], 5);
    return true;
}

function winGame(m as Match, side as Number) as Void {
    for (var i = 0; i < 4; i++) {
        m.point(side);
    }
}

function winRallySet(m as Match, side as Number, n as Number) as Void {
    for (var i = 0; i < n; i++) {
        m.point(side);
    }
}

(:test)
function timelineKeepsStateAndFindsBreaks(logger as Logger) as Boolean {
    var m = padel(null);
    // US serves game 1 and wins it; THEM serves game 2 and US wins it too (a break).
    for (var i = 0; i < 4; i++) {
        m.point(US);
    }
    m.point(THEM);
    for (var i = 0; i < 4; i++) {
        m.point(US);
    }
    var before = m.liveText();
    var tl = m.timeline();
    Test.assertEqual(tl.size(), 9);
    Test.assertEqual(m.liveText(), before);
    Test.assertEqual(m.ga, 2);
    Test.assertEqual(tl[3][1], EV_GAME);
    Test.assertEqual(tl[3][2], US);
    Test.assertEqual(tl[8][2], THEM);
    var br = breaks(tl);
    Test.assertEqual(br[0], 1);
    Test.assertEqual(br[1], 0);
    var runs = longestRuns(tl);
    Test.assertEqual(runs[0], 4);
    Test.assertEqual(runs[1], 1);
    return true;
}

function tennis(rules as Array<Number>?) as Match {
    return new Match(SPORT_TENNIS, rules, US);
}

function squash(rules as Array<Number>?) as Match {
    return new Match(SPORT_SQUASH, rules, US);
}

(:test)
function tennisDeuceAndAdvantage(logger as Logger) as Boolean {
    var m = tennis(null);
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "15");
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "30");
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "40");
    m.point(THEM);
    m.point(THEM);
    m.point(THEM);
    Test.assert(m.isDeuce());
    Test.assert(!m.isDecidingPoint());
    Test.assertEqual(m.point(THEM), EV_POINT);
    Test.assertEqual(m.pointLabel(THEM), "AD");
    Test.assertEqual(m.pointLabel(US), "40");
    Test.assertEqual(m.advantage(), THEM);
    m.point(US);
    Test.assert(m.isDeuce());
    m.point(US);
    Test.assertEqual(m.advantage(), US);
    Test.assertEqual(m.point(US), EV_GAME);
    Test.assertEqual(m.ga, 1);
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.liveText(), "1-0 · 0-0");
    return true;
}

// Tennis labels are always 0-15-30-40, even when the saved rules ask for padel labels.
(:test)
function tennisLabelsAlways15(logger as Logger) as Boolean {
    var m = tennis([DEUCE_ADV, 3, 1, 0]);
    Test.assertEqual(m.rules[3], 1);
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "15");
    m.point(US);
    m.point(US);
    m.point(THEM);
    Test.assertEqual(m.liveText(), "0-0 · 40-15");
    return true;
}

// No-ad: at 40-40 the next point wins the game.
(:test)
function tennisNoAd(logger as Logger) as Boolean {
    var m = tennis([DEUCE_GOLDEN, 3, 1, 1]);
    for (var i = 0; i < 3; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assert(m.isDecidingPoint());
    Test.assert(!m.isDeuce());
    Test.assertEqual(m.advantage(), -1);
    Test.assertEqual(m.peek(US), EV_GAME);
    Test.assertEqual(m.point(US), EV_GAME);
    Test.assertEqual(m.ga, 1);
    return true;
}

(:test)
function tennisTiebreak76(logger as Logger) as Boolean {
    var m = tennis(null);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
    Test.assert(m.isTiebreak());
    Test.assert(!m.isSuperTiebreak());
    Test.assertEqual(m.tiebreakTarget(), 7);
    for (var i = 0; i < 5; i++) {
        m.point(US);
        m.point(THEM);
    }
    m.point(THEM);
    Test.assertEqual(m.pointLabel(THEM), "6");
    Test.assertEqual(m.liveText(), "6-6 · 5-6");
    m.point(US);
    m.point(US);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assertEqual(m.scoreText(), "7-6");
    Test.assertEqual(m.sets[0][2], SET_TIEBREAK);
    Test.assert(m.changeEnds);
    return true;
}

(:test)
function tennisSuperTiebreakEndsMatch(logger as Logger) as Boolean {
    var m = tennis(null);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
    }
    for (var g = 0; g < 6; g++) {
        winGame(m, THEM);
    }
    Test.assert(m.isDecidingSet());
    Test.assert(m.isSuperTiebreak());
    Test.assertEqual(m.tiebreakTarget(), 10);
    for (var i = 0; i < 9; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assertEqual(m.liveText(), "6-0 0-6 · 9-9");
    Test.assertEqual(m.point(THEM), EV_POINT);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.scoreText(), "6-0 0-6 [12-10]");
    Test.assertEqual(m.over, 1);
    Test.assertEqual(m.serveSide(), "");
    return true;
}

(:test)
function tennisBestOfOne(logger as Logger) as Boolean {
    var m = tennis([DEUCE_ADV, 1, 1, 1]);
    for (var g = 0; g < 5; g++) {
        winGame(m, THEM);
    }
    Test.assert(!m.isSuperTiebreak());
    Test.assert(m.isDecidingSet());
    m.point(THEM);
    m.point(THEM);
    m.point(THEM);
    Test.assertEqual(m.peek(THEM), EV_MATCH);
    winGame(m, THEM);
    Test.assertEqual(m.over, 2);
    Test.assertEqual(m.scoreText(), "0-6");
    return true;
}

(:test)
function squashGameTo11(logger as Logger) as Boolean {
    var m = squash(null);
    Test.assertEqual(m.setsToWin(), 3);
    winRallySet(m, THEM, 5);
    winRallySet(m, US, 10);
    Test.assert(!m.interval);
    Test.assert(!m.changeEnds);
    Test.assertEqual(m.liveText(), "10-5");
    Test.assertEqual(m.peek(US), EV_SET);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assertEqual(m.scoreText(), "11-5");
    Test.assert(!m.changeEnds);
    Test.assert(!m.interval);
    Test.assertEqual(m.liveText(), "11-5 · 0-0");
    return true;
}

// 10-10: play on until 2 clear, with no cap.
(:test)
function squashWinByTwoNoCap(logger as Logger) as Boolean {
    var m = squash(null);
    for (var i = 0; i < 10; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assert(m.isDeuce());
    Test.assertEqual(m.point(US), EV_POINT);   // 11-10
    Test.assert(!m.isDeuce());
    m.point(THEM);                              // 11-11
    Test.assert(m.isDeuce());
    m.undo();
    Test.assertEqual(m.point(US), EV_SET);     // 12-10
    Test.assertEqual(m.scoreText(), "12-10");
    // Long deuce in game 2.
    for (var i = 0; i < 13; i++) {
        m.point(THEM);
        m.point(US);
    }
    Test.assert(m.isDeuce());
    Test.assertEqual(m.point(THEM), EV_POINT); // 13-14
    Test.assertEqual(m.point(THEM), EV_SET);   // 13-15
    Test.assertEqual(m.scoreText(), "12-10 13-15");
    // Other sports keep their meaning of deuce.
    Test.assert(!new Match(SPORT_BADMINTON, null, US).isDeuce());
    return true;
}

// The rally winner serves; the box is "P" when the serve comes over, then it changes on each point won.
(:test)
function squashServerAndSide(logger as Logger) as Boolean {
    var m = squash(null);
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.serveSide(), "P");
    m.point(US);
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.serveSide(), "L");
    m.point(US);
    Test.assertEqual(m.serveSide(), "R");
    m.point(US);
    Test.assertEqual(m.serveSide(), "L");
    m.point(THEM);
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.serveSide(), "P");
    m.point(THEM);
    Test.assertEqual(m.serveSide(), "L");
    // Undo and replay give the same side.
    Test.assert(m.undo());
    Test.assertEqual(m.serveSide(), "P");
    Test.assert(m.undo());
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.serveSide(), "L");
    var copy = squash(null);
    copy.loadLog(m.log());
    Test.assertEqual(copy.serveSide(), "L");
    // A server change by hand: the new server picks the box.
    Test.assert(m.swapServe());
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.serveSide(), "P");
    // peek does not change the side.
    m.peek(US);
    Test.assertEqual(m.serveSide(), "P");
    return true;
}

// The winner of a game serves first in the next game and picks the box.
(:test)
function squashNextGameServer(logger as Logger) as Boolean {
    var m = squash(null);
    winRallySet(m, THEM, 11);
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.serveSide(), "P");
    winRallySet(m, THEM, 4);
    winRallySet(m, US, 11);
    Test.assertEqual(m.scoreText(), "0-11 11-4");
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.serveSide(), "P");
    return true;
}

(:test)
function squashMatchLength(logger as Logger) as Boolean {
    var m = squash([11, 3, 0, 0]);
    Test.assertEqual(m.setsToWin(), 2);
    winRallySet(m, US, 11);
    winRallySet(m, THEM, 11);
    Test.assert(m.isDecidingSet());
    winRallySet(m, US, 10);
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.over, 1);
    Test.assert(!m.changeEnds);
    var five = squash(null);
    winRallySet(five, THEM, 11);
    winRallySet(five, US, 11);
    winRallySet(five, THEM, 11);
    winRallySet(five, US, 11);
    Test.assertEqual(five.over, 0);
    Test.assertEqual(five.setNumber(), 5);
    winRallySet(five, THEM, 11);
    Test.assertEqual(five.over, 2);
    Test.assertEqual(five.scoreText(), "0-11 11-0 0-11 11-0 0-11");
    Test.assertEqual(five.liveText(), "0-11 11-0 0-11 11-0 0-11");
    return true;
}

(:test)
function tennisAndSquashRulesAreCleaned(logger as Logger) as Boolean {
    var t = cleanRules(SPORT_TENNIS, [DEUCE_STAR, 3, 1, 1]);
    Test.assertEqual(t[0], DEUCE_ADV);
    t = cleanRules(SPORT_TENNIS, [DEUCE_GOLDEN, 1, 0, 0]);
    Test.assertEqual(t[0], DEUCE_GOLDEN);
    Test.assertEqual(t[1], 1);
    Test.assertEqual(t[2], 0);
    Test.assertEqual(t[3], 1);
    Test.assertEqual(cleanRules(SPORT_TENNIS, [0, 5, 1, 1])[1], 3);
    Test.assertEqual(cleanRules(SPORT_TENNIS, [0, 3, 2, 1])[2], 1);
    Test.assertEqual(cleanRules(SPORT_TENNIS, null)[0], DEUCE_ADV);
    var s = cleanRules(SPORT_SQUASH, [21, 3, 7, 7]);
    Test.assertEqual(s[0], 11);
    Test.assertEqual(s[1], 3);
    Test.assertEqual(s[2], 0);
    Test.assertEqual(cleanRules(SPORT_SQUASH, [11, 4, 0, 0])[1], 5);
    Test.assertEqual(cleanRules(SPORT_SQUASH, "x")[1], 5);
    return true;
}

// ---- tiebreak, undo and correction tests ----

// Tennis (or padel) to 6-6 in the first set. The first server of the match serves the tiebreak.
function toTiebreak(m as Match) as Void {
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
}

// Server of tiebreak point n (0 = first point) when tbFirst serves the first point.
function tiebreakServer(tbFirst as Number, n as Number) as Number {
    return ((n + 1) / 2) % 2 == 0 ? tbFirst : 1 - tbFirst;
}

(:test)
function tennisTiebreakRotation(logger as Logger) as Boolean {
    var m = tennis(null);
    toTiebreak(m);
    Test.assert(m.isTiebreak());
    Test.assert(!m.isSuperTiebreak());
    Test.assertEqual(m.serve, US);
    // 6-6 in the tiebreak, then US wins 8-6.
    var seq = [US, THEM, THEM, US, US, THEM, US, THEM, THEM, US, US, THEM, US, US];
    for (var n = 0; n < seq.size(); n++) {
        Test.assertEqual(m.serve, tiebreakServer(US, n));
        Test.assertEqual(m.serveSide(), n % 2 == 0 ? "R" : "L");
        var ev = m.point(seq[n]);
        if (n < seq.size() - 1) {
            Test.assertEqual(ev, EV_POINT);
            Test.assertEqual(m.changeEnds, (n + 1) % 6 == 0);
        } else {
            Test.assertEqual(ev, EV_SET);
        }
    }
    Test.assertEqual(m.scoreText(), "7-6");
    Test.assertEqual(m.sets[0][2], SET_TIEBREAK);
    // The team that received first in the tiebreak serves the next set.
    Test.assertEqual(m.serve, THEM);
    Test.assert(!m.isTiebreak());
    return true;
}

(:test)
function tennisSuperTiebreakServerAndEnds(logger as Logger) as Boolean {
    var m = tennis(null);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
    }
    for (var g = 0; g < 6; g++) {
        winGame(m, THEM);
    }
    Test.assert(m.isSuperTiebreak());
    var tbFirst = m.serve;
    for (var n = 0; n < 18; n++) {
        Test.assertEqual(m.serve, tiebreakServer(tbFirst, n));
        m.point(n % 2 == 0 ? US : THEM);
        Test.assertEqual(m.changeEnds, (n + 1) % 6 == 0);
    }
    Test.assertEqual(m.pointLabel(US), "9");
    Test.assertEqual(m.point(THEM), EV_POINT);
    Test.assertEqual(m.point(THEM), EV_MATCH);
    Test.assertEqual(m.scoreText(), "6-0 0-6 [9-11]");
    Test.assertEqual(m.over, 2);
    return true;
}

(:test)
function tennisUndoAtTiebreakStart(logger as Logger) as Boolean {
    var m = tennis(null);
    toTiebreak(m);
    var live = m.liveText();
    m.point(US);
    Test.assert(m.undo());
    Test.assertEqual(m.liveText(), live);
    Test.assert(m.isTiebreak());
    Test.assertEqual(m.serve, US);
    // One more undo goes back into game 12 (THEM served it) at 0-40.
    Test.assert(m.undo());
    Test.assert(!m.isTiebreak());
    Test.assertEqual(m.ga, 6);
    Test.assertEqual(m.gb, 5);
    Test.assertEqual(m.pointLabel(THEM), "40");
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.point(THEM), EV_GAME);
    Test.assert(m.isTiebreak());
    Test.assertEqual(m.serve, US);
    return true;
}

(:test)
function tennisUndoAtSetAndMatchEnd(logger as Logger) as Boolean {
    var m = tennis(null);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
    }
    Test.assertEqual(m.sa, 1);
    Test.assert(m.undo());
    Test.assertEqual(m.sa, 0);
    Test.assertEqual(m.sets.size(), 0);
    Test.assertEqual(m.ga, 5);
    Test.assertEqual(m.pointLabel(US), "40");
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.peek(US), EV_SET);
    Test.assertEqual(m.point(US), EV_SET);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
    }
    Test.assertEqual(m.over, 1);
    Test.assert(!m.canRemove(US));
    Test.assert(m.undo());
    Test.assertEqual(m.over, 0);
    Test.assertEqual(m.sa, 1);
    Test.assertEqual(m.ga, 5);
    Test.assert(m.canRemove(US));
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.scoreText(), "6-0 6-0");
    return true;
}

(:test)
function squashUndoAtSetAndMatchEnd(logger as Logger) as Boolean {
    var m = squash(null);
    winRallySet(m, US, 10);
    var side = m.serveSide();
    m.point(US);
    Test.assertEqual(m.sa, 1);
    Test.assert(m.undo());
    Test.assertEqual(m.sa, 0);
    Test.assertEqual(m.a, 10);
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.serveSide(), side);
    Test.assertEqual(m.point(US), EV_SET);
    winRallySet(m, US, 11);
    winRallySet(m, US, 11);
    Test.assertEqual(m.over, 1);
    Test.assert(m.undo());
    Test.assertEqual(m.over, 0);
    Test.assertEqual(m.sa, 2);
    Test.assertEqual(m.a, 10);
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.scoreText(), "11-0 11-0 11-0");
    return true;
}

(:test)
function removeLastInTiebreak(logger as Logger) as Boolean {
    var m = tennis(null);
    toTiebreak(m);
    m.point(US);
    m.point(THEM);
    m.point(US);
    Test.assert(m.removeLast(THEM));
    Test.assertEqual(m.a, 2);
    Test.assertEqual(m.b, 0);
    Test.assertEqual(m.serve, tiebreakServer(US, 2));
    // THEM won points in game 12, but those are before the tiebreak: they stay.
    Test.assert(!m.canRemove(THEM));
    Test.assert(m.removeLast(US));
    Test.assert(m.removeLast(US));
    Test.assert(!m.canRemove(US));
    Test.assert(m.isTiebreak());
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.ga, 6);
    Test.assertEqual(m.gb, 6);
    return true;
}

(:test)
function removeLastSquashAtTenAll(logger as Logger) as Boolean {
    var m = squash(null);
    for (var i = 0; i < 10; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assert(m.isDeuce());
    Test.assert(m.removeLast(US));
    Test.assertEqual(m.a, 9);
    Test.assertEqual(m.b, 10);
    Test.assert(!m.isDeuce());
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.peek(THEM), EV_SET);
    Test.assertEqual(m.point(US), EV_POINT);
    Test.assert(m.isDeuce());
    Test.assertEqual(m.point(US), EV_POINT);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assertEqual(m.scoreText(), "12-10");
    return true;
}

(:test)
function swapServeAtTiebreakStart(logger as Logger) as Boolean {
    var m = tennis(null);
    toTiebreak(m);
    Test.assert(m.swapServe());
    Test.assertEqual(m.serve, THEM);
    for (var n = 0; n < 7; n++) {
        Test.assertEqual(m.serve, tiebreakServer(THEM, n));
        m.point(US);
    }
    Test.assertEqual(m.sa, 1);
    // THEM served first in the tiebreak, so US serves the next set.
    Test.assertEqual(m.serve, US);
    return true;
}

(:test)
function swapServeInsideTiebreak(logger as Logger) as Boolean {
    var m = tennis(null);
    toTiebreak(m);
    m.point(US);
    m.point(THEM);
    // At 1-1 the app shows THEM serving; the players say US serves: so THEM served the first point.
    Test.assertEqual(m.serve, THEM);
    Test.assert(m.swapServe());
    Test.assertEqual(m.serve, US);
    m.point(US);
    Test.assertEqual(m.serve, THEM);
    for (var i = 0; i < 5; i++) {
        m.point(US);
    }
    Test.assertEqual(m.scoreText(), "7-6");
    Test.assertEqual(m.serve, US);
    // Undo of the last point and the replay keep the same order.
    Test.assert(m.undo());
    Test.assertEqual(m.serve, tiebreakServer(THEM, 7));
    m.point(US);
    Test.assertEqual(m.serve, US);
    return true;
}

(:test)
function tiebreakIsNotABreak(logger as Logger) as Boolean {
    var m = tennis(null);
    toTiebreak(m);
    // US serves first; THEM wins the tiebreak 7-1 on point 8, which US serves.
    m.point(US);
    for (var i = 0; i < 7; i++) {
        m.point(THEM);
    }
    var tl = m.timeline();
    var last = tl[tl.size() - 1];
    Test.assertEqual(last[1], EV_SET);
    Test.assertEqual(last[2], US);
    Test.assertEqual(last[3], 1);
    Test.assertEqual(tl[0][3], 0);
    var br = breaks(tl);
    Test.assertEqual(br[0], 0);
    Test.assertEqual(br[1], 0);
    return true;
}

(:test)
function fullLogTimelineAndUndo(logger as Logger) as Boolean {
    // Padel with advantage: US, THEM, US, THEM ... is deuce forever, so the log fills up.
    var m = padel(null);
    var log = [] as Array<Number>;
    for (var i = 0; i < 1500; i++) {
        log.add(i % 2 == 0 ? US : THEM);
    }
    m.loadLog(log);
    Test.assert(m.isFull());
    Test.assertEqual(m.point(US), 0);
    var live = m.liveText();
    var tl = m.timeline();
    Test.assertEqual(tl.size(), 1500);
    Test.assertEqual(m.liveText(), live);
    Test.assert(m.undo());
    Test.assert(!m.isFull());
    Test.assertEqual(m.advantage(), US);
    Test.assert(m.removeLast(US));
    Test.assert(m.isDeuce());
    Test.assertEqual(m.timeline().size(), 1498);

    // A tennis log with many games: same state after timeline().
    var t = tennis(null);
    for (var i = 0; i < 1500 && t.over == 0; i++) {
        t.point(i % 9 < 5 ? US : THEM);
    }
    var tlive = t.liveText();
    var ts = t.serve;
    var tgs = t.log().size();
    var ttl = t.timeline();
    Test.assertEqual(t.liveText(), tlive);
    Test.assertEqual(t.serve, ts);
    Test.assertEqual(ttl.size(), tgs);
    return true;
}

(:test)
function timelineKeepsFlags(logger as Logger) as Boolean {
    var m = padel(null);
    winGame(m, US);
    Test.assert(m.changeEnds);
    m.timeline();
    Test.assert(m.changeEnds);
    var b = new Match(SPORT_BADMINTON, null, US);
    winRallySet(b, US, 11);
    Test.assert(b.interval);
    b.timeline();
    Test.assert(b.interval);
    return true;
}

(:test)
function savedSessionOldFormats(logger as Logger) as Boolean {
    // No "v", "first", "rules" or "res": the first saves had only sport and log.
    Application.Storage.setValue(KEY_LIVE, {"sport" => SPORT_PADEL, "log" => [US, THEM]});
    var s = savedSession();
    Test.assert(s != null);
    var arr = s as Array;
    Test.assertEqual(arr[0], SPORT_PADEL);
    Test.assertEqual((arr[1] as Array)[1], 3);
    Test.assertEqual(arr[2], US);
    Test.assertEqual((arr[3] as Array).size(), 2);
    Test.assertEqual((arr[4] as Array).size(), 0);
    // Bad rules and a first server: rules are cleaned, the server is kept.
    Application.Storage.setValue(KEY_LIVE, {"sport" => SPORT_SQUASH, "log" => [US], "first" => THEM, "rules" => "x"});
    arr = savedSession() as Array;
    Test.assertEqual(arr[2], THEM);
    Test.assertEqual((arr[1] as Array)[0], 11);
    // Only results, no points yet: still a session.
    Application.Storage.setValue(KEY_LIVE, {"sport" => SPORT_TENNIS, "log" => [], "res" => [[1, "6-0", 0, 0, 0, 0]]});
    Test.assert(savedSession() != null);
    // Nothing to restore, an unknown sport, no log, or not a dictionary: null.
    Application.Storage.setValue(KEY_LIVE, {"sport" => SPORT_TENNIS, "log" => []});
    Test.assert(savedSession() == null);
    Application.Storage.setValue(KEY_LIVE, {"sport" => SPORT_COUNT, "log" => [US]});
    Test.assert(savedSession() == null);
    Application.Storage.setValue(KEY_LIVE, {"sport" => SPORT_PADEL});
    Test.assert(savedSession() == null);
    Application.Storage.setValue(KEY_LIVE, [SPORT_PADEL, [US]]);
    Test.assert(savedSession() == null);
    Application.Storage.deleteValue(KEY_LIVE);
    Test.assert(savedSession() == null);
    return true;
}

// Banner text for a game with the given log. The game is discarded after.
function bannerText(sport as Number, rules as Array<Number>?, log as Array<Number>) as String? {
    var g = new Game(sport, rules, US, log, null);
    var bn = g.banner();
    g.discard();
    return bn == null ? null : (bn as Array)[0] as String;
}

(:test)
function bannerNoAdStarAndWinBy2(logger as Logger) as Boolean {
    var deuce = [US, THEM, US, THEM, US, THEM];
    Test.assertEqual(bannerText(SPORT_TENNIS, [DEUCE_GOLDEN, 3, 1, 1], deuce), str(Rez.Strings.NoAdPoint));
    Test.assertEqual(bannerText(SPORT_PADEL, [DEUCE_GOLDEN, 3, 0, 0], deuce), str(Rez.Strings.GoldenPoint));
    // Star point: advantage play for two deuces, the third deuce decides.
    Test.assertEqual(bannerText(SPORT_PADEL, [DEUCE_STAR, 3, 0, 0], deuce), str(Rez.Strings.DeuceHint));
    var third = [US, THEM, US, THEM, US, THEM, US, THEM, US, THEM];
    Test.assertEqual(bannerText(SPORT_PADEL, [DEUCE_STAR, 3, 0, 0], third), str(Rez.Strings.StarPoint));
    var ten = [] as Array<Number>;
    for (var i = 0; i < 10; i++) {
        ten.add(US);
        ten.add(THEM);
    }
    Test.assertEqual(bannerText(SPORT_SQUASH, null, ten), str(Rez.Strings.WinBy2));
    return true;
}

// Each pair is [US, THEM], n times.
function pairs(m as Match, n as Number) as Void {
    for (var i = 0; i < n; i++) {
        m.point(US);
        m.point(THEM);
    }
}

// Padel or tennis to 6-4 for US in the first set (games US, THEM, ... then US, US).
function toSixFour(m as Match) as Void {
    for (var g = 0; g < 4; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
    winGame(m, US);
    winGame(m, US);
}

(:test)
function padelDefaultLabels15(logger as Logger) as Boolean {
    Test.assertEqual(defaultRules(SPORT_PADEL)[3], 1);
    var m = new Match(SPORT_PADEL, null, US);
    m.point(US);
    Test.assertEqual(m.pointLabel(US), "15");
    // A saved 0-5-3-4 choice stays.
    Test.assertEqual(cleanRules(SPORT_PADEL, [DEUCE_ADV, 3, 0, 0])[3], 0);
    return true;
}

(:test)
function padelSevenFiveNoTiebreak(logger as Logger) as Boolean {
    var m = padel(null);
    for (var g = 0; g < 5; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
    winGame(m, US);
    Test.assertEqual(m.ga, 6);
    Test.assertEqual(m.gb, 5);
    Test.assert(!m.isTiebreak());
    Test.assertEqual(m.sets.size(), 0);
    m.point(US);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assertEqual(m.sets[0][0], 7);
    Test.assertEqual(m.sets[0][1], 5);
    Test.assertEqual(m.sets[0][2], SET_NORMAL);
    return true;
}

(:test)
function goldenPointNotInTiebreak(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 0, 0]);
    toTiebreak(m);
    Test.assert(m.isTiebreak());
    pairs(m, 3);
    Test.assert(!m.isDecidingPoint());
    Test.assert(!m.isDeuce());
    Test.assert(!m.serveSide().equals(""));
    Test.assertEqual(m.point(US), EV_POINT);
    return true;
}

(:test)
function starPointResetsNextGame(logger as Logger) as Boolean {
    var m = padel([DEUCE_STAR, 3, 0, 0]);
    pairs(m, 5);
    Test.assert(m.isDecidingPoint());
    Test.assertEqual(m.point(US), EV_GAME);
    // Next game: the first deuce is advantage play again.
    pairs(m, 3);
    Test.assert(m.isDeuce());
    Test.assert(!m.isDecidingPoint());
    return true;
}

(:test)
function starPointAdvantageWinsBeforeThirdDeuce(logger as Logger) as Boolean {
    var m = padel([DEUCE_STAR, 3, 0, 0]);
    pairs(m, 3);
    Test.assert(m.isDeuce());
    Test.assertEqual(m.point(US), EV_POINT);
    Test.assertEqual(m.advantage(), US);
    Test.assertEqual(m.point(US), EV_GAME);
    Test.assertEqual(m.ga, 1);
    return true;
}

(:test)
function changeEndsAfterFirstGameOfNextSet(logger as Logger) as Boolean {
    var m = padel(null);
    toSixFour(m);
    Test.assertEqual(m.sets.size(), 1);
    // 10 games: an even total, no change of ends at the set end.
    Test.assert(!m.changeEnds);
    winGame(m, THEM);
    Test.assertEqual(m.ga + m.gb, 1);
    Test.assert(m.changeEnds);
    return true;
}

(:test)
function serveContinuesAcrossNormalSet(logger as Logger) as Boolean {
    var m = padel(null);
    for (var g = 0; g < 4; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
    winGame(m, US);
    // Game 10 is served by THEM (US served game 1), so US serves game 1 of set 2.
    Test.assertEqual(m.serve, THEM);
    winGame(m, US);
    Test.assertEqual(m.sets.size(), 1);
    Test.assertEqual(m.serve, US);
    return true;
}

(:test)
function serveSideAtDecidingPoint(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 0, 0]);
    pairs(m, 3);
    Test.assertEqual(m.serveSide(), "");
    var t = tennis([DEUCE_GOLDEN, 3, 1, 1]);
    pairs(t, 3);
    Test.assertEqual(t.serveSide(), "");
    var adv = padel(null);
    pairs(adv, 3);
    Test.assertEqual(adv.serveSide(), "R");
    var star = padel([DEUCE_STAR, 3, 0, 0]);
    pairs(star, 3);
    Test.assertEqual(star.serveSide(), "R");
    pairs(star, 2);
    Test.assert(star.isDecidingPoint());
    Test.assertEqual(star.serveSide(), "");
    return true;
}

(:test)
function badmintonDecidingGameEndsAt11(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, null, US);
    // Game 1: interval at 11, no change of ends.
    winRallySet(m, US, 10);
    m.point(US);
    Test.assert(m.interval);
    Test.assert(!m.changeEnds);
    winRallySet(m, US, 10);
    winRallySet(m, THEM, 21);
    Test.assert(m.isDecidingSet());
    winRallySet(m, US, 10);
    Test.assert(!m.interval);
    Test.assertEqual(m.point(US), EV_POINT);
    Test.assert(m.interval);
    Test.assert(m.changeEnds);
    return true;
}

(:test)
function badmintonOneGameEndsAt11(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, [21, 1, 0, 0], US);
    winRallySet(m, THEM, 11);
    Test.assert(m.interval);
    Test.assert(m.changeEnds);
    return true;
}

(:test)
function badmintonNextGameServerIsWinner(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, null, US);
    winRallySet(m, THEM, 21);
    Test.assertEqual(m.sb, 1);
    Test.assertEqual(m.serve, THEM);
    pairs(m, 20);
    winRallySet(m, US, 2);
    Test.assertEqual(m.sa, 1);
    Test.assertEqual(m.serve, US);
    return true;
}

(:test)
function badmintonElevenCapFifteen(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, [11, 3, 0, 0], US);
    pairs(m, 10);
    Test.assertEqual(m.point(US), EV_POINT);
    m.point(THEM);
    pairs(m, 3);
    Test.assertEqual(m.a, 14);
    Test.assertEqual(m.b, 14);
    Test.assertEqual(m.point(THEM), EV_SET);
    Test.assertEqual(m.sets[0][0], 14);
    Test.assertEqual(m.sets[0][1], 15);
    return true;
}

(:test)
function squashNoChangeEndsAfterGame(logger as Logger) as Boolean {
    var m = squash(null);
    winRallySet(m, US, 10);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assert(!m.changeEnds);
    Test.assert(!m.interval);
    return true;
}

(:test)
function squashUndoRestoresRunAndSide(logger as Logger) as Boolean {
    var m = squash(null);
    Test.assertEqual(m.serveSide(), "P");
    m.point(US);
    Test.assertEqual(m.serveSide(), "L");
    m.point(US);
    Test.assertEqual(m.serveSide(), "R");
    m.undo();
    Test.assertEqual(m.serveSide(), "L");
    m.undo();
    Test.assertEqual(m.serveSide(), "P");
    Test.assertEqual(m.serve, US);
    return true;
}

(:test)
function undoAtGameEndRestoresServerAndScore(logger as Logger) as Boolean {
    var m = padel(null);
    m.point(US);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.point(US), EV_GAME);
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.ga, 1);
    Test.assert(m.undo());
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.ga, 0);
    Test.assertEqual(m.a, 3);
    Test.assertEqual(m.b, 0);
    Test.assertEqual(m.winners.size(), 0);
    return true;
}

(:test)
function peekIsPure(logger as Logger) as Boolean {
    var m = padel(null);
    m.point(US);
    m.point(US);
    m.point(US);
    var text = m.liveText();
    var rev = m.rev;
    Test.assertEqual(m.peek(US), EV_GAME);
    Test.assertEqual(m.peek(THEM), EV_POINT);
    Test.assertEqual(m.liveText(), text);
    Test.assertEqual(m.rev, rev);
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.wa, 3);
    Test.assertEqual(m.winners.size(), 0);
    // A new point makes a new answer.
    m.point(US);
    Test.assertEqual(m.peek(US), EV_POINT);
    return true;
}

(:test)
function swapServeAfterMatchOver(logger as Logger) as Boolean {
    var m = padel([DEUCE_ADV, 1, 0, 0]);
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
    }
    Test.assertEqual(m.over, 1);
    var n = m.log().size();
    Test.assert(!m.swapServe());
    Test.assertEqual(m.log().size(), n);
    Test.assertEqual(m.lastEntry(), US);
    return true;
}

(:test)
function volleyThreeSetDecider(logger as Logger) as Boolean {
    var m = new Match(SPORT_VOLLEY, [3, 0, 0, 0], US);
    winRallySet(m, US, 25);
    winRallySet(m, THEM, 25);
    Test.assert(m.isDecidingSet());
    winRallySet(m, US, 7);
    Test.assert(!m.changeEnds);
    m.point(US);
    Test.assert(m.changeEnds);
    winRallySet(m, US, 6);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(m.sets[2][0], 15);
    return true;
}

(:test)
function fitScoreTextLiveMatch(logger as Logger) as Boolean {
    var g = new Game(SPORT_PADEL, [DEUCE_ADV, 3, 0, 1], US, null, null);
    Test.assertEqual(g.fitScoreText(), "0-0");
    for (var i = 0; i < 5; i++) {
        g.point(US);
    }
    // Mid-set: the games and points of the running match, not only its finished sets.
    Test.assertEqual(g.fitScoreText(), "0-0 | 1-0 · 15-0");
    g.discard();
    return true;
}

(:test)
function undoAfterRemoveRestoresPoint(logger as Logger) as Boolean {
    var m = padel(null);
    m.point(US);
    m.point(THEM);
    m.point(US);
    Test.assert(m.removeLast(THEM));
    Test.assertEqual(m.b, 0);
    Test.assertEqual(m.undoRestores(), THEM);
    Test.assert(m.undo());
    Test.assertEqual(m.a, 2);
    Test.assertEqual(m.b, 1);
    Test.assertEqual(m.log().size(), 3);
    Test.assertEqual(m.undoRestores(), -1);
    // The next undo removes the last entry as usual.
    m.undo();
    Test.assertEqual(m.a, 1);
    // A new point after the removal: undo removes that point, the removed one stays out.
    Test.assert(m.removeLast(THEM));
    m.point(US);
    Test.assertEqual(m.undoRestores(), -1);
    m.undo();
    Test.assertEqual(m.a, 1);
    Test.assertEqual(m.b, 0);
    // The only point removed: undo can still bring it back.
    var one = padel(null);
    one.point(US);
    one.removeLast(US);
    Test.assert(one.canUndo());
    Test.assert(one.undo());
    Test.assertEqual(one.a, 1);
    return true;
}

(:test)
function closedGameIgnoresInput(logger as Logger) as Boolean {
    var g = new Game(SPORT_SQUASH, null, US, null, null);
    Test.assertEqual(g.point(US), EV_POINT);
    g.discard();
    Test.assertEqual(g.point(US), 0);
    Test.assert(!g.undo());
    Test.assert(!g.swapServe());
    Test.assertEqual(g.match.wa, 1);
    return true;
}

// A game whose recording the system can stop, without Rally asking for it.
(:test)
class LockedGame extends Game {
    function initialize() {
        Game.initialize(SPORT_PADEL, null, US, null, null);
    }
    function stopLikeSystem() as Void {
        (_session as ActivityRecording.Session).stop();
    }
}

(:test)
function menuKeepsRecording(logger as Logger) as Boolean {
    var g = new LockedGame();
    Test.assertEqual(g.recordingOk, g.isRecording());
    if (!g.isRecording()) {
        // The simulator can refuse a start right after another test closed its recording. "make stress" tests the repair.
        g.discard();
        return true;
    }
    g.pause();
    // The menu never leaves a stopped recording behind: the watch can freeze then.
    Test.assert(g.isRecording());
    g.resume();
    Test.assert(g.isRecording());
    Test.assert(g.recordingOk);
    // The system stops a running recording (lock screen): the check says it, but does not start it.
    g.checkRecording(System.getTimer());
    g.stopLikeSystem();
    g.checkRecording(System.getTimer() + 60000);
    Test.assert(!g.isRecording());
    Test.assert(!g.recordingOk);
    g.resume();
    Test.assert(g.isRecording());
    Test.assert(g.recordingOk);
    g.discard();
    // After Discard nothing starts again.
    g.resume();
    g.checkRecording(System.getTimer() + 60000);
    Test.assert(!g.isRecording());
    return true;
}

(:test)
function changeIsWrittenInTime(logger as Logger) as Boolean {
    var g = new Game(SPORT_PADEL, null, US, null, null);
    var now = System.getTimer();
    Test.assert(!g.flushDue(now + 60000));
    g.point(US);
    Test.assert(!g.flushDue(System.getTimer()));
    Test.assert(g.flushDue(System.getTimer() + FLUSH_MAX_MS + 1));
    g.flush();
    Test.assert(!g.flushDue(System.getTimer() + 60000));
    var v = Application.Storage.getValue(KEY_LIVE) as Dictionary;
    Test.assertEqual((v.get("log") as Array).size(), 1);
    g.discard();
    return true;
}

(:test)
function matchClockPausesAndIsSaved(logger as Logger) as Boolean {
    Test.assert(haptics() == haptics());
    var g = new Game(SPORT_PADEL, null, US, [US], []);
    g.pause();
    var t = g.matchMs();
    g.point(THEM);
    g.point(THEM);
    Test.assertEqual(g.matchMs(), t);
    // Points while the clock stands still: no time between them, so no average.
    Test.assertEqual(g.avgPointSec(), -1);
    g.setMatchMs(5000);
    Test.assertEqual(g.matchMs(), 5000);
    g.flush();
    var v = Application.Storage.getValue(KEY_LIVE) as Dictionary;
    Test.assertEqual(v.get("mt"), 5000);
    Test.assert(v.get("at") instanceof Number);
    // Continue: the clock goes on from the saved value. A new match starts it at 0.
    g.discardRecording();
    var g2 = new Game(SPORT_PADEL, null, US, v.get("log") as Array, []);
    Test.assert(g2.matchMs() >= 5000);
    g2.newMatch(defaultRules(SPORT_PADEL), US);
    Test.assert(g2.matchMs() < 5000);
    g2.discard();
    return true;
}

// ---- recording: rest time, recording off, closed by the system ----

(:test)
class RestGame extends Game {
    function initialize(log as Array?, res as Array?) {
        Game.initialize(SPORT_PADEL, null, US, log, res);
    }
    function waits() as Boolean {
        return _startAt != null;
    }
    function hasSession() as Boolean {
        return _session != null;
    }
}

(:debug)
function savedFit() as Array {
    return (Application.Storage.getValue(KEY_LIVE) as Dictionary).get("fit") as Array;
}

// Other tests must not see the storage keys of these tests.
(:debug)
function cleanKeys() as Void {
    Application.Storage.deleteValue(KEY_REC_END);
    Application.Storage.deleteValue("record");
    Application.Storage.deleteValue("sysEnd");
    Application.Storage.deleteValue(KEY_LIVE);
}

(:test)
function continueSoonAfterCloseRests(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    g.point(US);
    g.saveIfRecording();
    // Continue at once, and the system closes the app again during the rest: nothing to save, the score stays.
    var s = savedSession() as Array;
    var g2 = new RestGame(s[3] as Array, s[4] as Array);
    Test.assert(g2.waits());
    Test.assert(!g2.hasSession());
    Test.assert(g2.recordingOk);
    g2.point(THEM);
    g2.saveIfRecording();
    s = savedSession() as Array;
    Test.assertEqual((s[3] as Array).size(), 2);
    // Save during the rest: the second point is in no activity yet, so the match must stay.
    var g3 = new RestGame(s[3] as Array, s[4] as Array);
    Test.assert(g3.waits());
    Test.assert(!g3.save());
    Test.assert(savedSession() != null);
    g3.discard();
    cleanKeys();
    return true;
}

(:test)
function restIsKeptAndThenStarts(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    g.point(US);
    g.saveIfRecording();
    var s = savedSession() as Array;
    var t0 = System.getTimer();
    var g2 = new RestGame(s[3] as Array, s[4] as Array);
    g2.checkRecording(t0 + REC_REST_MS - 1);
    Test.assert(g2.waits());
    // Opening and closing the menu does not end the rest.
    g2.pause();
    g2.checkRecording(System.getTimer() + REC_REST_MS + 1000);
    g2.resume();
    Test.assert(g2.waits());
    Test.assert(!g2.hasSession());
    Test.assert(g2.recordingOk);
    g2.checkRecording(System.getTimer() + REC_REST_MS + 1000);
    Test.assert(!g2.waits());
    // The simulator can refuse the start: then the game must say it.
    Test.assertEqual(g2.recordingOk, g2.isRecording());
    g2.discard();
    // An old save needs no rest.
    Application.Storage.setValue(KEY_LIVE, { "at" => Time.now().value() - 60 });
    var g3 = new RestGame(null, null);
    Test.assert(!g3.waits());
    g3.discard();
    cleanKeys();
    return true;
}

(:test)
function recordingOffMakesNoSession(logger as Logger) as Boolean {
    cleanKeys();
    setRecordEnabled(false);
    var g = new RestGame(null, null);
    Test.assert(!g.recordOn);
    g.point(US);
    g.pause();
    g.resume();
    g.checkRecording(System.getTimer() + 60000);
    Test.assert(!g.hasSession());
    Test.assert(!g.waits());
    Test.assert(g.recordingOk);
    // These points never count in a later recording.
    g.flush();
    Test.assertEqual(savedFit()[2], 1);
    // The time of all matches counts in the summary.
    g.setMatchMs(60000);
    g.newMatch(defaultRules(SPORT_PADEL), US);
    g.point(THEM);
    g.setMatchMs(30000);
    Test.assert(g.save());
    Test.assert(savedSession() == null);
    var sum = g.summary as Array;
    Test.assertEqual(sum[0], 2);
    Test.assert((sum[3] as Number) >= 90000);
    Test.assert(sum[4] == null);
    Test.assert(sum[5] == null);
    cleanKeys();
    return true;
}

(:test)
function recordingOnAfterOffCountsNewPoints(logger as Logger) as Boolean {
    cleanKeys();
    setRecordEnabled(false);
    var g = new RestGame(null, null);
    g.point(US);
    g.point(US);
    g.saveIfRecording();
    setRecordEnabled(true);
    var s = savedSession() as Array;
    var g2 = new RestGame(s[3] as Array, s[4] as Array);
    g2.point(THEM);
    g2.flush();
    // The two old points are the base; the new one is not in it.
    Test.assertEqual(savedFit()[2], 2);
    Test.assertEqual(savedFit()[3], 0);
    Test.assertEqual(g2.match.wb, 1);
    g2.discard();
    cleanKeys();
    return true;
}

(:test)
function systemClosedFlagIsSetOnce(logger as Logger) as Boolean {
    cleanKeys();
    var g = new RestGame(null, null);
    g.point(US);
    // Without a session (the simulator refused it) there is nothing to tell.
    var had = g.hasSession();
    g.saveIfRecording();
    Test.assertEqual(takeSystemClosed(), had);
    Test.assert(!takeSystemClosed());
    cleanKeys();
    setRecordEnabled(false);
    g = new RestGame(null, null);
    g.point(US);
    g.saveIfRecording();
    Test.assert(!takeSystemClosed());
    g.discard();
    cleanKeys();
    return true;
}

// Save during the rest time keeps the match when it has new points, and works after the rest.
(:test)
function saveInRestTimeLosesNothing(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    g.point(US);
    g.saveIfRecording();
    takeSystemClosed();
    var s = savedSession() as Array;
    var g2 = new Game(s[0] as Number, s[1] as Array<Number>, s[2] as Number, s[3] as Array, s[4] as Array);
    g2.point(US);
    Test.assert(!g2.save());
    Test.assert(savedSession() != null);
    Test.assertEqual(g2.match.wa, 2);
    g2.discard();
    return true;
}

// The next recording rests also after Save, when the session is no longer in storage.
(:test)
function restAlsoAfterSave(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    g.point(US);
    g.save();
    g.appEnds();
    var g2 = new Game(SPORT_PADEL, null, US, null, null);
    var waits = !g2.isRecording() && g2.recordingOk;
    g2.discard();
    cleanKeys();
    Test.assert(waits);
    return true;
}
