#!/system/bin/sh

MODDIR=${0%/*}
MALACHITE_CTL="$MODDIR/bin/malachite_ctl"

echo "Malachite Essential"
echo ""

if [ -f "$MODDIR/rom-native-mode" ]; then
    echo "Backend mode: ROM-native update layer"
    echo "Native init service: $(getprop init.svc.malachite_daemon 2>/dev/null)"
else
    echo "Backend mode: standalone root module"
fi

if /system/bin/pm path com.jeyemz.malachite.essential >/dev/null 2>&1; then
    echo "App: installed"
else
    echo "App: missing; flash the module again from your root manager"
fi

MALACHITE_PIDS="$(pidof malachite_daemon 2>/dev/null)"
if [ -z "$MALACHITE_PIDS" ]; then
    echo "Daemon: waiting for activation"
    echo "Install the module and reboot when you are ready."
    exit 0
fi

MALACHITE_PING="$($MALACHITE_CTL PING 2>&1)"
case "$MALACHITE_PING" in
    "OK PONG "*)
        echo "Daemon: healthy"
        echo "Daemon PID: $MALACHITE_PIDS"
        echo "Protocol: ${MALACHITE_PING#OK PONG }"
        MALACHITE_PRIMARY_PID="${MALACHITE_PIDS%% *}"
        MALACHITE_DAEMON_CONTEXT="$(cat "/proc/$MALACHITE_PRIMARY_PID/attr/current" 2>/dev/null)"
        [ -n "$MALACHITE_DAEMON_CONTEXT" ] && echo "Daemon SELinux: $MALACHITE_DAEMON_CONTEXT"
        ;;
    *)
        echo "Daemon: running but did not answer"
        echo "$MALACHITE_PING"
        exit 1
        ;;
esac

MALACHITE_SNAPSHOT="$($MALACHITE_CTL GET snapshot 2>/dev/null)"
MALACHITE_APP_CLIENT_SEEN="$(printf '%s\n' "$MALACHITE_SNAPSHOT" | tr ';' '\n' \
    | sed -n 's/^app_client_seen=//p' | head -n 1)"
MALACHITE_APP_CLIENT_TRANSPORT="$(printf '%s\n' "$MALACHITE_SNAPSHOT" | tr ';' '\n' \
    | sed -n 's/^app_client_transport=//p' | head -n 1)"
if [ "$MALACHITE_APP_CLIENT_SEEN" = "1" ]; then
    case "$MALACHITE_APP_CLIENT_TRANSPORT" in
        3) echo "App IPC: verified (authenticated loopback)" ;;
        2) echo "App IPC: verified (daemon-initiated)" ;;
        1) echo "App IPC: verified (direct policy)" ;;
        *) echo "App IPC: verified" ;;
    esac
else
    echo "App IPC: not verified yet; open Malachite Essential once"
fi

echo "$MALACHITE_SNAPSHOT" | tr ';' '\n' | grep -E '^(io|touch|touch_ack|touch_resampler_ready|perf)=' 2>/dev/null
