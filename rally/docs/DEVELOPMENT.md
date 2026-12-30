# Rally development

Notes for people who build and release Rally. The user guide is in [../README.md](../README.md).

## Release and devices
- One tag per app release: `rally-v0.1.0`. `make package` takes the version from the tag.
- Release is automatic (`.github/workflows/release-rally.yml`). It runs every Monday at 06:17 UTC. A merge does
  not release at once. Contributors add their lines under `## Unreleased` in `rally/CHANGELOG.md` in their pull
  request. CI takes the next minor version, builds the `.iq`, moves the lines under the new version, commits,
  tags `rally-vX.Y.0`, makes a GitHub release and uploads to the Connect IQ Store (`tools/ciq_store.py`).
  No lines under `## Unreleased` means no release.
  A change without a changelog line can be merged at any time: it ships with the next release.
  The unit tests run in CI before a release. If one fails, nothing is released.
- Release now: `gh workflow run release-rally.yml`. It does the same as the Monday run.
- Stop the Monday releases: `gh variable set RELEASE_HOLD --body true`. Start them again:
  `gh variable delete RELEASE_HOLD`. A manual run ignores this variable.
- Store listing (`rally/store`: `screens`, `description.md`, `title.txt`, `cover.png`, `hero.png`): a release updates
  it when one of these files changed since the last release. To update it from main without waiting:
  `gh workflow run release-rally.yml -f listing=true`. This also makes a release if there are lines under
  `## Unreleased`.
- If main moves while a release builds, the run fails before anything is published. Start it again by hand, or
  wait for the next Monday. If only the GitHub release step failed, the next run finishes that
  version, if there are no new lines under `## Unreleased`.
- GitHub turns off schedules in a public repo after 60 days with no repo activity. Turn it on again:
  `gh workflow enable release-rally.yml`.
- Checks: `check.yml` runs `make check` on every pull request, with no secrets. `build.yml` compiles main and runs
  the unit tests after
  a push. To build and test a pull request, read its diff first, then run `gh workflow run build.yml -f pr=<number>`.
  The result shows as the status `build` on the pull request.
- If the store upload fails, CI opens an issue: upload the `.iq` from the release by hand.
- One-time CI setup: run `tools/setup_ci.sh` in your own terminal (needs `gh auth login`). It sets the secrets
  `CIQ_DEVICES`, `CIQ_SIM_*_1` and `CIQ_SIM_*_2` (one watch per screen size for the unit tests),
  `CIQ_DEVELOPER_KEY`, `GARMIN_USERNAME`, `GARMIN_PASSWORD` (account without two-step
  verification) and the variable `CIQ_STORE_APP_ID` (store app UUID from the dashboard URL; not set means no
  store upload). `CIQ_DEVICES` holds the `compiler.json` of every product in `rally/manifest.xml`: CI only
  builds, and these files give the same `.prg` bytes as the full device folder. Never commit device files:
  the Garmin developer agreement does not allow to host them.
- New device: add it to `rally/manifest.xml`, run `tools/setup_ci.sh` again (else the CI build fails),
  then check it: `make build test DEVICE=<id>` and `make screens DEVICE=<id>` (look at every page).
  `tools/screens.sh` finds the watch screen by the bezel of the device picture (`tools/find_screen.py`).
  Launcher icon: 65x65 in `rally/res/base`; devices with another size (38, 54, 56, 60, 70: see `launcherIcon`
  in the device `compiler.json`) use `rally/res/icon<size>`, listed in the three `.jungle` files.
  `tools/render_store_art.sh` renders all sizes from `rally/store/launcher.svg` (38 without the dots).
- Stress test: `make stress DEVICE=<id>` (start the simulator first). The real app plays all sports by itself
  for about a minute with random presses. It must print `STRESS end`. Run it after changes in drawing, timers
  or recording: it finds errors that Monkey C can not catch (null, stack overflow, too many timers).
  CI does not run it: it needs the Garmin font files.
- Limits to keep in mind: a watch allows 3 timers at a time and the stack is small. Do not make pictures or
  call deep vector code inside the score pages (see `gSprDefer` in `Art.mc`).
- README GIFs: `make anims` builds `rally/anims.jungle` (animation mode in `source/Screens.mc`, no vibration)
  and `tools/anims.sh` records the simulator with ffmpeg into `rally/docs/anims`. Needs ffmpeg and ImageMagick.
