#!/usr/bin/env bash
# One-time setup for .github/workflows/release-rally.yml. Run it in your own terminal from the repo root.
# It makes ci/devices.tar.gz.gpg with a random password and stores all CI secrets with the gh CLI.
# Run it again after you add a device to rally/manifest.xml (answer y to "Make ... again?").
# Nothing secret is printed or written to disk outside the encrypted file.
set -euo pipefail

# All products of the manifest. CI only builds, so it needs only compiler.json of each device
# (same .prg bytes as with the full device folder, and 4 KB instead of 27 MB).
MANIFEST=${MANIFEST:-rally/manifest.xml}
DEV_DIR=${DEV_DIR:-$HOME/.Garmin/ConnectIQ/Devices}
KEY=${KEY:-$HOME/.Garmin/developer_key.der}
OUT=ci/devices.tar.gz.gpg

die() { echo "ERROR: $*" >&2; exit 1; }
ask() { local a; read -r -p "$1 [y/N] " a; [[ $a == [yY]* ]]; }
has_secret() { gh secret list --json name -q '.[].name' | grep -qx "$1"; }
# Ask before overwriting a secret that is already there
want() { ! has_secret "$1" || ask "$1 is already set. Replace it?"; }

cd "$(git rev-parse --show-toplevel)"
command -v gh >/dev/null || die "gh CLI not found. Install it (e.g. sudo apt install gh), then run: gh auth login"
gh auth status >/dev/null 2>&1 || die "gh is not logged in. Run: gh auth login"
command -v gpg >/dev/null || die "gpg not found"
mapfile -t DEVICES < <(grep -oP 'iq:product id="\K[^"]+' "$MANIFEST")
[ "${#DEVICES[@]}" -gt 0 ] || die "no products in $MANIFEST"
for d in "${DEVICES[@]}"; do
  [ -f "$DEV_DIR/$d/compiler.json" ] || die "$DEV_DIR/$d not found. Download the device in the SDK Manager"
done
echo "Devices (${#DEVICES[@]}): ${DEVICES[*]}"
[ -f "$KEY" ] || die "developer key $KEY not found"
echo "Repo: $(gh repo view --json nameWithOwner -q .nameWithOwner)"

# 1. Device files, encrypted with a random password that only goes into the secret
if [ ! -f "$OUT" ] || ! has_secret CIQ_DEVICES_PASS || ask "Make $OUT and CIQ_DEVICES_PASS again?"; then
  mkdir -p ci
  pass=$(openssl rand -base64 32)
  files=(); for d in "${DEVICES[@]}"; do files+=("$d/compiler.json"); done
  tar -czf - -C "$DEV_DIR" "${files[@]}" \
    | gpg -c --batch --yes --pinentry-mode loopback --passphrase-fd 3 -o "$OUT" 3<<<"$pass"
  printf %s "$pass" | gh secret set CIQ_DEVICES_PASS
  unset pass
  echo "OK  $OUT and CIQ_DEVICES_PASS"
fi

# 2. Developer key (base64, to sign the .iq in CI)
if want CIQ_DEVELOPER_KEY; then
  base64 -w0 "$KEY" | gh secret set CIQ_DEVELOPER_KEY
  echo "OK  CIQ_DEVELOPER_KEY"
fi

# 3. Garmin account (two-step verification must be off)
if ! has_secret GARMIN_USERNAME || ! has_secret GARMIN_PASSWORD || ask "Garmin account is already set. Replace it?"; then
  read -r -p "Garmin e-mail: " user
  read -r -s -p "Garmin password: " pw; echo
  [ -n "$user" ] && [ -n "$pw" ] || die "e-mail and password are needed"
  printf %s "$user" | gh secret set GARMIN_USERNAME
  printf %s "$pw" | gh secret set GARMIN_PASSWORD
  unset user pw
  echo "OK  GARMIN_USERNAME, GARMIN_PASSWORD"
fi

# 4. Store app id (from the dashboard URL). Empty = no store upload yet.
cur=$(gh variable list --json name,value -q '.[] | select(.name=="CIQ_STORE_APP_ID") | .value')
read -r -p "Store app UUID${cur:+ (now $cur)}, empty to keep/skip: " app
if [ -n "$app" ]; then
  [[ $app =~ ^[0-9a-fA-F-]{32,36}$ ]] || die "this does not look like a UUID"
  gh variable set CIQ_STORE_APP_ID --body "$app"
  echo "OK  CIQ_STORE_APP_ID"
fi

echo
echo "Done. Next: commit and push $OUT (it is encrypted, it is safe in git)."
