#!/system/bin/sh

MODDIR=${0%/*}
MALACHITE_ROOT=/data/adb/malachite-essential
MALACHITE_WATCHDOG_LOCK="$MALACHITE_ROOT/watchdog.lock"
MALACHITE_WATCHDOG_PID="$(cat "$MALACHITE_ROOT/watchdog.pid" 2>/dev/null)"
MALACHITE_PACKAGE=com.jeyemz.malachite.essential
MALACHITE_NATIVE_MODE=0
[ -f "$MODDIR/rom-native-mode" ] && MALACHITE_NATIVE_MODE=1

case "$MALACHITE_WATCHDOG_PID" in
    ''|*[!0-9]*) ;;
    *) kill "$MALACHITE_WATCHDOG_PID" 2>/dev/null ;;
esac

for MALACHITE_PROCESS_NAME in malachite_daemon malachite_essentiald; do
    for MALACHITE_PID in $(pidof "$MALACHITE_PROCESS_NAME" 2>/dev/null); do
        kill "$MALACHITE_PID" 2>/dev/null
    done
done
sleep 1
for MALACHITE_PROCESS_NAME in malachite_daemon malachite_essentiald; do
    for MALACHITE_PID in $(pidof "$MALACHITE_PROCESS_NAME" 2>/dev/null); do
        kill -9 "$MALACHITE_PID" 2>/dev/null
    done
done

# Undo any active charging/bypass overrides so the phone charges normally after uninstall.
P=/sys/class/power_supply/battery
[ -w "$P/input_suspend" ] && echo 0 > "$P/input_suspend" 2>/dev/null
[ -w "$P/smart_chg" ] && echo 2 > "$P/smart_chg" 2>/dev/null
[ -w "$P/bypass_charging" ] && echo 0 > "$P/bypass_charging" 2>/dev/null
[ -w "$P/bypass_charge" ] && echo 0 > "$P/bypass_charge" 2>/dev/null

F=/sys/class/power_supply/primary_chg/constant_charge_current
[ -w "$F" ] && [ "$(cat "$F" 2>/dev/null)" -le 350 ] 2>/dev/null && echo 1000 > "$F" 2>/dev/null || true

rm -f "$MALACHITE_ROOT/watchdog.pid" "$MALACHITE_WATCHDOG_LOCK/pid" "$MALACHITE_WATCHDOG_LOCK/boot_id"
rmdir "$MALACHITE_WATCHDOG_LOCK" 2>/dev/null
rm -f "$MALACHITE_ROOT/bin/malachite_daemon" "$MALACHITE_ROOT/bin/malachite_ctl"
rmdir "$MALACHITE_ROOT/bin" 2>/dev/null
rm -f "$MALACHITE_ROOT/backend.log" "$MALACHITE_ROOT/backend.log.1"

if [ "$MALACHITE_NATIVE_MODE" -eq 1 ]; then
    # The module APK is an Android package-manager update over the matching ROM
    # system app. Revert only that update, keep package data, and return daemon
    # ownership to init. The native state directory is never removed.
    /system/bin/cmd package uninstall-system-updates "$MALACHITE_PACKAGE" \
        >"$MALACHITE_ROOT/native-app-rollback.log" 2>&1 || true
    /system/bin/pm enable --user 0 "$MALACHITE_PACKAGE" >/dev/null 2>&1 || true
    for MALACHITE_NATIVE_SERVICE in malachite_daemon malachite_essentiald; do
        if [ -n "$(getprop "init.svc.$MALACHITE_NATIVE_SERVICE" 2>/dev/null)" ]; then
            /system/bin/setprop ctl.start "$MALACHITE_NATIVE_SERVICE" 2>/dev/null || true
        fi
    done
fi

# Standalone installations keep state.conf and the ordinary Android app so
# removing the root module does not erase user data. The app can be uninstalled
# normally from Android.
exit 0
