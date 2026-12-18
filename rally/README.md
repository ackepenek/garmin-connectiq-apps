# Rally – Score Keeper

![Rally](store/hero.png)

Rally keeps the score of a padel, tennis, squash, badminton or volleyball match on the watch. It records the session as a
Garmin activity. You can use it with a high heart rate and with no knowledge of padel scoring:
each button does one thing, and the screen tells you what happens next.

## Sports

Each sport has its own score screen and its own win animations. A won game or set plays one of 13
scenes in random order; a won match plays the trophy. If THEM win, a calm scene plays instead.
Animations can be turned off in the menu. GIFs from the simulator (`make anims`).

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

### Squash

PAR-11: rally point to 11, win by 2, best of 5 or 3. The court page tells the server to pick the box,
then to switch box. Win scenes: a comet around the bezel, a ball that spins toward you and bursts, fireworks.

<p>
<img src="docs/anims/squash.png" width="200" alt="Squash score screen">
<img src="docs/anims/squash-comet.gif" width="200" alt="Comet">
<img src="docs/anims/squash-zoom.gif" width="200" alt="Zoom">
<img src="docs/anims/squash-fireworks.gif" width="200" alt="Fireworks">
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
| **START** | Menu: resume, fix score, change server, new match, save, discard |
| Swipe left / right | Court, momentum, match and stats pages. The score page comes back after 10 s. |

Colored arcs on the bezel sit next to each button and show what it does now. Touch never changes the score:
a tap or a swipe with a sweaty wrist cannot add a point.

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
| The live score on top. Resume, fix score, change server, new match, save, animations, discard. | |

| Badminton | Volleyball |
|---|---|
| ![Badminton score](store/screens/08-badminton.png) | ![Volleyball score](store/screens/09-volleyball.png) |
| Rally scoring to 21, games won on the right. The dot shows who serves and from which side. | Rally scoring to 25, sets won on the right. Each sport has its own color in the header. |

After each game or set a short scene and a card show the new score and **CHANGE ENDS** when the players
should switch sides. When they win, the scene is calm. At match end: the result, who won each game, and
the matches of today. The activity keeps recording: START starts the next match, BACK undoes the last point.
Before a match, pick the first server with the same buttons as the score: UP = them, DOWN = us.

## Flow

```
Sport menu ──> Rules ──> Who serves first? ──> Score
   ▲  "Continue" after a crash                  │ START
   │                                            ▼
   └──────────── Save / Discard ◄──────── Menu ──> New match ──> Rules ──> Who serves first?
```

- **One activity, many matches.** Play for 1.5 hours and 20 matches: the recording runs the whole time.
  The activity is saved only when you choose **Save**.
- **Never lost.** Every point is written to the watch storage at once. If the app is closed (crash, watch lock,
  restart), the first menu item is **Continue**, and you are back on the same point.

## Rules

| Sport | Rules | Options (chosen before each match) |
|---|---|---|
| Padel | Games 0-15-30-40, deuce and advantage. Sets to 6 games (2 clear), tiebreak to 7 at 6-6. Serve changes every game; in a tiebreak after the first point, then every 2 points. Change ends after odd games and every 6 tiebreak points. | At 40-40: advantage / golden point / star point (3rd deuce = next point wins). Best of 3 or 1 set. Deciding set: full set or super tiebreak to 10. Score style: 0-5-3-4 or 0-15-30-40. |
| Badminton | Rally point to 21, 2 clear, cap 30. Winner of a rally serves, from the right court on an even score. Interval at 11. | 21 / 15 / 11 points. Best of 3 or 1 game. |
| Tennis | The padel engine with 15-30-40 labels: deuce and advantage, sets to 6 games, tiebreak to 7 at 6-6. | At 40-40: advantage / no-ad (next point wins). Best of 3 or 1 set. Deciding set: full set or super tiebreak to 10 (default). |
| Squash | PAR-11: rally point to 11, win by 2, no cap. The rally winner serves; the server picks the box at a new hand, then switches box after each point won. | Best of 5 (default) or best of 3. |
| Volleyball | Rally point to 25, deciding set to 15, 2 clear. Teams take turns serving first in a set. Change ends at 8 in the deciding set. | Best of 5 or best of 3. |

**Fix score** in the menu removes or adds a point, but only inside the current game, so older games never change.
**Change server** fixes a wrong first server (or a coin toss before a deciding set).

## Vibration

Each event has its own pattern, so you can feel it without looking:

| Event | Pattern |
|---|---|
| Point | one short tick |
| Undo | one long buzz |
| Game | two pulses |
| Set | three pulses |
| Match | long + two pulses |
| Change ends | an extra long buzz after the game / set pattern |
| Ignored press (too fast after a point) | a very small tick |

## Colors

Black background (AMOLED pixels off). **US is blue `#56B4E9`, THEM is orange `#E69F00`.** This is the Okabe-Ito pair,
which is safe for the common types of color blindness. Each side also has its own place and label, so color is
never the only cue. The sport color is used only in the header and the menu.

## Saved data

The activity gets these fields (Garmin Connect, activity details): score, sets won / lost, points won / lost,
matches won / lost. They are totals of the whole session.

## Release and devices
- One tag per app release: `rally-v0.1.0`. `make package` takes the version from the tag.
- Release is automatic (`.github/workflows/release-rally.yml`). Add lines under `## Unreleased` in
  `rally/CHANGELOG.md` and push to main. CI takes the next minor version, builds the `.iq`, moves the
  lines under the new version, commits, tags `rally-vX.Y.0`, makes a GitHub release and uploads to the
  Connect IQ Store (`tools/ciq_store.py`). No lines under `## Unreleased` means no release.
  Run `make test` before you push: CI does not run the tests (they need the simulator).
- If the store upload fails, CI opens an issue: upload the `.iq` from the release by hand.
- One-time CI setup: run `tools/setup_ci.sh` in your own terminal (needs `gh auth login`). It makes
  `ci/devices.tar.gz.gpg` with a random password: the `compiler.json` of every product in
  `rally/manifest.xml` (the device files come only from the SDK Manager, which needs a login; CI only
  builds, and these files give the same `.prg` bytes as the full device folder) and sets the secrets `CIQ_DEVICES_PASS`, `CIQ_DEVELOPER_KEY`, `GARMIN_USERNAME`,
  `GARMIN_PASSWORD` (account without two-step verification) and the variable `CIQ_STORE_APP_ID`
  (store app UUID from the dashboard URL; not set means no store upload). Then commit the `.gpg` file.
- New device: add it to `rally/manifest.xml`, run `tools/setup_ci.sh` again (else the CI build fails),
  then check it: `make build test DEVICE=<id>` and `make screens DEVICE=<id>` (look at every page).
  `tools/screens.sh` finds the watch screen by the bezel of the device picture (`tools/find_screen.py`).
  Devices with a 60x60 launcher icon use `rally/resources-icon60` (see `rally/monkey.jungle`).
- README GIFs: `make anims` builds `rally/anims.jungle` (animation mode in `source/Screens.mc`, no vibration)
  and `tools/anims.sh` records the simulator with ffmpeg into `rally/docs/anims`. Needs ffmpeg and ImageMagick.
