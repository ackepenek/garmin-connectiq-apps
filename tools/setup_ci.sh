#!/usr/bin/env bash
# One-time setup for release-rally.yml and build.yml in .github/workflows. Run it in your own terminal from the repo root.
# It stores all CI secrets with the gh CLI. Nothing secret is printed or written to disk.
# Run it again after you add a device to rally/manifest.xml (answer y to "CIQ_DEVICES ... Replace it?").
# The device files are a secret, not a file in git: the Garmin developer agreement does not allow to host them.
set -euo pipefail

# All products of the manifest. CI only builds, so it needs only compiler.json of each device
# (same .prg bytes as with the full device folder, and 4 KB instead of 27 MB).
MANIFEST=${MANIFEST:-rally/manifest.xml}
DEV_DIR=${DEV_DIR:-$HOME/.Garmin/ConnectIQ/Devices}
KEY=${KEY:-$HOME/.Garmin/developer_key.der}
# The unit tests run in the simulator with one watch per screen size (device:secret name). The same list as in build.yml.
# release-rally.yml uses only the first one.
SIM_DEVICES=(approachs50:CIQ_SIM_DEVICE fr265:CIQ_SIM_FR265 venu3:CIQ_SIM_VENU3 fenix9pro51mm:CIQ_SIM_FENIX9PRO51MM)

die() { echo "ERROR: $*" >&2; exit 1; }
ask() { local a; read -r -p "$1 [y/N] " a; [[ $a == [yY]* ]]; }
has_secret() { gh secret list --json name -q '.[].name' | grep -qx "$1"; }
# Ask before overwriting a secret that is already there
want() { ! has_secret "$1" || ask "$1 is already set. Replace it?"; }

cd "$(git rev-parse --show-toplevel)"
command -v gh >/dev/null || die "gh CLI not found. Install it (e.g. sudo apt install gh), then run: gh auth login"
gh auth status >/dev/null 2>&1 || die "gh is not logged in. Run: gh auth login"
mapfile -t DEVICES < <(grep -oP 'iq:product id="\K[^"]+' "$MANIFEST")
[ "${#DEVICES[@]}" -gt 0 ] || die "no products in $MANIFEST"
for d in "${DEVICES[@]}"; do
  [ -f "$DEV_DIR/$d/compiler.json" ] || die "$DEV_DIR/$d not found. Download the device in the SDK Manager"
done
echo "Devices (${#DEVICES[@]}): ${DEVICES[*]}"
[ -f "$KEY" ] || die "developer key $KEY not found"
echo "Repo: $(gh repo view --json nameWithOwner -q .nameWithOwner)"

# 1. Device files as one base64 secret (the limit of a GitHub secret is 48 KB; 49 devices are about 11 KB)
if want CIQ_DEVICES; then
  files=(); for d in "${DEVICES[@]}"; do files+=("$d/compiler.json"); done
  b64=$(tar -cf - -C "$DEV_DIR" "${files[@]}" | gzip -9 | base64 -w0)
  [ "${#b64}" -lt 48000 ] || die "the device files are too big for one secret (${#b64} bytes)"
  printf %s "$b64" | gh secret set CIQ_DEVICES
  echo "OK  CIQ_DEVICES"
fi

# 2. More files of the test devices, only for the simulator: about 52 KB each, so two secrets per device.
# The simulator needs a device picture too, but any picture works: use an own 1x1 PNG, not the one of Garmin.
for entry in "${SIM_DEVICES[@]}"; do
  d=${entry%%:*} name=${entry#*:}
  want "${name}_1" || continue
  pic=$(mktemp -d); mkdir "$pic/$d"
  echo iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg== \
    | base64 -d > "$pic/$d/device.png"
  b64=$(tar -cf - -C "$DEV_DIR" "$d/simulator.json" "$d/$d.bin" -C "$pic" "$d/device.png" \
    | xz -9e | base64 -w0)
  rm -r "$pic"
  half=$(((${#b64} + 1) / 2))
  [ "$half" -lt 48000 ] || die "the files of $d are too big for two secrets (${#b64} bytes)"
  printf %s "${b64:0:half}" | gh secret set "${name}_1"
  printf %s "${b64:half}" | gh secret set "${name}_2"
  echo "OK  ${name}_1, ${name}_2 ($d)"
done

# 3. Developer key (base64, to sign the .iq in CI)
if want CIQ_DEVELOPER_KEY; then
  base64 -w0 "$KEY" | gh secret set CIQ_DEVELOPER_KEY
  echo "OK  CIQ_DEVELOPER_KEY"
fi

# 4. Garmin account (two-step verification must be off)
if ! has_secret GARMIN_USERNAME || ! has_secret GARMIN_PASSWORD || ask "Garmin account is already set. Replace it?"; then
  read -r -p "Garmin e-mail: " user
  read -r -s -p "Garmin password: " pw; echo
  [ -n "$user" ] && [ -n "$pw" ] || die "e-mail and password are needed"
  printf %s "$user" | gh secret set GARMIN_USERNAME
  printf %s "$pw" | gh secret set GARMIN_PASSWORD
  unset user pw
  echo "OK  GARMIN_USERNAME, GARMIN_PASSWORD"
fi

# 5. Store app id (from the dashboard URL). Empty = no store upload yet.
cur=$(gh variable list --json name,value -q '.[] | select(.name=="CIQ_STORE_APP_ID") | .value')
read -r -p "Store app UUID${cur:+ (now $cur)}, empty to keep/skip: " app
if [ -n "$app" ]; then
  [[ $app =~ ^[0-9a-fA-F-]{32,36}$ ]] || die "this does not look like a UUID"
  gh variable set CIQ_STORE_APP_ID --body "$app"
  echo "OK  CIQ_STORE_APP_ID"
fi

echo
echo "Done."
