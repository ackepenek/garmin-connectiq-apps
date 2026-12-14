import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Attention;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.System;

// One match: the score (Match) plus the FIT recording session.
class Game {
    var match as Match;
    var sport as Number;

    // UI feedback state, read by ScoreView.
    var toastId as ResourceId? = null;
    var toastUntil as Number = 0;
    var popSide as Number = -1;
    var popAt as Number = 0;

    hidden var _session as ActivityRecording.Session?;
    hidden var _fScore as FitContributor.Field?;
    hidden var _fSetsUs as FitContributor.Field?;
    hidden var _fSetsThem as FitContributor.Field?;
    hidden var _fPtsUs as FitContributor.Field?;
    hidden var _fPtsThem as FitContributor.Field?;
    hidden var _lastCritical as Boolean = false;

    function initialize(s as Number) {
        sport = s;
        match = new Match(s);
        startSession();
    }

    // ---- scoring ----

    function point(side as Number) as Void {
        dbg("game.point " + side);
        var ev = match.point(side);
        if (ev == 0) {
            return;
        }
        popSide = side;
        popAt = System.getTimer();
        toastId = null;
        afterChange(ev);
    }

    function undo() as Void {
        dbg("game.undo");
        if (match.undo()) {
            popSide = -1;
            showToast(Rez.Strings.Undone);
            vibrate([[40, 60]]);
            afterChange(0);
        }
    }

    function swapLast() as Void {
        dbg("game.swapLast");
        var side = match.swapLast();
        if (side >= 0) {
            popSide = side;
            popAt = System.getTimer();
            showToast(side == THEM ? Rez.Strings.ToThem : Rez.Strings.ToUs);
            vibrate([[60, 80], [0, 80], [60, 80]]);
            afterChange(0);
        }
    }

    // Text of the badge under the score, or null.
    function badge() as ResourceId? {
        var up = match.peek(US);
        var down = match.peek(THEM);
        if (up == EV_MATCH || down == EV_MATCH) {
            return Rez.Strings.MatchPoint;
        }
        if (up == EV_SET || down == EV_SET) {
            return Rez.Strings.SetPoint;
        }
        if (match.isDeuce()) {
            return Rez.Strings.Deuce;
        }
        var adv = match.advantage();
        if (adv >= 0) {
            return adv == US ? Rez.Strings.AdvUs : Rez.Strings.AdvThem;
        }
        return null;
    }

    hidden function showToast(id as ResourceId) as Void {
        toastId = id;
        toastUntil = System.getTimer() + 1600;
    }

    hidden function afterChange(ev as Number) as Void {
        writeFields();
        if (ev == EV_MATCH) {
            vibrate([[100, 400], [0, 150], [100, 400], [0, 150], [100, 400]]);
        } else if (ev == EV_SET) {
            vibrate([[100, 600]]);
        } else if (ev == EV_GAME) {
            vibrate([[60, 250]]);
        } else if (ev == EV_POINT) {
            vibrate([[30, 40]]);
        }
        // Two short pulses when a set point or match point starts.
        var b = badge();
        var critical = b == Rez.Strings.SetPoint || b == Rez.Strings.MatchPoint;
        if (critical && !_lastCritical && ev != 0) {
            vibrate([[80, 120], [0, 120], [80, 120]]);
        }
        _lastCritical = critical;
    }

    hidden function vibrate(steps as Array<Array<Number> >) as Void {
        if (!(Attention has :vibrate)) {
            return;
        }
        var profile = [] as Array<Attention.VibeProfile>;
        for (var i = 0; i < steps.size(); i++) {
            profile.add(new Attention.VibeProfile(steps[i][0], steps[i][1]));
        }
        Attention.vibrate(profile);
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
        } else if (sport == SPORT_VOLLEY) {
            mainSport = Activity.SPORT_VOLLEYBALL;
            subSport = Activity.SUB_SPORT_GENERIC;
            name = str(Rez.Strings.Volleyball);
        }
        var session = ActivityRecording.createSession({
            :name => name,
            :sport => mainSport,
            :subSport => subSport
        });
        var opts = { :mesgType => FitContributor.MESG_TYPE_SESSION };
        _fScore = session.createField("score", 0, FitContributor.DATA_TYPE_STRING,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :count => 32 });
        _fSetsUs = session.createField("sets_won", 1, FitContributor.DATA_TYPE_UINT8, opts);
        _fSetsThem = session.createField("sets_lost", 2, FitContributor.DATA_TYPE_UINT8, opts);
        _fPtsUs = session.createField("points_won", 3, FitContributor.DATA_TYPE_UINT16, opts);
        _fPtsThem = session.createField("points_lost", 4, FitContributor.DATA_TYPE_UINT16, opts);
        _session = session;
        writeFields();
        session.start();
    }

    hidden function writeFields() as Void {
        if (_session == null) {
            return;
        }
        var text = match.scoreText();
        if (text.length() == 0) {
            text = "-";
        } else if (text.length() > 31) {
            // The FIT string field holds 32 bytes, one is the end byte.
            text = text.substring(0, 31) as String;
        }
        (_fScore as FitContributor.Field).setData(text);
        (_fSetsUs as FitContributor.Field).setData(match.sa);
        (_fSetsThem as FitContributor.Field).setData(match.sb);
        (_fPtsUs as FitContributor.Field).setData(match.wa);
        (_fPtsThem as FitContributor.Field).setData(match.wb);
    }

    function isRecording() as Boolean {
        return _session != null && (_session as ActivityRecording.Session).isRecording();
    }

    function pause() as Void {
        dbg("game.pause");
        if (isRecording()) {
            (_session as ActivityRecording.Session).stop();
            vibrate([[60, 150]]);
        }
    }

    function resume() as Void {
        dbg("game.resume");
        if (_session != null && !isRecording()) {
            (_session as ActivityRecording.Session).start();
        }
    }

    function save() as Void {
        dbg("game.save");
        if (_session != null) {
            var s = _session as ActivityRecording.Session;
            writeFields();
            if (s.isRecording()) {
                s.stop();
            }
            s.save();
            _session = null;
        }
    }

    function saveIfRecording() as Void {
        dbg("game.saveIfRecording");
        if (_session != null) {
            save();
        }
    }

    function discard() as Void {
        dbg("game.discard");
        if (_session != null) {
            var s = _session as ActivityRecording.Session;
            if (s.isRecording()) {
                s.stop();
            }
            s.discard();
            _session = null;
        }
    }
}
