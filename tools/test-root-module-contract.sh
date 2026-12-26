#!/usr/bin/env bash
set -euo pipefail

MALACHITE_PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_MODULE="$MALACHITE_PROJECT_ROOT/android/kernelsu-next"
MALACHITE_SERVICE="$MALACHITE_MODULE/service.sh"
MALACHITE_INSTALLER="$MALACHITE_MODULE/customize.sh"
MALACHITE_ACTION="$MALACHITE_MODULE/action.sh"

for MALACHITE_SCRIPT in customize.sh service.sh action.sh uninstall.sh; do
    bash -n "$MALACHITE_MODULE/$MALACHITE_SCRIPT"
    if LC_ALL=C grep -q $'\r' "$MALACHITE_MODULE/$MALACHITE_SCRIPT"; then
        echo "CRLF line endings are not allowed: $MALACHITE_SCRIPT" >&2
        exit 1
    fi
done

[ -f "$MALACHITE_MODULE/skip_mount" ] || {
    echo "Root module must remain script-only and skip system mounting" >&2
    exit 1
}

if find "$MALACHITE_MODULE" -maxdepth 1 -type f \
    \( -name 'sepolicy.rule' -o -name 'apply-sepolicy.sh' \) | grep -q .; then
    echo "Root module must not depend on app-to-root SELinux relaxation" >&2
    exit 1
fi

if grep -ERq 'magiskpolicy|ksud[[:space:]]+sepolicy|allow[[:space:]]+appdomain' \
    "$MALACHITE_MODULE"; then
    echo "Root module contains an obsolete SELinux patch path" >&2
    exit 1
fi

grep -Fxq 'export MALACHITE_REVERSE_IPC=1' "$MALACHITE_SERVICE"
grep -Fxq 'export MALACHITE_LOOPBACK_IPC=1' "$MALACHITE_SERVICE"
grep -Fq 'export MALACHITE_APP_UID' "$MALACHITE_SERVICE"
grep -Fq 'pm list packages -U' "$MALACHITE_SERVICE"
grep -Fq 'sys.boot_completed' "$MALACHITE_SERVICE"
grep -Fq 'MALACHITE_NATIVE_STATE_ROOT=/data/system/malachite-essential' "$MALACHITE_SERVICE"
grep -Fq 'MALACHITE_MODULE_MODE rom_native_update' "$MALACHITE_SERVICE"
grep -Fq 'ctl.stop' "$MALACHITE_SERVICE"
grep -Fq 'rom-native-mode' "$MALACHITE_INSTALLER"
grep -Fq 'update layer over the ROM-native installation' "$MALACHITE_INSTALLER"
grep -Fq 'uninstall-system-updates "$MALACHITE_PACKAGE"' "$MALACHITE_MODULE/uninstall.sh"
grep -Fq 'ctl.start' "$MALACHITE_MODULE/uninstall.sh"
grep -Fq 'App IPC: verified (daemon-initiated)' "$MALACHITE_ACTION"
grep -Fq 'App IPC: verified (authenticated loopback)' "$MALACHITE_ACTION"
grep -Fq 'INSTALL_FAILED_UPDATE_INCOMPATIBLE' "$MALACHITE_INSTALLER"
grep -Fq 'App/module version mismatch' "$MALACHITE_INSTALLER"
grep -Fq 'touch_resampler_ready' "$MALACHITE_ACTION"
[ -s "$MALACHITE_PROJECT_ROOT/runtime/daemon-rust/src/touch_resampler.rs" ] || {
    echo "The v1.18.0 touch resampler source is missing" >&2
    exit 1
}

grep -Fq 'MALACHITE_INSTALL_RESULT' "$MALACHITE_INSTALLER"
grep -Fq 'INSTALL_FAILED_UPDATE_INCOMPATIBLE' "$MALACHITE_INSTALLER"
grep -Fq '/system/bin/pm uninstall "$MALACHITE_PACKAGE"' "$MALACHITE_INSTALLER"
grep -Fq 'if [ "$MALACHITE_NATIVE_MODE" -eq 1 ]' "$MALACHITE_INSTALLER"
grep -Fq 'Application-local preferences were reset once' "$MALACHITE_INSTALLER"

if grep -Fq '/system/bin/pm uninstall -k' "$MALACHITE_INSTALLER"; then
    echo "Signature migration must not retain the obsolete package signing record" >&2
    exit 1
fi

if grep -Fq 'ROM-native Malachite Essential detected; do not install' "$MALACHITE_INSTALLER"; then
    echo "Installer still rejects ROM-native updates" >&2
    exit 1
fi

MALACHITE_MODULE_VERSION="$(sed -n 's/^version=v//p' "$MALACHITE_MODULE/module.prop")"
MALACHITE_MODULE_CODE="$(sed -n 's/^versionCode=//p' "$MALACHITE_MODULE/module.prop")"
MALACHITE_MANIFEST_VERSION="$(sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p' \
    "$MALACHITE_PROJECT_ROOT/android/package/AndroidManifest.xml")"
MALACHITE_MANIFEST_CODE="$(sed -n 's/.*android:versionCode="\([^"]*\)".*/\1/p' \
    "$MALACHITE_PROJECT_ROOT/android/package/AndroidManifest.xml")"
MALACHITE_FLUTTER_VERSION="$(sed -n 's/^version: \([^+]*\)+.*/\1/p' \
    "$MALACHITE_PROJECT_ROOT/ui/flutter/pubspec.yaml")"
MALACHITE_FLUTTER_CODE="$(sed -n 's/^version: [^+]*+\([0-9]*\).*/\1/p' \
    "$MALACHITE_PROJECT_ROOT/ui/flutter/pubspec.yaml")"

for MALACHITE_VERSION in "$MALACHITE_MODULE_VERSION" "$MALACHITE_MANIFEST_VERSION" "$MALACHITE_FLUTTER_VERSION"; do
    [ "$MALACHITE_VERSION" = "$MALACHITE_MODULE_VERSION" ] || {
        echo "Application/module version mismatch" >&2
        exit 1
    }
done
for MALACHITE_CODE in "$MALACHITE_MODULE_CODE" "$MALACHITE_MANIFEST_CODE" "$MALACHITE_FLUTTER_CODE"; do
    [ "$MALACHITE_CODE" = "$MALACHITE_MODULE_CODE" ] || {
        echo "Application/module versionCode mismatch" >&2
        exit 1
    }
done

echo 'ROOT_MODULE_CONTRACT_TEST=PASS'
