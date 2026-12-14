import Toybox.Lang;
import Toybox.Test;

(:test)
function padelDeuceAndAdvantage(logger as Logger) as Boolean {
    var m = new Match(SPORT_PADEL);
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
function padelSetAndTiebreak(logger as Logger) as Boolean {
    var m = new Match(SPORT_PADEL);
    // 6-6 in games.
    for (var g = 0; g < 6; g++) {
        winGame(m, US);
        winGame(m, THEM);
    }
    Test.assert(m.isTiebreak());
    for (var i = 0; i < 6; i++) {
        m.point(US);
        m.point(THEM);
    }
    Test.assertEqual(m.pointLabel(US), "6");
    m.point(US);
    Test.assertEqual(m.point(US), EV_SET);
    Test.assertEqual(m.scoreText(), "7-6");
    Test.assertEqual(m.sa, 1);
    return true;
}

(:test)
function padelMatchAndUndo(logger as Logger) as Boolean {
    var m = new Match(SPORT_PADEL);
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
function swapLastPoint(logger as Logger) as Boolean {
    var m = new Match(SPORT_PADEL);
    m.point(US);
    m.point(US);
    Test.assertEqual(m.swapLast(), THEM);
    Test.assertEqual(m.pointLabel(US), "5");
    Test.assertEqual(m.pointLabel(THEM), "5");
    Test.assertEqual(m.wa, 1);
    Test.assertEqual(m.wb, 1);
    Test.assert(m.undo());
    Test.assertEqual(m.pointLabel(US), "5");
    Test.assertEqual(m.pointLabel(THEM), "0");
    return true;
}

(:test)
function badmintonDeuceAndCap(logger as Logger) as Boolean {
    var m = new Match(SPORT_BADMINTON);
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
    return true;
}

(:test)
function volleyballFifthSetTo15(logger as Logger) as Boolean {
    var m = new Match(SPORT_VOLLEY);
    for (var s = 0; s < 2; s++) {
        winRallySet(m, US, 25);
        winRallySet(m, THEM, 25);
    }
    Test.assertEqual(m.setNumber(), 5);
    for (var i = 0; i < 14; i++) {
        m.point(US);
    }
    Test.assertEqual(m.peek(US), EV_MATCH);
    Test.assertEqual(m.point(US), EV_MATCH);
    Test.assertEqual(m.over, 1);
    Test.assertEqual(m.scoreText(), "25-0 0-25 25-0 0-25 15-0");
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
