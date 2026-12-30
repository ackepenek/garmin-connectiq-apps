import Toybox.Attention;
import Toybox.Lang;
import Toybox.Timer;

// Vibration patterns as [on ms, gap ms, on ms, gap ms, ...].
// Forerunner watches do not support vibration patterns in one call (SDK doc, Attention.vibrate),
// so each pulse is its own vibrate() call, started by a timer. Count and length tell the events apart.
// Point: US one pulse, THEM two short pulses, so the side is clear without looking.
const VIBE_POINT_US = [80, 0];
const VIBE_POINT_THEM = [70, 90, 70, 0];
const VIBE_UNDO = [280, 0];
const VIBE_SWAP = [60, 120, 60, 0];
const VIBE_GAME = [130, 140, 130, 0];
const VIBE_SET = [160, 140, 160, 140, 160, 0];
const VIBE_MATCH = [700, 220, 160, 140, 160, 0];
const VIBE_ENDS = [420, 0];          // added after a game/set pattern when the players change ends
// A press that was ignored (too fast, or match over): three very short ticks, so it never feels like a point.
const VIBE_BLOCKED = [30, 70, 30, 70, 30, 0];
const VIBE_INFO = [90, 0];
const VIBE_PAUSE = [220, 0];         // the menu opens and the match clock stops
const VIBE_RESUME = [100, 90, 40, 0];  // back to the score, the match clock goes on

// One Haptics for the whole app (Game, menus, serve screen): it holds one timer only.
// Two instances could pass the timer limit of the watch with the score view timers ("Too Many Timers").
var gHaptics as Haptics? = null;

function haptics() as Haptics {
    if (gHaptics == null) {
        gHaptics = new Haptics();
    }
    return gHaptics as Haptics;
}

// Vibrations of menus and screens that have no Game at hand (pause, resume, serve screen).
function uiVibe(steps as Array<Number>) as Void {
    haptics().play(steps, null);
}

class Haptics {
    hidden var _timer as Timer.Timer?;
    hidden var _queue as Array<Number> = [] as Array<Number>;

    function initialize() {
    }

    // Plays steps, replacing anything still playing. extra (or null) is played after a 350 ms pause.
    function play(steps as Array<Number>, extra as Array<Number>?) as Void {
        try {
            var q = steps.slice(0, null);
            if (extra != null) {
                q[q.size() - 1] = 350;
                q.addAll(extra);
            }
            stop();
            _queue = q;
            next();
        } catch (e) {
            dbg("haptics.play failed");
        }
    }

    function stop() as Void {
        _queue = [] as Array<Number>;
        if (_timer != null) {
            try {
                (_timer as Timer.Timer).stop();
            } catch (e) {
                dbg("haptics.stop failed");
            }
        }
    }

    function next() as Void {
        if (_queue.size() < 2) {
            _queue = [] as Array<Number>;
            return;
        }
        var on = _queue[0];
        var gap = _queue[1];
        _queue = _queue.slice(2, null);
        buzz(on);
        if (_queue.size() >= 2) {
            try {
                if (_timer == null) {
                    _timer = new Timer.Timer();
                }
                (_timer as Timer.Timer).start(method(:next), on + gap, false);
            } catch (e) {
                // No timer: the rest of the pattern is lost, the app goes on.
                dbg("haptics timer failed");
                _queue = [] as Array<Number>;
            }
        }
    }

    hidden function buzz(ms as Number) as Void {
        if (!(Attention has :vibrate) || ms <= 0) {
            return;
        }
        try {
            Attention.vibrate([new Attention.VibeProfile(100, ms)]);
        } catch (e) {
            dbg("vibrate failed");
        }
    }
}
