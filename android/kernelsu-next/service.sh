#!/system/bin/sh

MODDIR=${0%/*}
MALACHITE_ROOT=/data/adb/malachite-essential
MALACHITE_NATIVE_STATE_ROOT=/data/system/malachite-essential
MALACHITE_DAEMON="$MODDIR/bin/malachite_daemon"
MALACHITE_LOG="$MALACHITE_ROOT/backend.log"
MALACHITE_LOG_OLD="$MALACHITE_ROOT/backend.log.1"
MALACHITE_WATCHDOG_PID="$MALACHITE_ROOT/watchdog.pid"
MALACHITE_WATCHDOG_LOCK="$MALACHITE_ROOT/watchdog.lock"
MALACHITE_WATCHDOG_BOOT_ID="$MALACHITE_WATCHDOG_LOCK/boot_id"
MALACHITE_SERVICE_PATH="$MODDIR/service.sh"
MALACHITE_CURRENT_BOOT_ID="$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
MALACHITE_PACKAGE=com.jeyemz.malachite.essential

export MALACHITE_REVERSE_IPC=1
export MALACHITE_LOOPBACK_IPC=1

malachite_native_backend_present() {
    [ -f "$MODDIR/rom-native-mode" ] && return 0

    for MALACHITE_NATIVE_BINARY in \
        /product/bin/malachite_daemon \
        /system_ext/bin/malachite_daemon \
        /system/bin/malachite_daemon \
        /vendor/bin/malachite_daemon \
        /odm/bin/malachite_daemon; do
        [ -x "$MALACHITE_NATIVE_BINARY" ] && return 0
    done

    for MALACHITE_NATIVE_SERVICE in malachite_daemon malachite_essentiald; do
        [ -n "$(getprop "init.svc.$MALACHITE_NATIVE_SERVICE" 2>/dev/null)" ] && return 0
    done
    return 1
}

MALACHITE_NATIVE_MODE=0
if malachite_native_backend_present; then
    MALACHITE_NATIVE_MODE=1
    export MALACHITE_STATE_DIR="$MALACHITE_NATIVE_STATE_ROOT"
else
    export MALACHITE_STATE_DIR="$MALACHITE_ROOT"
fi

umask 077
mkdir -p "$MALACHITE_ROOT"
chmod 0700 "$MALACHITE_ROOT" 2>/dev/null
if [ "$MALACHITE_NATIVE_MODE" -eq 1 ]; then
    mkdir -p "$MALACHITE_NATIVE_STATE_ROOT"
    chmod 0700 "$MALACHITE_NATIVE_STATE_ROOT" 2>/dev/null
    /system/bin/restorecon -RF "$MALACHITE_NATIVE_STATE_ROOT" 2>/dev/null || \
        /system/bin/restorecon -R "$MALACHITE_NATIVE_STATE_ROOT" 2>/dev/null || true
fi

MALACHITE_LOG_BYTES=0
if [ -f "$MALACHITE_LOG" ]; then
    MALACHITE_LOG_BYTES="$(wc -c <"$MALACHITE_LOG" 2>/dev/null)"
fi
case "$MALACHITE_LOG_BYTES" in
    ''|*[!0-9]*) ;;
    *)
        if [ "$MALACHITE_LOG_BYTES" -gt 1048576 ]; then
            mv -f "$MALACHITE_LOG" "$MALACHITE_LOG_OLD"
        fi
        ;;
esac

# mkdir is an atomic early-boot lock and prevents duplicate watchdog loops.
if ! mkdir "$MALACHITE_WATCHDOG_LOCK" 2>/dev/null; then
    MALACHITE_EXISTING_PID="$(cat "$MALACHITE_WATCHDOG_LOCK/pid" 2>/dev/null)"
    MALACHITE_EXISTING_BOOT_ID="$(cat "$MALACHITE_WATCHDOG_BOOT_ID" 2>/dev/null)"
    MALACHITE_EXISTING_CMDLINE=""
    if [ -n "$MALACHITE_CURRENT_BOOT_ID" ] \
        && [ "$MALACHITE_EXISTING_BOOT_ID" = "$MALACHITE_CURRENT_BOOT_ID" ] \
        && [ "$MALACHITE_EXISTING_PID" != "$$" ] \
        && kill -0 "$MALACHITE_EXISTING_PID" 2>/dev/null; then
        MALACHITE_EXISTING_CMDLINE="$(tr '\000' ' ' <"/proc/$MALACHITE_EXISTING_PID/cmdline" 2>/dev/null)"
    fi
    case "$MALACHITE_EXISTING_CMDLINE" in
        *"$MALACHITE_SERVICE_PATH"*) exit 0 ;;
    esac

    rm -f "$MALACHITE_WATCHDOG_LOCK/pid" "$MALACHITE_WATCHDOG_BOOT_ID"
    rmdir "$MALACHITE_WATCHDOG_LOCK" 2>/dev/null || exit 0
    mkdir "$MALACHITE_WATCHDOG_LOCK" 2>/dev/null || exit 0
fi

printf '%s\n' "$$" >"$MALACHITE_WATCHDOG_PID"
printf '%s\n' "$$" >"$MALACHITE_WATCHDOG_LOCK/pid"
printf '%s\n' "$MALACHITE_CURRENT_BOOT_ID" >"$MALACHITE_WATCHDOG_BOOT_ID"

# Remove watchdogs left by older development packages of this same module.
for MALACHITE_PROC in /proc/[0-9]*; do
    MALACHITE_PID="${MALACHITE_PROC##*/}"
    [ "$MALACHITE_PID" = "$$" ] && continue
    MALACHITE_CMDLINE="$(tr '\000' ' ' <"$MALACHITE_PROC/cmdline" 2>/dev/null)"
    case "$MALACHITE_CMDLINE" in
        *"$MALACHITE_SERVICE_PATH"*)
            kill -9 "$MALACHITE_PID" 2>/dev/null
            ;;
    esac
done

malachite_cleanup() {
    MALACHITE_OWNER="$(cat "$MALACHITE_WATCHDOG_LOCK/pid" 2>/dev/null)"
    if [ "$MALACHITE_OWNER" = "$$" ]; then
        rm -f "$MALACHITE_WATCHDOG_PID" "$MALACHITE_WATCHDOG_LOCK/pid" "$MALACHITE_WATCHDOG_BOOT_ID"
        rmdir "$MALACHITE_WATCHDOG_LOCK" 2>/dev/null
    fi
}

trap malachite_cleanup EXIT
trap 'exit 0' HUP INT TERM

malachite_stop_native_services() {
    [ "$MALACHITE_NATIVE_MODE" -eq 1 ] || return 0

    for MALACHITE_NATIVE_SERVICE in malachite_daemon malachite_essentiald; do
        MALACHITE_NATIVE_STATE="$(getprop "init.svc.$MALACHITE_NATIVE_SERVICE" 2>/dev/null)"
        case "$MALACHITE_NATIVE_STATE" in
            ''|stopped) ;;
            *) /system/bin/setprop ctl.stop "$MALACHITE_NATIVE_SERVICE" 2>/dev/null || true ;;
        esac
    done

    MALACHITE_STOP_ATTEMPT=0
    while [ "$MALACHITE_STOP_ATTEMPT" -lt 10 ]; do
        MALACHITE_NATIVE_RUNNING=0
        for MALACHITE_NATIVE_SERVICE in malachite_daemon malachite_essentiald; do
            MALACHITE_NATIVE_STATE="$(getprop "init.svc.$MALACHITE_NATIVE_SERVICE" 2>/dev/null)"
            case "$MALACHITE_NATIVE_STATE" in
                starting|running|restarting|stopping) MALACHITE_NATIVE_RUNNING=1 ;;
            esac
        done
        [ "$MALACHITE_NATIVE_RUNNING" -eq 1 ] || return 0
        MALACHITE_STOP_ATTEMPT=$((MALACHITE_STOP_ATTEMPT + 1))
        sleep 1
    done
    return 1
}

malachite_kill_existing_daemons() {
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
}

malachite_resolve_app_uid() {
    MALACHITE_PACKAGE_ENTRY="$(/system/bin/pm list packages -U "$MALACHITE_PACKAGE" 2>/dev/null \
        | sed -n "s/^package:$MALACHITE_PACKAGE[[:space:]]*uid:\([0-9][0-9]*\).*$/\1/p" \
        | head -n 1)"
    case "$MALACHITE_PACKAGE_ENTRY" in
        ''|*[!0-9]*) ;;
        *)
            if [ "$MALACHITE_PACKAGE_ENTRY" -ge 10000 ] 2>/dev/null; then
                printf '%s\n' "$MALACHITE_PACKAGE_ENTRY"
                return 0
            fi
            ;;
    esac

    MALACHITE_PACKAGE_ENTRY="$(/system/bin/dumpsys package "$MALACHITE_PACKAGE" 2>/dev/null \
        | sed -n 's/.*userId=\([0-9][0-9]*\).*/\1/p' \
        | head -n 1)"
    case "$MALACHITE_PACKAGE_ENTRY" in
        ''|*[!0-9]*) return 1 ;;
        *)
            [ "$MALACHITE_PACKAGE_ENTRY" -ge 10000 ] 2>/dev/null || return 1
            printf '%s\n' "$MALACHITE_PACKAGE_ENTRY"
            ;;
    esac
}

# KernelSU/Magisk late-start scripts may run while framework/vendor services
# are still publishing their boot defaults. Start the backend only after the
# completed Android boot so every persisted Malachite setting wins that race.
while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; do
    sleep 1
done

if [ "$MALACHITE_NATIVE_MODE" -eq 1 ]; then
    echo "MALACHITE_MODULE_MODE rom_native_update state_dir=$MALACHITE_STATE_DIR" >>"$MALACHITE_LOG"
    while ! malachite_stop_native_services; do
        echo "MALACHITE_NATIVE_TAKEOVER_WAIT init_service_still_running" >>"$MALACHITE_LOG"
        sleep 2
    done
    echo "MALACHITE_NATIVE_TAKEOVER_READY init_service=stopped" >>"$MALACHITE_LOG"
else
    echo "MALACHITE_MODULE_MODE standalone state_dir=$MALACHITE_STATE_DIR" >>"$MALACHITE_LOG"
fi

# Start the daemon shipped by this module, never an old module or init-owned
# binary. Native init is stopped first so it cannot restart a competing daemon.
malachite_kill_existing_daemons

# Pin the daemon to the UID Android assigned to this exact APK. The daemon
# validates Unix peers with SO_PEERCRED and privileged-loopback peers against
# the kernel TCP table, so no app-to-root SELinux relaxation is required and no
# other ordinary application can issue hardware commands.
MALACHITE_UID_WAIT_LOGGED=0
while true; do
    MALACHITE_APP_UID="$(malachite_resolve_app_uid)"
    if [ -n "$MALACHITE_APP_UID" ]; then
        break
    fi
    if [ "$MALACHITE_UID_WAIT_LOGGED" -eq 0 ]; then
        echo "MALACHITE_MODULE_APP_UID_WAIT package=$MALACHITE_PACKAGE" >>"$MALACHITE_LOG"
        MALACHITE_UID_WAIT_LOGGED=1
    fi
    sleep 2
done
export MALACHITE_APP_UID
echo "MALACHITE_MODULE_APP_UID uid=$MALACHITE_APP_UID" >>"$MALACHITE_LOG"

while true; do
    if [ "$MALACHITE_NATIVE_MODE" -eq 1 ] && ! malachite_stop_native_services; then
        echo "MALACHITE_NATIVE_TAKEOVER_WAIT init_service_restarted" >>"$MALACHITE_LOG"
        sleep 2
        continue
    fi
    if [ -x "$MALACHITE_DAEMON" ] && ! pidof malachite_daemon >/dev/null 2>&1; then
        echo "MALACHITE_MODULE_DAEMON_START path=$MALACHITE_DAEMON" >>"$MALACHITE_LOG"
        "$MALACHITE_DAEMON" >>"$MALACHITE_LOG" 2>&1
        MALACHITE_EXIT=$?
        echo "MALACHITE_MODULE_DAEMON_EXIT code=$MALACHITE_EXIT" >>"$MALACHITE_LOG"
    fi
    sleep 2
done
