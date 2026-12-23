#!/usr/bin/env bash
# Run the unit tests of an app in the Connect IQ simulator, without a screen.
# Usage: SDK=... tools/ci_test.sh PRG DEVICE   (PRG is a build with monkeyc --unit-test)
# Exit code 0 only if at least one test ran and all tests passed.
# Needs Xvfb. The simulator must not be open already: it always uses local port 1234.
set -euo pipefail

[ $# -eq 2 ] || { sed -n '2,5p' "$0" >&2; exit 2; }
PRG=$1 DEVICE=$2
SDK=${SDK:?SDK path needed}
TIMEOUT=${TIMEOUT:-180}           # seconds for all tests
PORT=1234
TMP=$(mktemp -d)
pids=()
# Stop only what this script started. The simulator can hang, so use kill -9.
cleanup() { for p in "${pids[@]}"; do kill -9 "$p" 2>/dev/null || true; done; wait 2>/dev/null || true; rm -rf "$TMP"; }
trap cleanup EXIT

die() { echo "ERROR: $*" >&2; exit 1; }
listening() { ss -ltn "sport = :$PORT" | grep -q LISTEN; }
alive() { kill -0 "$1" 2>/dev/null; }

[ -f "$PRG" ] || die "$PRG not found"
command -v Xvfb >/dev/null || die "Xvfb not found"
! listening || die "port $PORT is in use. Close the open simulator, then run this again."

# Xvfb picks a free display number and writes it to the file when it is ready
Xvfb -displayfd 3 -screen 0 1280x1024x24 -nolisten tcp 3>"$TMP/display" >"$TMP/xvfb.log" 2>&1 & xvfb=$!; pids+=("$xvfb")
for _ in $(seq 60); do [ -s "$TMP/display" ] || ! alive "$xvfb" && break; sleep 0.5; done
[ -s "$TMP/display" ] || { cat "$TMP/xvfb.log" >&2; die "Xvfb did not start"; }

env -u WAYLAND_DISPLAY DISPLAY=":$(cat "$TMP/display")" GDK_BACKEND=x11 \
  "$SDK/bin/simulator" >"$TMP/simulator.log" 2>&1 & sim=$!; pids+=("$sim")
for _ in $(seq 120); do listening || ! alive "$sim" && break; sleep 0.5; done
alive "$sim" && listening || { cat "$TMP/simulator.log" >&2; die "the simulator did not start"; }

# The exit code of monkeydo is 1 even when all tests pass, so only the last line of its output counts:
# PASSED (passed=74, failed=0, errors=0)
code=0
timeout -k 5 "$TIMEOUT" "$SDK/bin/monkeydo" "$PRG" "$DEVICE" -t >"$TMP/tests.log" 2>&1 </dev/null || code=$?
last=$(tr -d '\r' <"$TMP/tests.log" | sed '/^[[:space:]]*$/d' | tail -1)
if [[ $code -ne 124 && $code -ne 137 && $last =~ ^PASSED\ \(passed=[1-9][0-9]*,\ failed=0,\ errors=0\)$ ]]; then
  echo "$DEVICE: $last"
  exit 0
fi
cat "$TMP/tests.log"
[[ $code -ne 124 && $code -ne 137 ]] || die "no result after $TIMEOUT seconds"
alive "$sim" || die "the simulator crashed"
[[ $last == FAILED* ]] || die "no test ran"
die "$last"
