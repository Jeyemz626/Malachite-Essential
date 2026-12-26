#!/usr/bin/env bash
set -euo pipefail

MALACHITE_PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_SERVICE_SOURCE="$MALACHITE_PROJECT_ROOT/android/kernelsu-next/service.sh"
MALACHITE_TEST_ROOT="$(mktemp -d)"
MALACHITE_TEST_RUNNER=""

malachite_test_cleanup() {
    if [ -n "$MALACHITE_TEST_RUNNER" ]; then
        kill "$MALACHITE_TEST_RUNNER" 2>/dev/null || true
        wait "$MALACHITE_TEST_RUNNER" 2>/dev/null || true
    fi
    rm -rf -- "$MALACHITE_TEST_ROOT"
}
trap malachite_test_cleanup EXIT

MALACHITE_TEST_MODULE="$MALACHITE_TEST_ROOT/nees_malachite_essential_backend"
MALACHITE_TEST_STATE="$MALACHITE_TEST_ROOT/state"
MALACHITE_TEST_BOOT_ID="$MALACHITE_TEST_ROOT/boot_id"
mkdir -p "$MALACHITE_TEST_MODULE" "$MALACHITE_TEST_STATE/watchdog.lock"

sed \
    -e "s|MALACHITE_ROOT=/data/adb/malachite-essential|MALACHITE_ROOT=$MALACHITE_TEST_STATE|" \
    -e "s|/proc/sys/kernel/random/boot_id|$MALACHITE_TEST_BOOT_ID|" \
    "$MALACHITE_SERVICE_SOURCE" >"$MALACHITE_TEST_MODULE/service.sh"
chmod 0755 "$MALACHITE_TEST_MODULE/service.sh"
printf '%s\n' 'current-test-boot' >"$MALACHITE_TEST_BOOT_ID"

# Reproduce the field failure: a stale lock from the previous boot contains
# the same numeric PID assigned to the newly launched service process.
(
    printf '%s\n' "$BASHPID" >"$MALACHITE_TEST_STATE/watchdog.lock/pid"
    printf '%s\n' 'previous-test-boot' >"$MALACHITE_TEST_STATE/watchdog.lock/boot_id"
    exec bash "$MALACHITE_TEST_MODULE/service.sh"
) &
MALACHITE_TEST_RUNNER=$!

MALACHITE_TEST_ATTEMPT=0
while [ "$MALACHITE_TEST_ATTEMPT" -lt 50 ]; do
    MALACHITE_TEST_ATTEMPT=$((MALACHITE_TEST_ATTEMPT + 1))
    MALACHITE_LOCK_PID="$(cat "$MALACHITE_TEST_STATE/watchdog.lock/pid" 2>/dev/null || true)"
    MALACHITE_LOCK_BOOT_ID="$(cat "$MALACHITE_TEST_STATE/watchdog.lock/boot_id" 2>/dev/null || true)"
    if [ "$MALACHITE_LOCK_PID" = "$MALACHITE_TEST_RUNNER" ] \
        && [ "$MALACHITE_LOCK_BOOT_ID" = 'current-test-boot' ]; then
        echo "WATCHDOG_PID_REUSE_TEST=PASS"
        exit 0
    fi
    sleep 0.02
done

echo "Watchdog did not reclaim a same-PID lock from the previous boot" >&2
exit 1
