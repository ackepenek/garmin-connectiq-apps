# Garmin Forerunner 965 apps

Connect IQ apps for the Forerunner 965 (SDK 9.3.1).

| App | Type | Status |
|---|---|---|
| `rally/` | Device app: score keeper for padel, badminton, volleyball. Records its own activity. | v0.1 |
| `hayalet/` | Data field: ghost runner inside the native Run. | planned |

## Setup
- Connect IQ SDK and the `fr965` device through the SDK Manager.
- A developer key at `~/.Garmin/developer_key.der`. Never commit it. Keep a backup: without the same key you cannot update an app in the store.

## Commands
```
make build            # build rally for fr965
make test             # unit tests (simulator must run: connectiq)
make run              # run in the simulator
make package          # store package: dist/rally-<version>.iq
make build APP=hayalet
```

## Versions
- One tag per app release: `rally-v0.1.0`. `make package` takes the version from the tag.
- Write changes in `<app>/CHANGELOG.md` before you tag.
- Release: update CHANGELOG, commit, `git tag rally-v0.2.0`, `make package`, push with tags.
