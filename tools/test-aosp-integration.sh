#!/usr/bin/env bash
set -euo pipefail

MALACHITE_PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_AOSP="$MALACHITE_PROJECT_ROOT/android/aosp"
MALACHITE_PRODUCT_PRIVATE="$MALACHITE_AOSP/sepolicy/product/private"
MALACHITE_VENDOR_POLICY="$MALACHITE_AOSP/sepolicy/vendor/malachite_daemon.te"
MALACHITE_GENFS="$MALACHITE_AOSP/sepolicy/vendor/genfs_contexts"

for MALACHITE_REQUIRED in \
    Android.bp BoardConfigMalachiteEssential.mk malachite-essential.mk malachite_daemon.rc \
    sepolicy/product/public/malachite_daemon.te \
    sepolicy/product/private/file_contexts \
    sepolicy/product/private/keys.conf \
    sepolicy/product/private/mac_permissions.xml \
    sepolicy/product/private/malachite_app.te \
    sepolicy/product/private/malachite_daemon.te \
    sepolicy/product/private/seapp_contexts \
    sepolicy/vendor/genfs_contexts \
    sepolicy/vendor/malachite_daemon.te; do
    [ -s "$MALACHITE_AOSP/$MALACHITE_REQUIRED" ] || {
        echo "Missing AOSP integration file: $MALACHITE_REQUIRED" >&2
        exit 1
    }
done

grep -Fq 'presigned: true' "$MALACHITE_AOSP/Android.bp"
grep -Fq 'preprocessed: true' "$MALACHITE_AOSP/Android.bp"
grep -Fq 'dex_preopt:' "$MALACHITE_AOSP/Android.bp"
grep -Fq '"libbinder_ndk"' "$MALACHITE_AOSP/Android.bp"
if grep -Eq 'certificate:[[:space:]]*"platform"|check_elf_files:[[:space:]]*false' \
    "$MALACHITE_AOSP/Android.bp"; then
    echo "AOSP prebuilts must retain their signing identity and ELF checks" >&2
    exit 1
fi

grep -Fq 'PRODUCT_PACKAGES_DEBUG +=' "$MALACHITE_AOSP/malachite-essential.mk"
if sed -n '/^PRODUCT_PACKAGES +=/,/^$/p' "$MALACHITE_AOSP/malachite-essential.mk" \
    | grep -Fq 'malachite_ctl'; then
    echo "malachite_ctl must not be installed in production user builds" >&2
    exit 1
fi

grep -Fxq '[@MALACHITE_ESSENTIAL]' "$MALACHITE_PRODUCT_PRIVATE/keys.conf"
grep -Fq 'vendor/malachite-essential/prebuilt/MalachiteEssential.x509.pem' \
    "$MALACHITE_PRODUCT_PRIVATE/keys.conf"
grep -Fq '<signer signature="@MALACHITE_ESSENTIAL">' \
    "$MALACHITE_PRODUCT_PRIVATE/mac_permissions.xml"
grep -Fq '<package name="io.github.neeschal.malachiteessential">' \
    "$MALACHITE_PRODUCT_PRIVATE/mac_permissions.xml"
grep -Fq '<seinfo value="malachite_essential"' \
    "$MALACHITE_PRODUCT_PRIVATE/mac_permissions.xml"
python3 - "$MALACHITE_PRODUCT_PRIVATE/mac_permissions.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.argv[1]).getroot()
if root.tag != "policy":
    raise SystemExit("mac_permissions.xml root must be <policy>")
PY

grep -Fxq \
    'user=_app seinfo=malachite_essential name=io.github.neeschal.malachiteessential domain=malachite_app type=app_data_file levelFrom=all' \
    "$MALACHITE_PRODUCT_PRIVATE/seapp_contexts"
grep -Fq 'untrusted_app_domain(malachite_app)' "$MALACHITE_PRODUCT_PRIVATE/malachite_app.te"
grep -Fq 'net_domain(malachite_app)' "$MALACHITE_PRODUCT_PRIVATE/malachite_app.te"
grep -Fq 'typeattribute malachite_app coredomain;' "$MALACHITE_PRODUCT_PRIVATE/malachite_app.te"
grep -Fq 'allow malachite_app malachite_daemon:unix_stream_socket connectto;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'typeattribute malachite_daemon mlstrustedsubject;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'settings_service:service_manager find;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'window_service:service_manager find;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'activity_service:service_manager find;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'overlay_service:service_manager find;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'allow system_server malachite_daemon:fd use;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'allow system_server malachite_daemon:fifo_file write;' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'toolbox_exec:file' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'execute_no_trans' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
if grep -Fq 'shell_exec:file' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"; then
    echo "AOSP daemon must call cmd directly instead of executing shell wrappers" >&2
    exit 1
fi
if grep -Eq 'allow[[:space:]]+(appdomain|untrusted_app)[[:space:]]+malachite_daemon' \
    "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"; then
    echo "AOSP socket access must remain restricted to malachite_app" >&2
    exit 1
fi

if grep -Eq '(^|[[:space:]])permissive[[:space:]]+malachite_daemon|allow[[:space:]]+malachite_daemon[[:space:]]+sysfs:file|ctl_(start|stop)_prop' \
    "$MALACHITE_AOSP"/sepolicy/{product/private,product/public,vendor}/*; then
    echo "AOSP policy contains an unsafe or obsolete grant" >&2
    exit 1
fi

# Traversal is required on the reported vendor base; broader parent access is not.
grep -Fxq 'allow malachite_daemon sysfs_batteryinfo:dir search;' "$MALACHITE_VENDOR_POLICY"
if grep '^[[:space:]]*allow .*sysfs_batteryinfo' "$MALACHITE_VENDOR_POLICY" \
    | grep -Fvx 'allow malachite_daemon sysfs_batteryinfo:dir search;'; then
    echo "Battery parent access must remain directory-search only" >&2
    exit 1
fi
grep -Fxq 'allow malachite_daemon sysfs_battery_supply:dir search;' "$MALACHITE_VENDOR_POLICY"
grep -Fxq 'allow malachite_daemon sysfs_usb_supply:dir search;' "$MALACHITE_VENDOR_POLICY"

# Installed-app discovery now needs lookup, not package mutation privileges.
grep -Fxq 'allow malachite_daemon package_service:service_manager find;' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fxq 'read_logd(malachite_daemon)' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
if grep 'package_service' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te" | grep -Fvx 'allow malachite_daemon package_service:service_manager find;'; then
    echo "Package discovery must use only the scoped service lookup grant" >&2
    exit 1
fi

grep -Fq 'type sysfs_malachite_mali_devfreq, fs_type, sysfs_type;' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'type sysfs_malachite_touch, fs_type, sysfs_type;' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'allow malachite_daemon sysfs_battery_supply:file rw_file_perms;' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'netlink_kobject_uevent_socket' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq 'allow malachite_daemon vendor_sysfs_displayfeature:file r_file_perms;' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'allow malachite_daemon input_device:chr_file rw_file_perms;' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'binder_call(malachite_daemon, hal_touchfeature_xiaomi_default)' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'binder_call(malachite_daemon, vendor_hal_displayfeature_xiaomi_default)' \
    "$MALACHITE_VENDOR_POLICY"
grep -Fq 'allow malachite_daemon hal_touchfeature_xiaomi_service:service_manager find;' \
    "$MALACHITE_VENDOR_POLICY"
grep -Fq 'allow malachite_daemon hal_touchfeature_xiaomi_default:process ptrace;' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'allow malachite_daemon hal_touchfeature_xiaomi_default:dir search;' "$MALACHITE_VENDOR_POLICY"
grep -Fq 'typeattribute malachite_daemon malachite_native_touch_access;' "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"
grep -Fq '/devices/platform/soc/13000000.mali/devfreq/13000000.mali' "$MALACHITE_GENFS"
grep -Fq '/devices/platform/goodix_ts.0' "$MALACHITE_GENFS"

grep -Fq 'user root' "$MALACHITE_AOSP/malachite_daemon.rc"
grep -Fq 'setenv MALACHITE_STATE_DIR /data/system/malachite-essential' "$MALACHITE_AOSP/malachite_daemon.rc"
grep -Fq 'setenv MALACHITE_TOUCH_DIRECT_INPUT 1' "$MALACHITE_AOSP/malachite_daemon.rc"
grep -Eq '^[[:space:]]*group.*input' "$MALACHITE_AOSP/malachite_daemon.rc"
grep -Fq 'capabilities DAC_OVERRIDE SYS_ADMIN SYS_NICE SYS_PTRACE' \
    "$MALACHITE_AOSP/malachite_daemon.rc"
if grep -Eq 'DAC_READ_SEARCH|readproc' \
    "$MALACHITE_AOSP/malachite_daemon.rc" "$MALACHITE_PRODUCT_PRIVATE/malachite_daemon.te"; then
    echo "AOSP daemon requests an unreviewed capability or process group" >&2
    exit 1
fi
grep -Fq 'mod touch_resampler;' "$MALACHITE_PROJECT_ROOT/runtime/daemon-rust/src/lib.rs"
grep -Fq 'MALACHITE_TOUCH_DIRECT_INPUT' \
    "$MALACHITE_PROJECT_ROOT/runtime/daemon-rust/src/touch_resampler.rs"
grep -Fq 'on property:sys.boot_completed=1' "$MALACHITE_AOSP/malachite_daemon.rc"

MALACHITE_PLAT_CIL="${MALACHITE_PLAT_SEPOLICY_CIL:-}"
if [ -n "$MALACHITE_PLAT_CIL" ]; then
    [ -f "$MALACHITE_PLAT_CIL" ] || {
        echo "MALACHITE_PLAT_SEPOLICY_CIL does not exist: $MALACHITE_PLAT_CIL" >&2
        exit 1
    }
    command -v secilc >/dev/null 2>&1 || {
        echo "secilc is required for the requested platform neverallow check" >&2
        exit 1
    }
    MALACHITE_CONTRACT_CIL="$MALACHITE_PROJECT_ROOT/tools/aosp-policy-contract.cil"
    MALACHITE_POLICY_TMP="$(mktemp -d)"
    trap 'rm -rf "$MALACHITE_POLICY_TMP"' EXIT

    # An incomplete or failing baseline is not a successful policy check.
    # Never disable neverallows or excuse unknown diagnostics as OEM noise.
    secilc -m -M true -G -c 30 "$MALACHITE_PLAT_CIL" \
        -o "$MALACHITE_POLICY_TMP/baseline-policy" -f /dev/null
    secilc -m -M true -G -c 30 \
        "$MALACHITE_PLAT_CIL" "$MALACHITE_CONTRACT_CIL" \
        -o "$MALACHITE_POLICY_TMP/combined-policy" -f /dev/null
    echo 'AOSP_PLATFORM_NEVERALLOW_TEST=PASS (synthetic probe only)'
else
    echo 'AOSP_PLATFORM_NEVERALLOW_TEST=SKIP (set MALACHITE_PLAT_SEPOLICY_CIL)'
fi

echo 'AOSP_INTEGRATION_CONTRACT_TEST=PASS'
