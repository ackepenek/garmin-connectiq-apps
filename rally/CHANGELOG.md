# Rally changelog

## Unreleased

## 0.16.0
- New win scenes for special moments: a comeback, a saved match point, a long run of points.
- Every sport has one more win scene.
- Padel and tennis doubles: say once who of you serves first, and the watch shows whose turn it is. You can skip it.
- Touch watches: +1 next to the score, because the word TAP was cut in some languages.
- Padel and tennis: new match type, one long set to 9 games with a tiebreak at 8-8.
- The app is a little smaller, even with the new features. No feature was removed.
- Watches without small fonts: the word under the score (games, sets) is no longer cut.
- The frame of the selected menu row is no longer cut at the left on some watches.
- Long lines with several parts drop the last part first, not half a word. Instinct 3: the menu title is no longer behind the round window.

## 0.15.0
- Padel and tennis: open match without a set limit, for when the court time decides.
- Menu: End the set now. The team with more games wins the set, and the set gets a star (4-2*).
- Padel: silver point (the 2nd deuce decides). The score page shows which deuce it is.
- Last matches: the start menu keeps your last 10 matches with sets, time and stats.
- The card after Save shows the set scores.
- New page: points won on serve and on return.
- The score page shows the time of day.
- New languages: Swedish and Portuguese.
- Fix: a server change corrects the breaks before it too.
- Fix: the minus sign in Fix score now shows on Venu 2 watches too.

## 0.14.0
- New setting: Recording on or off (start menu). When it is off, Rally keeps only the score and makes no activity.
- Continue also works after the watch closed Rally. The start menu says when this happened.
- What's new shows the known issues: if the watch shows its own Resume / Save menu, choose Save.
- The menu does not pause the recording any more: a paused recording can freeze the watch (a bug of the watch software).
- Fix: when the watch refuses to start the recording, Rally tries again. Until it works, the score page says it.
- Fix: the court page needs less memory of the watch.
- Fix: the app closes in a clean way after Save and Discard.
- A new point is saved sooner, also while an animation plays.
- Fix: the word "games" no longer touches the UNDO word, in all languages.

## 0.13.0
- New sports: tennis (advantage or no-ad, 1 or 3 sets, super tiebreak) and squash (PAR-11, best of 5 or 3), each with its own win scenes.
- Touch-only watches (Venu, vivoactive): tap the top half of the screen for THEM, the bottom half for US.
- The menu (START) pauses the recording, like a native Garmin activity. Resume goes on.
- After Save, a summary card shows the session: matches, time, heart rate and kcal.
- At match end, START starts a rematch.
- Discard asks first, so one wrong press does not delete the session.
- A press too fast after a point is ignored, and the screen says "Too fast".
- On watches with a BACK button, a swipe right no longer undoes a point.
- Better layouts for watches with 390 and 416 pixel screens.
- Squash: the court page tells the server to pick the box, then to switch box.
- "What's new" at the end of the sport menu shows the changes of this version.
- Padel: point names 0-15-30-40 are now the default. 0-5-3-4 is still in the options.
- Fix: who serves after a tiebreak.
- Fix: a new match no longer shows the timeline and stats of the last one.
- Fix: at 10-10 and later in squash the banner says "Win by 2" (no wrong score).

## 0.12.0
- New look: the store name is now "Rally – Score Keeper", with a new icon and new store pictures.
- New art in the win scenes: a real volleyball with panels and light, padel and badminton rackets with more detail.
- Fix: the Momentum page writes the percent the right way for each language (54% in English).

## 0.11.0
- Faster: menus open and scroll with less lag, and the score screen does less work per frame.
- Fix: the Momentum page now updates after an undo.

## 0.10.0
- Rally now runs on 49 watches: new round AMOLED models from Forerunner, Venu, vivoactive, fenix, epix, Instinct AMOLED, MARQ, Approach, D2 and Descent.

## 0.9.0
- The start menu ends with the Rally name and the app version, so you can see which version is on your watch.

## 0.8.0
- Padel: a BREAK POINT banner when the receiver can win the game. No more GAME POINT banner on almost every point.
- Banners are shorter: the color shows whose point it is, so they are not cut in long languages.
- The big score is in the exact center of the screen.
- The "games" label sits above its number and no longer touches the line.

## 0.7.0
- New languages: Français, Deutsch, Italiano, Nederlands, Español, Русский (with English and Türkçe).
- New menus: icons, the live score in the title, a switch for animations. Menus open at once, no slide.
- Every point flies in a new way (arc, drive, curve, lob) and lands with a ring, a burst or a ripple.
- When they win a game or set, a calm scene plays. A lost match ends with a quiet scene, no confetti.
- Shorter start animation (2 s, any key skips it).
- Fix: the serve picker hint now says UP = them, DOWN = us.

## 0.6.0
- Now on more watches: Forerunner 965, 970 and 570 47mm, fēnix 8 / 8 Pro / 9 47mm and 51mm, fēnix 9 Pro 47mm,
  epix Pro (Gen 2) 51mm, D2 Mach 2 / Mach 2 Pro, Descent Mk3i 51mm, MARQ (Gen 3), and their tactix and quatix twins.

## 0.5.0
- New app icon: a ball with the orange and blue score arcs of the score page.

## 0.4.0
- Us at the bottom, them at the top, like the court seen from our side. DOWN = +1 us, UP = +1 them
  (score rows, button arcs, serve picker and the win scenes all follow).
- Court page: the court of the sport from above, who serves, from which side, and the target box.
  The serve plays again and again. Padel shows all four players and the glass; golden point says the receivers pick.
- Court page redesign: the server's own box has a moving dashed edge and an "S" badge, a thick arrow
  draws in from the server to the target box, partners and the receiver are faint marks.
  Each serve the view moves in a little toward the target box, and the box flashes when the ball lands.
- Momentum page: lead after every point, marks at game and set ends, share of points won.
- Stats page: heart rate with a beating heart, kcal, match time, time per point, longest run, padel breaks.
- Three new win scenes: duel on a top-down court, slow motion hit (feathers float in badminton,
  fuzz and string waves in padel, sand in volleyball), court in perspective with net, racket and padel glass.
- All animations are slower and calmer. The intro is longer and fades out; the menu title fits.

## 0.3.0
- Win animations: a game or set win plays one of 10 scenes in random order (never the same twice in a row):
  smash into the glass, back glass bounce (padel) / feather rain (badminton) / spike into sand (volleyball),
  net cord, top-down rally, lob, three bounces, zoom and burst, comet around the bezel, racket spin, fireworks.
- Won match: trophy with light rays, then confetti on the result screen.
- Every point: a small ball flies from the button to the score, a ring shows where it lands.
- Match point: the bezel glows in the color of the side that can win.
- Score card slides in after the scene; "Change ends" shows during the scene too.
- Opening scene: the ball of the last sport bounces, a racket hits it, RALLY pops in. Any key skips it.
- Sport menu shows each sport's ball; the serve screen has a ball going between US and THEM.
- Vector art only (no bitmaps): shaded padel ball, volleyball, shuttle, rackets, feathers, trophy.
- Menu: "Animations" on / off (saved). Off: no scenes, no intro, no extra frames.
- Scenes never block a key: a new point or undo stops them. Frames run only while something moves.

## 0.2.0
- One activity, many matches: new match after a match, saved only on Save. Matches won / lost on screen and in FIT.
- Padel options: golden point, star point, best of 1, super tiebreak to 10, score style 0-15-30-40.
- Badminton options: 21 / 15 / 11 points, best of 1. Volleyball: best of 3.
- Choose the first server before each match; "Change server" in the menu.
- Fixed: server after a tiebreak, volleyball first server of a set, "− point" could change older games.
- Banners say whose point it is; tiebreak rule, deuce help, change ends, badminton interval, serve side R / L.
- Game / set card, match result with today's matches.
- Bezel arcs next to the buttons; blue US / orange THEM colors.
- Vibration patterns per event (pulse by pulse, Forerunner has no patterns in one call); 600 ms double-press guard.
- Touch never scores: behaviors count only after a real key press. "Tap to score" removed.
- The whole session is saved after every point; "Continue" restores it.

## 0.1.0
- Score keeper for padel, badminton and volleyball. Records the activity (FIT sport and sub sport).
- Padel: our count 0-5-3-4 (0/15/30/40), deuce and advantage, tie-break at 6-6, best of 3 sets.
- Badminton: 21 points, 2 clear, cap 30. Volleyball: 25 points, 15 in the 5th set, best of 5.
- Buttons: UP us +1, DOWN them +1, BACK undo, hold BACK swap last point, START pause menu.
- Screens: score, match, stats. Result screen at the end.
- Score saved as FIT developer fields (Garmin Connect).
- Turkish and English.
