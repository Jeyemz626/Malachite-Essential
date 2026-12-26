#!/system/bin/sh

ui_print "***************************************"
ui_print "           Malachite Essential"
ui_print "         KernelSU Next / Magisk"
ui_print "***************************************"

if [ "${KSU:-false}" = "true" ]; then
    MALACHITE_MANAGER="KernelSU Next"
    MALACHITE_MANAGER_VERSION="${KSU_VER:-unknown}"
elif [ -n "${MAGISK_VER_CODE:-}" ]; then
    MALACHITE_MANAGER="Magisk"
    MALACHITE_MANAGER_VERSION="${MAGISK_VER:-unknown}"
else
    abort "! Install from KernelSU Next Manager or the Magisk app"
fi

if [ "$BOOTMODE" != "true" ]; then
    abort "! Install from the root manager while Android is running"
fi

if [ "$ARCH" != "arm64" ]; then
    abort "! Malachite Essential requires an arm64 device"
fi

MALACHITE_PRODUCT="$(getprop ro.product.device)"
MALACHITE_VENDOR="$(getprop ro.product.vendor.device)"
case "$MALACHITE_PRODUCT $MALACHITE_VENDOR" in
    *malachite*) ;;
    *) abort "! Unsupported device: $MALACHITE_PRODUCT / $MALACHITE_VENDOR" ;;
esac

[ -f "$MODPATH/bin/malachite_daemon" ] || abort "! Missing Malachite daemon"
[ -f "$MODPATH/bin/malachite_ctl" ] || abort "! Missing Malachite control client"
[ -f "$MODPATH/app/MalachiteEssential.apk" ] || abort "! Missing Malachite Essential APK"
[ -x /system/bin/pm ] || abort "! Android package manager is unavailable"

MALACHITE_PACKAGE=com.jeyemz.malachite.essential

malachite_native_backend_present() {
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

    MALACHITE_PACKAGE_PATHS="$(/system/bin/pm path "$MALACHITE_PACKAGE" 2>/dev/null)"
    case "$MALACHITE_PACKAGE_PATHS" in
        *package:/product/*|*package:/system_ext/*|*package:/system/*|\
        *package:/vendor/*|*package:/odm/*) return 0 ;;
    esac
    return 1
}

MALACHITE_NATIVE_MODE=0
if malachite_native_backend_present; then
    MALACHITE_NATIVE_MODE=1
    touch "$MODPATH/rom-native-mode"
else
    rm -f "$MODPATH/rom-native-mode"
fi

# The module changes no system partition files, so KernelSU does not need a
# mounting metamodule. The APK remains an ordinary application; only the
# separate hardware daemon runs in the root manager domain.
touch "$MODPATH/skip_mount"
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm_recursive "$MODPATH/bin" 0 0 0755 0755
set_perm_recursive "$MODPATH/app" 0 0 0755 0644
set_perm "$MODPATH/customize.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
[ "$MALACHITE_NATIVE_MODE" -eq 0 ] || set_perm "$MODPATH/rom-native-mode" 0 0 0644

if [ "$MALACHITE_NATIVE_MODE" -eq 1 ]; then
    ui_print "- Compatible ROM-native installation detected"
    ui_print "- Installing the signed application update without clearing data"
else
    ui_print "- Installing the unprivileged Android app"
fi
MALACHITE_INSTALL_RESULT="$(/system/bin/pm install --user 0 -r "$MODPATH/app/MalachiteEssential.apk" 2>&1)"
case "$MALACHITE_INSTALL_RESULT" in
    *Success*) ;;
    *INSTALL_FAILED_UPDATE_INCOMPATIBLE*)
        if [ "$MALACHITE_NATIVE_MODE" -eq 1 ]; then
            ui_print "$MALACHITE_INSTALL_RESULT"
            ui_print "! The ROM-native APK uses a different signing certificate"
            ui_print "! Android cannot safely update it with the public module APK"
            ui_print "! Update that ROM build with its original signing key"
            abort "! Android correctly refused a cross-signature system-app update"
        else
            ui_print "- Legacy Malachite Essential signing certificate detected"
            ui_print "- Performing the one-time application signing migration"
            ui_print "- Hardware profiles under /data/adb remain unchanged"

            MALACHITE_REMOVE_RESULT="$(/system/bin/pm uninstall "$MALACHITE_PACKAGE" 2>&1)"
            case "$MALACHITE_REMOVE_RESULT" in
                *Success*) ;;
                *)
                    ui_print "$MALACHITE_REMOVE_RESULT"
                    abort "! Could not remove the legacy application"
                    ;;
            esac

            MALACHITE_INSTALL_RESULT="$(/system/bin/pm install --user 0 "$MODPATH/app/MalachiteEssential.apk" 2>&1)"
            case "$MALACHITE_INSTALL_RESULT" in
                *Success*)
                    ui_print "- Signing migration completed"
                    ui_print "- Application-local preferences were reset once"
                    ;;
                *)
                    ui_print "$MALACHITE_INSTALL_RESULT"
                    abort "! APK installation failed after signing migration"
                    ;;
            esac
        fi
        ;;
    *)
        ui_print "$MALACHITE_INSTALL_RESULT"
        abort "! APK installation failed"
        ;;
esac

/system/bin/pm path "$MALACHITE_PACKAGE" >/dev/null 2>&1 || \
    abort "! Android did not register Malachite Essential"

MALACHITE_EXPECTED_VERSION_CODE="$(sed -n 's/^versionCode=//p' "$MODPATH/module.prop" | head -n 1)"
MALACHITE_INSTALLED_VERSION_CODE="$(/system/bin/dumpsys package "$MALACHITE_PACKAGE" 2>/dev/null \
    | sed -n 's/.*versionCode=\([0-9][0-9]*\).*/\1/p' | head -n 1)"
[ -n "$MALACHITE_EXPECTED_VERSION_CODE" ] || abort "! Module versionCode is missing"
[ "$MALACHITE_INSTALLED_VERSION_CODE" = "$MALACHITE_EXPECTED_VERSION_CODE" ] || \
    abort "! App/module version mismatch: $MALACHITE_INSTALLED_VERSION_CODE / $MALACHITE_EXPECTED_VERSION_CODE"

ui_print "- Device: $MALACHITE_PRODUCT"
ui_print "- Root manager: $MALACHITE_MANAGER $MALACHITE_MANAGER_VERSION"
if [ "$MALACHITE_NATIVE_MODE" -eq 1 ]; then
    ui_print "- Mode: update layer over the ROM-native installation"
    ui_print "- App: signature-compatible update; existing data retained"
    ui_print "- Daemon: module service takes over after native init stops"
    ui_print "- State: shared with the ROM-native backend"
    ui_print "- Removal: restores the ROM APK and native init service"
else
    ui_print "- App: installed as a normal Android application"
    ui_print "- Daemon: isolated privileged module service"
fi
ui_print "- IPC: authenticated Unix and privileged-loopback transports"
ui_print "- System overlay: none; no KernelSU metamodule required"
ui_print "- Reboot once when you are ready to activate the daemon"
