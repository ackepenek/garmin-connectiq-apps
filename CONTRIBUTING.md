# Contributing

Thank you for your help! Simple English is fine here.

## Ways to help
- **Report a bug**: open an issue with your watch model, the app version and the steps.
- **Fix a translation**: edit `rally/res/lang/<code>/strings/strings.xml`. You do not need the SDK for this.
- **Test on your watch**: the simulator does not show everything.
- **Write code**: for a small fix, open a pull request. For a new sport, a new screen or a big change, open an
  issue first, so you do not work for nothing.

## Set up
1. Install Java 17 and the [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/). It needs a free
   Garmin account. Download SDK 9.3.1 and at least the device `fr965`.
2. Make your own developer key. It is only for your builds. Never commit it.
   ```
   openssl genrsa 4096 | openssl pkcs8 -topk8 -nocrypt -outform DER -out ~/.Garmin/developer_key.der
   ```
3. Build and test:
   ```
   make check     # static checks, no SDK needed
   make build     # DEVICE=fr965 is the default
   make test      # start the simulator first: <sdk>/bin/connectiq
   make run
   ```
   The default SDK path in the `Makefile` is for Linux. For another place: `make build SDK=/path/to/sdk`.

To try it on a watch, build it for your model (`make build DEVICE=<id>`), connect the watch with USB and copy
`rally/bin/rally.prg` to `GARMIN/APPS`.

## Where things are
- `rally/source/Match.mc`: the scoring rules. The tests are in `MatchTest.mc`.
- `rally/source/ScoreView.mc`, `Pages.mc`, `Layout.mc`: the screens. `Fx.mc` and `Art.mc`: the win animations.
- `rally/res`: texts, translations and icons.
- [`rally/docs/DEVELOPMENT.md`](rally/docs/DEVELOPMENT.md): new devices, icons, store pictures, releases.

## Pull requests
- Fork the repo, make a branch, and keep one topic per pull request.
- A change in the scoring rules needs a unit test and a link to the official rule.
- A new text goes into `res/base` and into every language. If you do not speak a language, use your best
  translation and say so in the pull request. Is the text the same as in English? Then leave it out of that
  language and add its id to `rally/same_as_english.txt`.
- A new device needs a screenshot of every page in the simulator.
- A change in the app needs a changelog line. See below.
- Do not commit files of the Garmin SDK or device files. Their license does not allow it.
- Use only pictures and code that you made, or that have a license that fits MIT. Say where they come from.
- You can use AI tools, but you must understand and test what you send.

## The changelog line
If you change the app (code, texts, icons or the device list), add a line under `## Unreleased` in
`rally/CHANGELOG.md`:
```
- Padel: the serve side is now easier to see on small watches.
```
- Say what a watch user will notice, not how the code works. Use simple English.
- Put the important part first and keep it short. The limit is 200 characters. The watch shows the first 3 lines
  of a release, and only about 50 characters of each.
- Do not change the sections of released versions.
- To check it, commit your work and run `python3 tools/check_changelog.py main`.

The line goes into the release notes on GitHub, in the Garmin store and on the watch. The maintainer may edit it.

If a user will notice nothing (for example, you only cleaned up code), say so in the pull request. The maintainer
then adds the label `no-changelog`, and you do not need a line. A change in docs or tests only needs no line and
no label.

## What happens next
The `check` workflow runs on your pull request. For your first one, the maintainer may have to start it. The
maintainer then reads the change and starts the full build, because the Garmin device files are not public.
This is a hobby project, so an answer can take some days.

A merged change ships in the next weekly release. You do not need to do anything for it.

## License
Your contribution is under the [MIT license](LICENSE) of this repo.
Please follow the [code of conduct](CODE_OF_CONDUCT.md).
