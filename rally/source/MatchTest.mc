import Toybox.Lang;
import Toybox.Test;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.System;
import Toybox.Time;

// Padel with the 0-5-3-4 labels when rules is null (the default is 0-15-30-40): the older tests use them.
(:debug)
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

// "– point" only works inside the current game: an older game is never taken back.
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

(:debug)
function winGame(m as Match, side as Number) as Void {
    for (var i = 0; i < 4; i++) {
        m.point(side);
    }
}

(:debug)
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

(:debug)
function tennis(rules as Array<Number>?) as Match {
    return new Match(SPORT_TENNIS, rules, US);
}

(:debug)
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
(:debug)
function toTiebreak(m as Match) as Void {
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
}

// Server of tiebreak point n (0 = first point) when tbFirst serves the first point.
(:debug)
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
(:debug)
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
    Test.assertEqual(bannerText(SPORT_PADEL, [DEUCE_STAR, 3, 0, 0], deuce), Lang.format(str(Rez.Strings.DeuceHint), [1]));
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
(:debug)
function pairs(m as Match, n as Number) as Void {
    for (var i = 0; i < n; i++) {
        m.point(US);
        m.point(THEM);
    }
}

// Padel or tennis to 6-4 for US in the first set (games US, THEM, ... then US, US).
(:debug)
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
    Application.Storage.deleteValue(KEY_PAST);
    Application.Storage.deleteValue(KEY_HIST);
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

// ---- open match, a set closed by hand, silver point ----

// n games for side, 4 points each (no deuce).
(:debug)
function winGames(m as Match, side as Number, n as Number) as Void {
    for (var i = 0; i < n * 4; i++) {
        m.point(side);
    }
}

(:test)
function openMatchNeverEnds(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    Test.assert(m.isOpen());
    Test.assertEqual(m.result(), 0);
    for (var i = 0; i < 4; i++) {
        winGames(m, US, 6);
    }
    Test.assertEqual(m.sa, 4);
    Test.assertEqual(m.over, 0);
    Test.assertEqual(m.result(), 1);
    Test.assertEqual(m.setNumber(), 5);
    winGames(m, US, 5);
    // Set point, but never match point.
    m.point(US);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.peek(US), EV_SET);
    Test.assertEqual(m.finalText(), "… 6-0 6-0 6-0 5-0*");
    Test.assertEqual(m.lastSets(2), "… 6-0 6-0");
    return true;
}

(:test)
function endSetGivesItToTheLeader(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    Test.assert(!m.canEndSet());
    Test.assertEqual(m.endSet(), 0);
    winGames(m, US, 2);
    winGames(m, THEM, 1);
    m.point(THEM);
    var serve = m.serve;
    Test.assertEqual(m.endSet(), EV_SET);
    Test.assertEqual(m.sa, 1);
    Test.assertEqual(m.sb, 0);
    Test.assertEqual(m.scoreText(), "2-1*");
    Test.assertEqual(m.a + m.b + m.ga + m.gb, 0);
    // The game that was not finished does not count: the same team serves. Game 3 already asked to change ends.
    Test.assertEqual(m.serve, serve);
    Test.assert(!m.changeEnds);
    Test.assert(!m.canEndSet());
    return true;
}

(:test)
function endSetEqualGamesIsADraw(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    winGames(m, US, 1);
    winGames(m, THEM, 1);
    Test.assertEqual(m.endSet(), EV_SET);
    Test.assertEqual(m.sa + m.sb, 0);
    Test.assertEqual(m.setNumber(), 2);
    Test.assertEqual(m.result(), 3);
    Test.assert(!m.changeEnds);
    return true;
}

(:test)
function endSetUndoAndReload(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    winGames(m, US, 3);
    m.point(THEM);
    var before = m.liveText();
    var serve = m.serve;
    m.endSet();
    m.point(US);
    var after = m.liveText();
    var copy = new Match(SPORT_PADEL, m.rules, US);
    copy.loadLog(m.log());
    Test.assertEqual(copy.liveText(), after);
    Test.assertEqual(copy.serve, m.serve);
    m.undo();
    Test.assertEqual(m.lastEntry(), LOG_END);
    m.undo();
    Test.assertEqual(m.liveText(), before);
    Test.assertEqual(m.serve, serve);
    Test.assertEqual(m.sets.size(), 0);
    return true;
}

(:test)
function endSetInTiebreakKeepsServeOrder(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    for (var i = 0; i < 6; i++) {
        winGames(m, US, 1);
        winGames(m, THEM, 1);
    }
    Test.assert(m.isTiebreak());
    var serve = m.serve;
    m.point(US);
    m.point(US);
    Test.assertEqual(m.endSet(), EV_SET);
    Test.assertEqual(m.scoreText(), "6-6*");
    Test.assertEqual(m.serve, serve);
    Test.assert(!m.isTiebreak());
    return true;
}

(:test)
function endSetCanEndBestOfThree(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 1, 1]);
    winGames(m, US, 6);
    winGames(m, US, 1);
    Test.assertEqual(m.endSet(), EV_MATCH);
    Test.assertEqual(m.over, 1);
    m.undo();
    Test.assertEqual(m.over, 0);
    winGames(m, THEM, 6);
    // Super tiebreak: it can not be closed by hand.
    Test.assert(m.isSuperTiebreak());
    m.point(US);
    Test.assert(!m.canEndSet());
    Test.assertEqual(m.endSet(), 0);
    return true;
}

(:test)
function endSetIsNoBreak(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    winGames(m, US, 1);
    // THEM serve now, US lead the game and the set is closed.
    m.point(US);
    m.endSet();
    var tl = m.timeline();
    Test.assertEqual(tl.size(), 5);
    Test.assertEqual(tl[4][1], EV_SET);
    Test.assertEqual(breaks(tl)[0], 0);
    // A set closed right after a break keeps the break.
    m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    winGames(m, US, 2);
    m.endSet();
    tl = m.timeline();
    Test.assertEqual(tl[7][1], EV_SET);
    Test.assertEqual(breaks(tl)[0], 1);
    return true;
}

(:test)
function endSetOnlyWithGames(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON, null, US);
    m.point(US);
    Test.assert(!m.canEndSet());
    Test.assertEqual(m.endSet(), 0);
    // A bad log can not close a set there.
    m.loadLog([US, LOG_END, US]);
    Test.assertEqual(m.a, 2);
    Test.assertEqual(m.sets.size(), 0);
    return true;
}

(:test)
function openMatchCountsInTheResults(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, [DEUCE_GOLDEN, SETS_OPEN, 0, 1], US, null, null);
    winGames(g.match, US, 2);
    Test.assert(g.endSet());
    winGames(g.match, THEM, 1);
    // Still running: no win yet.
    Test.assertEqual(g.tally()[0], 0);
    g.newMatch(g.rules, US);
    // 1 set each, the running one too: a draw, nobody wins.
    Test.assertEqual(g.results[0][0], 3);
    Test.assertEqual(g.results[0][1], "2-0* 0-1*");
    Test.assertEqual(g.tally()[0] + g.tally()[1], 0);
    winGames(g.match, US, 2);
    g.newMatch(g.rules, US);
    Test.assertEqual(g.results[1][0], 1);
    Test.assertEqual(g.tally()[0], 1);
    g.discard();
    cleanKeys();
    return true;
}

(:test)
function silverPointDecidesAtDeuceTwo(logger as Logger) as Boolean {
    var m = padel([DEUCE_SILVER, 3, 0, 1]);
    Test.assertEqual(m.rules[0], DEUCE_SILVER);
    for (var i = 0; i < 3; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assert(m.isDeuce());
    Test.assertEqual(m.deuces(), 1);
    m.point(US);
    Test.assertEqual(m.advantage(), US);
    m.point(THEM);
    Test.assertEqual(m.deuces(), 2);
    Test.assert(m.isDecidingPoint());
    Test.assert(!m.isDeuce());
    m.undo();
    Test.assertEqual(m.deuces(), 1);
    m.point(THEM);
    Test.assertEqual(m.point(THEM), EV_GAME);
    Test.assertEqual(m.deuces(), 0);
    // Tennis has no silver point.
    Test.assertEqual(cleanRules(SPORT_TENNIS, [DEUCE_SILVER, 3, 1, 1])[0], DEUCE_ADV);
    return true;
}

(:test)
function openMatchSystemCloseCountsOnce(logger as Logger) as Boolean {
    cleanKeys();
    var rules = [DEUCE_GOLDEN, SETS_OPEN, 0, 1];
    var g = new Game(SPORT_PADEL, rules, US, null, null);
    winGames(g.match, US, 6);
    g.point(US);
    g.saveIfRecording();
    var s = savedSession() as Array;
    // The match can go on: no win in the first FIT.
    var g2 = new Game(SPORT_PADEL, rules, US, s[3] as Array, s[4] as Array);
    winGames(g2.match, THEM, 12);
    Test.assertEqual(g2.match.result(), 2);
    g2.point(THEM);
    Test.assertEqual(g2.fitScoreText().substring(0, 3), "0-0");
    g2.discard();
    cleanKeys();
    return true;
}

(:test)
function openMatchFitTextKeepsTheNewest(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, [DEUCE_GOLDEN, SETS_OPEN, 0, 1], US, null, null);
    winGames(g.match, US, 42);
    winGames(g.match, THEM, 3);
    var t = g.fitScoreText();
    Test.assert(t.toUtf8Array().size() <= 31);
    Test.assert(t.find("0-3") != null);
    g.discard();
    cleanKeys();
    return true;
}

(:test)
function endSetEqualGamesInOneSet(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 1, 0, 1]);
    winGames(m, US, 1);
    winGames(m, THEM, 1);
    Test.assert(!m.canEndSet());
    Test.assertEqual(m.endSet(), 0);
    winGames(m, US, 1);
    Test.assertEqual(m.endSet(), EV_MATCH);
    Test.assertEqual(m.over, 1);
    return true;
}

(:test)
function drawSetThenSuperTiebreak(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 1, 1]);
    winGames(m, US, 1);
    winGames(m, THEM, 1);
    Test.assertEqual(m.endSet(), EV_SET);
    winGames(m, US, 6);
    winGames(m, THEM, 6);
    Test.assert(m.isSuperTiebreak());
    Test.assertEqual(m.setNumber(), 4);
    for (var i = 0; i < 10; i++) {
        m.point(THEM);
    }
    Test.assertEqual(m.over, 2);
    Test.assertEqual(m.scoreText(), "1-1* 6-0 0-6 [0-10]");
    return true;
}

(:test)
function silverPointBannerAndRules(logger as Logger) as Boolean {
    var two = [US, THEM, US, THEM, US, THEM, US, THEM];
    Test.assertEqual(bannerText(SPORT_PADEL, [DEUCE_SILVER, 3, 0, 1], two), str(Rez.Strings.SilverPoint));
    Test.assertEqual(cleanRules(SPORT_PADEL, [DEUCE_SILVER, 3, 0, 1])[0], DEUCE_SILVER);
    Test.assertEqual(ruleSub(SPORT_PADEL, 0, DEUCE_SILVER), str(Rez.Strings.SilverHow));
    Test.assertEqual(ruleSub(SPORT_PADEL, 0, DEUCE_ADV), str(Rez.Strings.AdvHow));
    // Won from the first advantage: the next game starts to count again.
    var m = padel([DEUCE_SILVER, 3, 0, 1]);
    for (var i = 0; i < 6; i++) {
        m.point(i % 2);
    }
    m.point(US);
    Test.assertEqual(m.point(US), EV_GAME);
    for (var i = 0; i < 6; i++) {
        m.point(i % 2);
    }
    Test.assertEqual(m.deuces(), 1);
    Test.assert(!m.isDecidingPoint());
    return true;
}

// ---- history, serve stats, summary ----

(:test)
function logPackRoundTrip(logger as Logger) as Boolean {
    var log = [] as Array<Number>;
    for (var n = 0; n <= 47; n++) {
        var back = unpackLog(packLog(log), log.size());
        Test.assertEqual(back.size(), n);
        for (var i = 0; i < n; i++) {
            Test.assertEqual(back[i], log[i]);
        }
        log.add(3 - (n * 7 % 4));
    }
    return true;
}

(:test)
function historyKeepsTheLastTen(logger as Logger) as Boolean {
    cleanKeys();
    for (var i = 0; i < 12; i++) {
        var g = new Game(SPORT_PADEL, [DEUCE_GOLDEN, SETS_OPEN, 0, 1], US, null, null);
        winGames(g.match, i % 2, 1 + i % 3);
        g.setMatchMs(1000 * i);
        g.recordOn = false;
        Test.assert(g.save());
    }
    var list = loadRecords(KEY_HIST);
    Test.assertEqual(list.size(), MAX_HIST);
    // 2 % 2 = US, 3 games: the two oldest are gone, the newest is last.
    Test.assertEqual(list[0][H_TEXT], "3-0*");
    Test.assertEqual(list[9][H_RESULT], 2);
    var m = recordMatch(list[9]);
    Test.assertEqual(m.gb, 3);
    Test.assertEqual(m.wb, 12);
    Test.assertEqual(loadRecords(KEY_PAST).size(), 0);
    cleanKeys();
    return true;
}

(:test)
function historyIgnoresEmptyAndBadData(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_TENNIS, null, US, null, null);
    g.recordOn = false;
    g.save();
    Test.assertEqual(loadRecords(KEY_HIST).size(), 0);
    Application.Storage.setValue(KEY_HIST, ["x", [1, 2], [99, 1, "6-0", 0, 0, 0, [0, 3, 0, 1], 0, []], 5]);
    Test.assertEqual(loadRecords(KEY_HIST).size(), 0);
    Application.Storage.setValue(KEY_HIST, "bad");
    Test.assertEqual(loadRecords(KEY_HIST).size(), 0);
    cleanKeys();
    return true;
}

(:test)
function historyLeavesOutADiscardedSession(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    winGames(g.match, US, 12);
    g.newMatch(g.rules, US);
    winGames(g.match, THEM, 2);
    g.saveIfRecording();
    // Not "Continue": the user said "discard" and starts a new session.
    var g2 = new Game(SPORT_PADEL, null, US, null, null);
    Test.assertEqual(loadRecords(KEY_HIST).size(), 0);
    Test.assertEqual(loadRecords(KEY_PAST).size(), 0);
    g2.discard();
    cleanKeys();
    return true;
}

(:test)
function discardedMatchesAreNotInTheHistory(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    winGames(g.match, US, 12);
    g.newMatch(g.rules, US);
    Test.assertEqual(loadRecords(KEY_PAST).size(), 1);
    g.discard();
    Test.assertEqual(loadRecords(KEY_PAST).size(), 0);
    Test.assertEqual(loadRecords(KEY_HIST).size(), 0);
    cleanKeys();
    return true;
}

(:test)
function summaryHasTheScores(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    g.recordOn = false;
    winGames(g.match, US, 12);
    g.newMatch(g.rules, US);
    winGames(g.match, THEM, 12);
    g.save();
    var list = (g.summary as Array)[6] as Array<Array>;
    Test.assertEqual(list.size(), 2);
    Test.assertEqual(list[0][1], "6-0 6-0");
    Test.assertEqual(list[1][0], 2);
    cleanKeys();
    return true;
}

(:test)
function serveStatsCountServeAndReturn(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    // US serve: 4 of 6. THEM serve: 4 of 4.
    var pts = [US, THEM, US, THEM, US, US, THEM, THEM, THEM, THEM];
    for (var i = 0; i < pts.size(); i++) {
        m.point(pts[i]);
    }
    var s = serveStats(m.timeline());
    Test.assertEqual(s[0], 6);
    Test.assertEqual(s[1], 4);
    Test.assertEqual(s[2], 4);
    Test.assertEqual(s[3], 4);
    var t = serveTexts(s);
    Test.assertEqual(t[1], "--");
    Test.assert(t[0].find("67") != null);
    Test.assert(t[3].find("33") != null);
    m.undo();
    Test.assertEqual(serveStats(m.timeline())[2], 3);
    // "Server" in the middle of a set: the points before had the wrong server too.
    m.swapServe();
    m.point(US);
    s = serveStats(m.timeline());
    Test.assertEqual(s[0], 4);
    Test.assertEqual(s[2], 6);
    // Twice = nothing changed.
    m.swapServe();
    Test.assertEqual(serveStats(m.timeline())[0], 6);
    return true;
}

(:test)
function serveStatsSwapBeforeASetIsAChoice(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    winGames(m, US, 6);
    var before = serveStats(m.timeline());
    m.swapServe();
    m.point(US);
    var s = serveStats(m.timeline());
    Test.assertEqual(s[0], before[0]);
    Test.assertEqual(s[2], before[2] + 1);
    return true;
}

(:test)
function serveStatsFullMatches(logger as Logger) as Boolean {
    // 6-0 6-0, US serve first: every game 4 points, 6 games on each serve.
    var m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    winGames(m, US, 12);
    Test.assertEqual(m.over, 1);
    var s = serveStats(m.timeline());
    Test.assertEqual(s[0], 24);
    Test.assertEqual(s[1], 24);
    Test.assertEqual(s[2], 24);
    Test.assertEqual(s[3], 0);
    var t = serveTexts(s);
    Test.assert(t[0].find("100") != null);
    Test.assert(t[1].substring(0, 1).equals("0"));
    Test.assertEqual(pctText(4, 4), "--");
    Test.assert(pctText(5, 5).find("100") != null);

    // Tiebreak won 7-0 by US: serve US 1, THEM 2, US 2, THEM 2.
    m = padel([DEUCE_GOLDEN, 1, 0, 1]);
    for (var i = 0; i < 12; i++) {
        winGames(m, i % 2, 1);
    }
    before4(m, 7);
    s = serveStats(m.timeline());
    Test.assertEqual(s[0], 24 + 3);
    Test.assertEqual(s[2], 24 + 4);
    Test.assertEqual(s[3], 24);

    // Rally sports: the winner of a rally serves the next one, so THEM never win on return here.
    var sports = [SPORT_BADMINTON, SPORT_SQUASH, SPORT_VOLLEY];
    for (var k = 0; k < sports.size(); k++) {
        m = new Match(sports[k], null, US);
        for (var i = 0; i < 200 && m.over == 0; i++) {
            m.point(US);
        }
        Test.assertEqual(m.over, 1);
        s = serveStats(m.timeline());
        Test.assertEqual(s[1], s[0]);
        Test.assertEqual(s[3], 0);
        Test.assertEqual(s[0] + s[2], m.wa);
    }
    // Side-out: THEM serve after each point they win.
    m = new Match(SPORT_VOLLEY, null, US);
    for (var i = 0; i < 20; i++) {
        m.point(1 - i % 2);
    }
    s = serveStats(m.timeline());
    Test.assertEqual(s[0], 10);
    Test.assertEqual(s[1], 0);
    Test.assertEqual(s[2], 10);
    Test.assertEqual(s[3], 0);
    return true;
}

(:debug)
function before4(m as Match, n as Number) as Void {
    for (var i = 0; i < n; i++) {
        m.point(US);
    }
}

(:test)
function hourTextStyles(logger as Logger) as Boolean {
    Test.assertEqual(hourTextAs(0, 5, false), "12:05");
    Test.assertEqual(hourTextAs(12, 0, false), "12:00");
    Test.assertEqual(hourTextAs(13, 5, false), "1:05");
    Test.assertEqual(hourTextAs(0, 5, true), "0:05");
    Test.assertEqual(hourTextAs(23, 59, true), "23:59");
    return true;
}

(:test)
function crashAfterMatchEndKeepsOneRecord(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    winGames(g.match, US, 12);
    // KEY_PAST has the match, but the session in storage still has it as the current one.
    storeRecords(KEY_PAST, [matchRecord(g.match, 1000, 5)] as Array<Array>);
    var g2 = new Game(SPORT_PADEL, null, US, g.match.log(), []);
    g2.recordOn = false;
    Test.assert(g2.save());
    Test.assertEqual(loadRecords(KEY_HIST).size(), 1);
    g.discard();
    cleanKeys();
    return true;
}

(:test)
function continueAndSaveKeepsEachMatchOnce(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    winGames(g.match, US, 12);
    g.newMatch(g.rules, US);
    winGames(g.match, THEM, 2);
    g.saveIfRecording();
    var s = savedSession() as Array;
    var g2 = new Game(SPORT_PADEL, null, US, s[3] as Array, s[4] as Array);
    g2.recordOn = false;
    Test.assert(g2.save());
    Test.assertEqual(loadRecords(KEY_HIST).size(), 2);
    cleanKeys();
    return true;
}

(:test)
function recordViewOpensEveryKind(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    winGames(m, US, 45);
    Test.assertEqual(m.finalSets(100), "6-0 6-0 6-0 6-0 6-0 6-0 6-0 3-0*");
    new RecordView(matchRecord(m, 1000, 5));
    m = new Match(SPORT_SQUASH, null, US);
    m.point(US);
    new RecordView(matchRecord(m, -1, 5));
    return true;
}

(:test)
function summaryAfterContinueLeavesOutTheOldMatch(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    winGames(g.match, US, 2);
    g.newMatch(g.rules, US);
    g.point(US);
    g.saveIfRecording();
    var s = savedSession() as Array;
    var g2 = new Game(SPORT_PADEL, null, US, s[3] as Array, s[4] as Array);
    winGames(g2.match, US, 12);
    g2.recordOn = true;
    var sum = g2.makeSummary();
    // Match 1 was left unfinished in the earlier activity.
    Test.assertEqual(sum[0], 1);
    Test.assertEqual(sum[1], 1);
    Test.assertEqual((sum[6] as Array).size(), 1);
    g2.discard();
    cleanKeys();
    return true;
}

(:test)
function summaryCountsAllKindsOfMatches(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, [DEUCE_GOLDEN, SETS_OPEN, 0, 1], US, null, null);
    g.recordOn = false;
    Test.assertEqual((g.makeSummary()[6] as Array).size(), 0);
    var who = [US, THEM, US, -1, US, THEM];
    for (var i = 0; i < who.size(); i++) {
        if (i > 0) {
            g.newMatch(g.rules, US);
        }
        if (who[i] == -1) {
            winGames(g.match, US, 1);
            winGames(g.match, THEM, 1);
        } else {
            winGames(g.match, who[i], 2);
        }
    }
    var sum = g.makeSummary();
    Test.assertEqual(sum[0], 6);
    Test.assertEqual(sum[1], 3);
    Test.assertEqual(sum[2], 2);
    var v = new SummaryView(sum, SPORT_PADEL);
    Test.assert(v.turn(1));
    v = new SummaryView([0, 0, 0, null, null, null, []], SPORT_PADEL);
    Test.assert(!v.turn(1));
    g.discard();
    cleanKeys();
    return true;
}

(:test)
function serveStatsSwapTwiceBeforeASet(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    winGames(m, US, 6);
    m.swapServe();
    m.swapServe();
    m.point(US);
    // Now a correction: THEM served first in the whole match.
    m.swapServe();
    var tl = m.timeline();
    Test.assertEqual(tl[0][2], THEM);
    Test.assertEqual(tl[4][2], US);
    Test.assertEqual(tl[24][2], THEM);
    // US won all games, so now they broke in games 1, 3 and 5: the same number.
    Test.assertEqual(breaks(tl)[0], 3);
    return true;
}

(:test)
function openMatchWinAfterContinueIsSaved(logger as Logger) as Boolean {
    cleanKeys();
    var rules = [DEUCE_GOLDEN, SETS_OPEN, 0, 1];
    var g = new Game(SPORT_PADEL, rules, US, null, null);
    winGames(g.match, US, 7);
    g.saveIfRecording();
    var s = savedSession() as Array;
    gSysClosed = false;
    Application.Storage.deleteValue(KEY_REC_END);
    var g2 = new Game(SPORT_PADEL, rules, US, s[3] as Array, s[4] as Array);
    // No new point: only the result is new.
    if (g2.save()) {
        Test.assert(g2.summary != null);
        Test.assertEqual((g2.summary as Array)[1], 1);
        Test.assertEqual(loadRecords(KEY_HIST).size(), 1);
    } else {
        // The rest time after a close: the match stays for "Try again".
        Test.assert(savedSession() != null);
    }
    g2.discard();
    cleanKeys();
    return true;
}

// ---- pro set: one set to 9 games, tiebreak at 8-8 ----

(:test)
function proSetNeedsNineGames(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_PRO, 0, 1]);
    // 6-0, 7-0 and 8-0 do not end it.
    winGames(m, US, 8);
    Test.assertEqual(m.ga, 8);
    Test.assertEqual(m.over, 0);
    winGames(m, THEM, 7);
    // 6-6 was passed without a tiebreak.
    Test.assertEqual(m.gb, 7);
    Test.assert(!m.isTiebreak());
    m.point(US);
    m.point(US);
    Test.assertEqual(m.peek(US), EV_POINT);
    m.point(US);
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.peek(THEM), EV_POINT);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(m.result(), 1);
    Test.assertEqual(m.scoreText(), "9-7");
    Test.assert(m.undo());
    Test.assertEqual(m.over, 0);
    Test.assertEqual(m.ga, 8);
    return true;
}

(:test)
function proSetTiebreakAtEightAll(logger as Logger) as Boolean {
    var m = new Match(SPORT_TENNIS, [DEUCE_GOLDEN, SETS_PRO, 0, 1], US);
    for (var i = 0; i < 6; i++) {
        winGames(m, US, 1);
        winGames(m, THEM, 1);
    }
    Test.assert(!m.isTiebreak());
    winGames(m, US, 2);
    Test.assertEqual(m.over, 0);
    winGames(m, THEM, 2);
    Test.assert(m.isTiebreak());
    Test.assertEqual(m.tiebreakTarget(), 7);
    // 16 games were played: the first server serves first in the tiebreak.
    Test.assertEqual(m.serve, US);
    for (var i = 0; i < 6; i++) {
        m.point(THEM);
    }
    Test.assertEqual(m.peek(THEM), EV_MATCH);
    Test.assertEqual(m.point(THEM), EV_MATCH);
    Test.assertEqual(m.over, 2);
    Test.assertEqual(m.sets[0][2], SET_TIEBREAK);
    Test.assertEqual(m.sets[0][1], 9);
    return true;
}

(:test)
function proSetEndByHandAndSavedRules(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, SETS_PRO, 0, 1]);
    winGames(m, US, 1);
    winGames(m, THEM, 1);
    // Equal games would leave no winner.
    Test.assert(!m.canEndSet());
    winGames(m, US, 1);
    Test.assert(m.canEndSet());
    Test.assertEqual(m.endSet(), EV_MATCH);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(m.scoreText(), "2-1*");
    // The choice is kept for padel and tennis only.
    Test.assertEqual(cleanRules(SPORT_PADEL, [DEUCE_ADV, SETS_PRO, 0, 1])[1], SETS_PRO);
    Test.assertEqual(cleanRules(SPORT_TENNIS, [DEUCE_ADV, SETS_PRO, 1, 1])[1], SETS_PRO);
    Test.assertEqual(cleanRules(SPORT_BADMINTON, [21, SETS_PRO, 0, 0])[1], 3);
    Test.assert(ruleHidden(SPORT_PADEL, 2, [DEUCE_ADV, SETS_PRO, 0, 1]));
    return true;
}

(:test)
function proSetAfterContinueAndInHistory(logger as Logger) as Boolean {
    var rules = [DEUCE_GOLDEN, SETS_PRO, 0, 1];
    var m = padel(rules);
    for (var i = 0; i < 8; i++) {
        winGames(m, US, 1);
        // Change ends after odd games: 1, 3, 5 ...
        Test.assert(m.changeEnds);
        winGames(m, THEM, 1);
        Test.assert(!m.changeEnds);
    }
    m.point(US);
    // Continue: the saved log and rules give the same tiebreak.
    var copy = padel(cleanRules(SPORT_PADEL, rules));
    copy.loadLog(m.log());
    Test.assert(copy.isTiebreak());
    Test.assertEqual(copy.ga, 8);
    Test.assertEqual(copy.gb, 8);
    Test.assertEqual(copy.a, 1);
    Test.assertEqual(copy.serve, m.serve);
    for (var i = 0; i < 6; i++) {
        copy.point(US);
    }
    Test.assertEqual(copy.over, 1);
    // The record of the match opens with the same result.
    var r = matchRecord(copy, 1000, 5);
    Test.assert(goodRecord(r));
    var back = recordMatch(r);
    Test.assertEqual(back.over, 1);
    Test.assertEqual(back.finalText(), copy.finalText());
    Test.assertEqual(back.sets[0][0], 9);
    // Undo opens a set again that was ended by hand.
    m = padel(rules);
    winGames(m, US, 7);
    m.endSet();
    Test.assertEqual(m.over, 1);
    Test.assert(m.undo());
    Test.assertEqual(m.over, 0);
    Test.assertEqual(m.ga, 7);
    return true;
}

// ---- doubles: which of us serves ----

(:test)
function partnerServesInTurns(logger as Logger) as Boolean {
    // Both cases: our team serves first, their team serves first.
    for (var first = 0; first < 2; first++) {
        var m = new Match(SPORT_PADEL, [DEUCE_GOLDEN, 3, 0, 1], first);
        Test.assertEqual(m.ourServer(), -1);
        m.setOurServer(1);
        var want = 1;
        for (var i = 0; i < 12; i++) {
            Test.assertEqual(m.ourServer(), want);
            var ours = m.serve == US;
            m.point(US);
            // The same player in the whole game.
            Test.assertEqual(m.ourServer(), want);
            for (var k = 0; k < 3; k++) {
                m.point(i % 2 == 0 ? US : THEM);
            }
            if (i % 2 == 1) {
                m.point(THEM);
            }
            Test.assertEqual(m.ga + m.gb, i + 1);
            if (ours) {
                want = 1 - want;
            }
        }
        Test.assert(m.isTiebreak());
        // Tiebreak: 1 point, then 2 each, all four players in turns.
        for (var i = 0; i < 12; i++) {
            Test.assertEqual(m.ourServer(), want);
            var was = m.serve;
            m.point(i % 2 == 0 ? US : THEM);
            if (was == US && m.serve == THEM) {
                want = 1 - want;
            }
        }
        // The tiebreak counts as one game: the next set goes on in turns.
        var tbFirst = first;
        m.point(US);
        m.point(US);
        Test.assertEqual(m.sets.size(), 1);
        Test.assertEqual(m.ourServer(), tbFirst == US ? 0 : 1);
    }
    return true;
}

(:test)
function partnerCorrectionAndUndo(logger as Logger) as Boolean {
    var m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    m.setOurServer(0);
    winGames(m, US, 2);
    Test.assertEqual(m.ourServer(), 1);
    // Wrong player: corrected for this set, points and undo stay.
    m.setOurServer(0);
    Test.assertEqual(m.ourServer(), 0);
    m.point(US);
    Test.assert(m.undo());
    Test.assertEqual(m.ourServer(), 0);
    Test.assert(m.undo());
    // Back in their service game: the next one of us is still me.
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.ourServer(), 0);
    m.point(US);
    // "Change server": it is their game now, and I serve after it, or I served before it.
    m.swapServe();
    Test.assertEqual(m.serve, THEM);
    // One of our games and one of theirs were played, so the next one of us is me.
    Test.assertEqual(m.ourServer(), 0);
    m.undo();
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.ourServer(), 0);
    // A new set can start with the other one. An undo into the old set and back keeps it.
    winGames(m, US, 4);
    Test.assertEqual(m.sets.size(), 1);
    var who = 1 - m.ourServer();
    m.setOurServer(who);
    Test.assertEqual(m.ourServer(), who);
    m.undo();
    Test.assertEqual(m.sets.size(), 0);
    m.point(US);
    Test.assertEqual(m.ourServer(), who);
    // The look ahead (peek) and the timeline change nothing.
    m.peek(US);
    m.timeline();
    Test.assertEqual(m.ourServer(), who);
    // A set closed by hand on equal games.
    winGames(m, US, 1);
    winGames(m, THEM, 1);
    m.endSet();
    Test.assertEqual(m.sets.size(), 2);
    Test.assertEqual(m.ourServer(), 1 - who);
    // Other sports have no partner order here.
    var v = new Match(SPORT_VOLLEY, null, US);
    v.setOurServer(1);
    Test.assertEqual(v.ourServer(), -1);
    return true;
}

(:test)
function partnerStaysAfterContinue(logger as Logger) as Boolean {
    cleanKeys();
    var g = new Game(SPORT_PADEL, [DEUCE_GOLDEN, 3, 0, 1], US, null, null);
    g.setOurServer(1, true);
    winGames(g.match, US, 2);
    g.saveIfRecording();
    g.setOurServer(1, true);
    g.flush();
    var s = savedSession() as Array;
    var g2 = new Game(SPORT_PADEL, s[1] as Array<Number>, US, s[3] as Array, s[4] as Array);
    Test.assertEqual(g2.match.ourServer(), 1);
    // A new match asks again.
    g2.newMatch(g2.rules, US);
    Test.assertEqual(g2.match.ourServer(), -1);
    // Skip is remembered for each sport.
    Application.Storage.deleteValue("partner" + SPORT_PADEL);
    Test.assert(askPartner(SPORT_PADEL));
    setAskPartner(SPORT_PADEL, false);
    Test.assert(!askPartner(SPORT_PADEL));
    Test.assert(!askPartner(SPORT_SQUASH));
    Application.Storage.deleteValue("partner" + SPORT_PADEL);
    g.discard();
    g2.discard();
    cleanKeys();
    return true;
}

(:test)
function partnerSpecialCases(logger as Logger) as Boolean {
    // Swap after one game: that game was theirs, so our first game is still to come.
    var m = padel([DEUCE_GOLDEN, 3, 0, 1]);
    m.setOurServer(0);
    winGames(m, US, 1);
    Test.assertEqual(m.ourServer(), 1);
    m.swapServe();
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.ourServer(), 0);
    // Pro set: 8 service games each, then the tiebreak starts with the first server again.
    m = padel([DEUCE_GOLDEN, SETS_PRO, 0, 1]);
    m.setOurServer(1);
    for (var i = 0; i < 8; i++) {
        winGames(m, US, 1);
        winGames(m, THEM, 1);
    }
    Test.assert(m.isTiebreak());
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.ourServer(), 1);
    m.point(US);
    m.point(THEM);
    m.point(US);
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.ourServer(), 0);
    // Super tiebreak after 1-1 in sets: a new set, the choice can be made again.
    m = padel([DEUCE_GOLDEN, 3, 1, 1]);
    m.setOurServer(0);
    winGames(m, US, 6);
    winGames(m, THEM, 6);
    Test.assert(m.isSuperTiebreak());
    // 3 service games of ours in each set of 6 games.
    Test.assertEqual(m.serve, US);
    Test.assertEqual(m.ourServer(), 0);
    m.point(US);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.ourServer(), 1);
    // A set closed by mistake, a choice in the new set, then undo: the old choice does not come back.
    m = padel([DEUCE_GOLDEN, SETS_OPEN, 0, 1]);
    m.setOurServer(0);
    winGames(m, US, 1);
    m.point(US);
    m.endSet();
    // The game in the middle did not count: they serve again, then my partner.
    Test.assertEqual(m.serve, THEM);
    Test.assertEqual(m.ourServer(), 1);
    m.setOurServer(0);
    m.undo();
    Test.assertEqual(m.ours.size(), 1);
    m.point(US);
    m.endSet();
    Test.assertEqual(m.ourServer(), 1);
    // Bad data in storage.
    cleanKeys();
    var g = new Game(SPORT_PADEL, null, US, null, null);
    g.match.point(US);
    g.saveIfRecording();
    var bad = [1, "x", 7] as Array<Application.Storage.ValueType>;
    var live = Application.Storage.getValue(KEY_LIVE);
    if (live instanceof Dictionary) {
        live.put("ours", bad);
        Application.Storage.setValue(KEY_LIVE, live as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
        var g2 = new Game(SPORT_PADEL, null, US, g.match.log(), []);
        Test.assertEqual(g2.match.ours[0], 1);
        Test.assertEqual(g2.match.ours[1], -1);
        Test.assertEqual(g2.match.ours[2], -1);
        g2.discard();
    }
    g.discard();
    cleanKeys();
    return true;
}
