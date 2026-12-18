# Garmin Connect IQ apps

Connect IQ apps for Garmin watches (SDK 9.3.1). Each app lives in its own folder with its own README.

| App | Type | Status |
|---|---|---|
| [`rally/`](rally/README.md) | Device app: score keeper for padel, tennis, squash, badminton, volleyball. Records its own activity. 49 watches. | In the [store](https://apps.garmin.com/apps/1584f0df-8dd7-4cbe-99c4-7f12a4d83dba) |
| `hayalet/` | Data field: ghost runner inside the native Run. | planned |

---

## Setup
- Connect IQ SDK and the devices of `rally/manifest.xml` through the SDK Manager (at least `fr965`).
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
- Each app has its own tags (`rally-vX.Y.Z`), changelog and release flow. See the app README.

## License

[MIT](LICENSE)
