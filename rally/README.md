# Rally – Score Keeper

![Rally](store/hero.png)

Rally keeps the score of a padel, tennis, badminton, squash or volleyball match on the watch. It records the session as a
Garmin activity. You can use it with a high heart rate and with no knowledge of the scoring rules:
each button does one thing, and the screen tells you what happens next.

## Sports

Each sport has its own score screen and its own win animations. A won game or set plays one of 14
scenes in random order; a won match plays the trophy. A comeback, a saved match point and a long run of points
have their own scene. If THEM win, a calm scene plays instead.
Win scenes can be turned off in the menu (**Effects**). GIFs from the simulator (`make anims`).

### Padel

Games 0-15-30-40 (or 0-5-3-4), sets and tiebreaks, golden point if you want it. The banner says
break point, set point, match point. Win scenes: the ball bounces off the back glass, a slow motion
hit with the fuzz flying, the court in perspective, and the trophy for the match.

<p>
<img src="docs/anims/padel.png" width="200" alt="Padel score screen">
<img src="docs/anims/padel-signature.gif" width="200" alt="Back glass bounce">
<img src="docs/anims/padel-slowmo.gif" width="200" alt="Slow motion hit">
<img src="docs/anims/padel-arena.gif" width="200" alt="Court in perspective">
<img src="docs/anims/padel-trophy.gif" width="200" alt="Trophy for a won match">
</p>

### Tennis

Games 0-15-30-40 with deuce and advantage, or no-ad. Best of 3 sets with a super tiebreak to 10 in the
deciding set by default. Win scenes: a lob, a net cord, a smash.

<p>
<img src="docs/anims/tennis.png" width="200" alt="Tennis score screen">
<img src="docs/anims/tennis-lob.gif" width="200" alt="Lob">
<img src="docs/anims/tennis-netcord.gif" width="200" alt="Net cord">
<img src="docs/anims/tennis-smash.gif" width="200" alt="Smash">
</p>

### Badminton

Rally point to 21, 15 or 11, interval at 11, the right serve court on an even score. Win scenes:
feather rain, a slow motion hit with floating feathers, a smash.

<p>
<img src="docs/anims/badminton.png" width="200" alt="Badminton score screen">
<img src="docs/anims/badminton-signature.gif" width="200" alt="Feather rain">
<img src="docs/anims/badminton-slowmo.gif" width="200" alt="Slow motion hit">
<img src="docs/anims/badminton-smash.gif" width="200" alt="Smash">
</p>

### Squash

PAR-11: rally point to 11, win by 2, best of 5 or 3. The court page tells the server to pick the box,
then to switch box. Win scenes: a comet around the bezel, a ball that spins toward you and bursts, fireworks.

<p>
<img src="docs/anims/squash.png" width="200" alt="Squash score screen">
<img src="docs/anims/squash-comet.gif" width="200" alt="Comet">
<img src="docs/anims/squash-zoom.gif" width="200" alt="Zoom">
<img src="docs/anims/squash-fireworks.gif" width="200" alt="Fireworks">
</p>

### Volleyball

Rally point to 25, deciding set to 15, best of 5 or 3. Win scenes: a spike into the sand,
a spinning ball with sparks, fireworks.

<p>
<img src="docs/anims/volleyball.png" width="200" alt="Volleyball score screen">
<img src="docs/anims/volleyball-signature.gif" width="200" alt="Spike into the sand">
<img src="docs/anims/volleyball-spin.gif" width="200" alt="Spinning ball">
<img src="docs/anims/volleyball-fireworks.gif" width="200" alt="Fireworks">
</p>

## Buttons

| Button | What it does |
|---|---|
| **UP** | +1 point for **THEM** (orange, top row: the far side of the court) |
| **DOWN** | +1 point for **US** (blue, bottom row: our side) |
| **BACK** | Undo the last point. The screen says what was undone. With nothing to undo: menu. |
| **START** | Menu: resume, fix score, server, our server (padel, tennis), end the set now, new match, save, effects, discard. The match clock stops, the recording goes on. |
| Swipe left / right | Court, momentum, match, stats and serve pages. The score page comes back after 10 s. |

Colored arcs on the bezel sit next to each button and show what it does now. On watches with UP and DOWN buttons,
touch never changes the score: a tap or a swipe with a sweaty wrist cannot add a point.

**Touch-only watches** (Venu, vivoactive: no UP and DOWN buttons): tap the top half of the score screen for
**THEM** and the bottom half for **US**. BACK undoes, START opens the menu.

## Screens

Real screenshots from the Connect IQ simulator (Forerunner 965). Made with `make screens`.

| Playing | Court |
|---|---|
| ![Score screen](store/screens/01-score.png) | ![Court page](store/screens/02-court.png) |
| Big numbers = points of this game, US at the bottom, THEM at the top. The banner always says **whose** point it is: game point, set point, match point, golden point. | The court from above: who serves, from which side, and the target box. |

| Momentum | Match |
|---|---|
| ![Momentum page](store/screens/07-momentum.png) | ![Match page](store/screens/04-match.png) |
| The lead after every point of the match. | The sets of this match and the matches of today. |

| Stats | Start menu |
|---|---|
| ![Stats page](store/screens/05-stats.png) | ![Start menu](store/screens/06-start-menu.png) |
| Heart rate, calories, match time, time per point, longest run, breaks. | Continue the last session or pick a sport. Each row shows its rules. |

| Menu (START) | |
|---|---|
| ![Pause menu](store/screens/03-pause-menu.png) | |
| The live score on top. Resume, fix score, server, our server, new match, save, effects, discard. | |

## Rules

| Sport | Rules | Options (chosen before each match) |
|---|---|---|
| Padel | Games 0-15-30-40, deuce and advantage. Sets to 6 games (2 clear), tiebreak to 7 at 6-6. Serve changes every game; in a tiebreak after the first point, then every 2 points. Change ends after odd games and every 6 tiebreak points. | At 40-40: advantage / golden point / silver point (2nd deuce = next point wins) / star point (3rd deuce). Best of 3, 1 set, 1 set to 9 games (tiebreak at 8-8) or open match (no limit). Deciding set: full set or super tiebreak to 10. Score style: 0-15-30-40 (default) or 0-5-3-4. |
| Tennis | The padel engine with 15-30-40 labels: deuce and advantage, sets to 6 games, tiebreak to 7 at 6-6. | At 40-40: advantage / no-ad (next point wins). Best of 3, 1 set, 1 set to 9 games (tiebreak at 8-8) or open match (no limit). Deciding set: full set or super tiebreak to 10 (default). |
| Badminton | Rally point to 21, 2 clear, cap 30. Winner of a rally serves, from the right court on an even score. Interval at 11. | 21 / 15 / 11 points. Best of 3 or 1 game. |
| Squash | PAR-11: rally point to 11, win by 2, no cap. The rally winner serves; the server picks the box at a new hand, then switches box after each point won. | Best of 5 (default) or best of 3. |
| Volleyball | Rally point to 25, deciding set to 15, 2 clear. Teams take turns serving first in a set. Change ends at 8 in the deciding set. | Best of 5 or best of 3. |

**Fix score** in the menu removes or adds a point, but only inside the current game, so older games never change.
**End the set now** (padel, tennis) closes a set before its end, for example when the court time is over. The team with more games wins it; the set shows a star, e.g. 4-2*.
**Server** in the menu swaps the server. It fixes a wrong first server (or a coin toss before a deciding set).

**Doubles, who of us serves (padel, tennis):** after "Who serves first?" the watch asks who of you two serves first.
The score page, the court page and the card after a game (when there is no change of ends) then say ME or MATE when your team serves. Wrong player?
**Our server** in the menu changes it for the whole set. A new set goes on in turns; change it if you start with the
other one. **Skip** turns the question off for that sport, **Our server** turns it on again.

## Vibration

Each event has its own pattern, so you can feel it without looking:

| Event | Pattern |
|---|---|
| Point | US: one short pulse · THEM: two short pulses |
| Undo, fix score | one long buzz |
| Change server | two short ticks |
| Game | two pulses |
| Set | three pulses |
| Match | long + two pulses |
| Change ends | an extra long buzz after the game / set pattern |
| Ignored press (too fast after a point, or match over) | three very short ticks and a "Too fast" (or "Match over") note |
| Menu opens, match clock stops | one medium buzz |
| Resume, match clock goes on | a short pulse and a small tick |
| New match starts | one short buzz |

## Colors

Black background (AMOLED pixels off). **US is blue `#56B4E9`, THEM is orange `#E69F00`.** This is the Okabe-Ito pair,
which is safe for the common types of color blindness. Each side also has its own place and label, so color is
never the only cue. The sport color is used only in the header and the menu.

## Known problem: keep the watch on during a match

If you take the watch off while Rally records, the watch can lock, close Rally, show the IQ! sign or freeze.
These are bugs of the watch software. They were reported for other apps that record an activity too, and Garmin has acknowledged them:
[CIQQA-4693](https://forums.garmin.com/developer/connect-iq/i/bug-reports/app-terminated-on-wrist-off-during-an-activityrecording-session-leaves-the-session-orphaned-activity-list-blocked-watch-needs-a-reboot),
[CIQQA-4804](https://forums.garmin.com/developer/connect-iq/i/bug-reports/device-passcode-lock-terminates-watch-apps-with-an-active-activityrecording-session-native-activities-are-exempt),
[CIQQA-4836](https://forums.garmin.com/developer/connect-iq/i/bug-reports/connect-iq-activity-app-crashes-iq-watch-freeze-when-leaving-a-paused-recording-via-the-controls-menu).

- Choose **Save** before you take the watch off or open another app.
- If the watch shows its own Resume / Save menu, choose **Save**, not Resume. After Resume the watch can freeze.
  Then open Rally and choose Continue: the match is still there.
- Or turn off **Recording** in the start menu. Then there is no recording and the watch closes Rally without
  this menu. The score works the same, but there is no activity in Garmin Connect.
- If the watch freezes: hold LIGHT for about 15 seconds until it turns off, then turn it on again.
- The menu of Rally does not pause the recording, because a paused recording makes the third bug possible.
  So the activity time includes the time in the menu.

## Saved data

The activity gets these fields (Garmin Connect, activity details): score, sets won / lost, points won / lost,
matches won / lost. They are totals of the whole session. If the watch closed Rally and you chose Continue, there are two
activities, and the second one holds only the new points.

## Development

Release flow, CI setup, new devices, launcher icons, store art and README GIFs: [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).
