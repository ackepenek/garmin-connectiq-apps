# Rally development

Notes for people who build and release Rally. The user guide is in [../README.md](../README.md).

## Release and devices
- One tag per app release: `rally-v0.1.0`. `make package` takes the version from the tag.
- Release is automatic (`.github/workflows/release-rally.yml`). Add lines under `## Unreleased` in
  `rally/CHANGELOG.md` and push to main. CI takes the next minor version, builds the `.iq`, moves the
  lines under the new version, commits, tags `rally-vX.Y.0`, makes a GitHub release and uploads to the
  Connect IQ Store (`tools/ciq_store.py`). No lines under `## Unreleased` means no release.
  Run `make test` before you push: CI does not run the tests (they need the simulator). `make test` first
  checks that no `strings.xml` has the same string id twice.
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
  Launcher icon: 65x65 in `rally/res/base`; devices with another size (38, 54, 56, 60, 70: see `launcherIcon`
  in the device `compiler.json`) use `rally/res/icon<size>`, listed in the three `.jungle` files.
  `tools/render_store_art.sh` renders all sizes from `rally/store/launcher.svg` (38 without the dots).
- README GIFs: `make anims` builds `rally/anims.jungle` (animation mode in `source/Screens.mc`, no vibration)
  and `tools/anims.sh` records the simulator with ffmpeg into `rally/docs/anims`. Needs ffmpeg and ImageMagick.
