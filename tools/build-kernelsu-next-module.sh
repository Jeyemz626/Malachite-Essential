#!/usr/bin/env bash
set -euo pipefail

MALACHITE_PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_MODULE_SOURCE="$MALACHITE_PROJECT_ROOT/android/kernelsu-next"
MALACHITE_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Android/Sdk}}"
MALACHITE_STAMP="$(date +%Y%m%d-%H%M%S)"
MALACHITE_BUILD_ROOT="$MALACHITE_PROJECT_ROOT/out/kernelsu-next/$MALACHITE_STAMP"
MALACHITE_STAGE="$MALACHITE_BUILD_ROOT/module"
MALACHITE_APP_BUILD="$MALACHITE_BUILD_ROOT/application"

MALACHITE_VERSION="$(sed -n 's/^version=//p' "$MALACHITE_MODULE_SOURCE/module.prop")"
MALACHITE_ZIP_NAME="Malachite-Essential-KernelSU-Next-Magisk-${MALACHITE_VERSION}.zip"
MALACHITE_ZIP="$MALACHITE_BUILD_ROOT/$MALACHITE_ZIP_NAME"
MALACHITE_STABLE_ZIP="$MALACHITE_PROJECT_ROOT/out/Malachite-Essential-KernelSU-Next-Magisk.zip"

[ -n "${MALACHITE_KEYSTORE:-}" ] || {
    echo "MALACHITE_KEYSTORE is required for a distributable root module." >&2
    echo "Use one persistent signing key for every module update." >&2
    exit 1
}

MALACHITE_NDK_VERSION="$(find "$MALACHITE_SDK_ROOT/ndk" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V | tail -1)"
MALACHITE_NDK="$MALACHITE_SDK_ROOT/ndk/$MALACHITE_NDK_VERSION"
MALACHITE_TOOLCHAIN="$MALACHITE_NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
MALACHITE_STRIP="$MALACHITE_TOOLCHAIN/llvm-strip"
MALACHITE_BUILD_TOOLS="$(find "$MALACHITE_SDK_ROOT/build-tools" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V | tail -1)"
MALACHITE_AAPT2="$MALACHITE_SDK_ROOT/build-tools/$MALACHITE_BUILD_TOOLS/aapt2"
MALACHITE_APKSIGNER="$MALACHITE_SDK_ROOT/build-tools/$MALACHITE_BUILD_TOOLS/apksigner"
MALACHITE_ZIPALIGN="$MALACHITE_SDK_ROOT/build-tools/$MALACHITE_BUILD_TOOLS/zipalign"

for MALACHITE_TOOL in "$MALACHITE_STRIP" "$MALACHITE_AAPT2" "$MALACHITE_APKSIGNER" "$MALACHITE_ZIPALIGN"; do
    [ -x "$MALACHITE_TOOL" ] || {
        echo "Missing Android build tool: $MALACHITE_TOOL" >&2
        exit 1
    }
done

"$MALACHITE_PROJECT_ROOT/tools/test-kernelsu-watchdog-lock.sh"
"$MALACHITE_PROJECT_ROOT/tools/test-root-module-contract.sh"
"$MALACHITE_PROJECT_ROOT/tools/test-release-sync.sh"

mkdir -p "$MALACHITE_STAGE/bin" "$MALACHITE_STAGE/app"

echo "===== MALACHITE ESSENTIAL — KERNELSU NEXT + MAGISK MODULE ====="
echo "version=$MALACHITE_VERSION"
echo "ndk=$MALACHITE_NDK_VERSION"
echo "output=$MALACHITE_ZIP"

MALACHITE_BUILD_ONLY=1 \
MALACHITE_OUTPUT_DIR="$MALACHITE_APP_BUILD" \
    "$MALACHITE_PROJECT_ROOT/build-and-install.sh"

MALACHITE_APK="$MALACHITE_APP_BUILD/Malachite-Essential.apk"
MALACHITE_DAEMON="$MALACHITE_APP_BUILD/host-cargo/aarch64-linux-android/release/malachite_daemon"
MALACHITE_CTL="$MALACHITE_APP_BUILD/host-cargo/aarch64-linux-android/release/malachite_ctl"

for MALACHITE_ARTIFACT in "$MALACHITE_APK" "$MALACHITE_DAEMON" "$MALACHITE_CTL"; do
    [ -f "$MALACHITE_ARTIFACT" ] || {
        echo "Missing release artifact: $MALACHITE_ARTIFACT" >&2
        exit 1
    }
done

install -m 0644 "$MALACHITE_MODULE_SOURCE/module.prop" "$MALACHITE_STAGE/module.prop"
install -m 0755 "$MALACHITE_MODULE_SOURCE/customize.sh" "$MALACHITE_STAGE/customize.sh"
install -m 0755 "$MALACHITE_MODULE_SOURCE/service.sh" "$MALACHITE_STAGE/service.sh"
install -m 0755 "$MALACHITE_MODULE_SOURCE/action.sh" "$MALACHITE_STAGE/action.sh"
install -m 0755 "$MALACHITE_MODULE_SOURCE/uninstall.sh" "$MALACHITE_STAGE/uninstall.sh"
install -m 0644 "$MALACHITE_MODULE_SOURCE/skip_mount" "$MALACHITE_STAGE/skip_mount"
install -m 0644 "$MALACHITE_APK" "$MALACHITE_STAGE/app/MalachiteEssential.apk"
install -m 0755 "$MALACHITE_DAEMON" "$MALACHITE_STAGE/bin/malachite_daemon"
install -m 0755 "$MALACHITE_CTL" "$MALACHITE_STAGE/bin/malachite_ctl"

"$MALACHITE_STRIP" --strip-unneeded "$MALACHITE_STAGE/bin/malachite_daemon"
"$MALACHITE_STRIP" --strip-unneeded "$MALACHITE_STAGE/bin/malachite_ctl"

for MALACHITE_SCRIPT in customize.sh service.sh action.sh uninstall.sh; do
    bash -n "$MALACHITE_STAGE/$MALACHITE_SCRIPT"
    if LC_ALL=C grep -q $'\r' "$MALACHITE_STAGE/$MALACHITE_SCRIPT"; then
        echo "CRLF line endings are not allowed: $MALACHITE_SCRIPT" >&2
        exit 1
    fi
done

grep -Fxq 'export MALACHITE_REVERSE_IPC=1' "$MALACHITE_STAGE/service.sh" || {
    echo "Missing authenticated reverse IPC activation" >&2
    exit 1
}
grep -Fxq 'export MALACHITE_LOOPBACK_IPC=1' "$MALACHITE_STAGE/service.sh" || {
    echo "Missing authenticated loopback IPC activation" >&2
    exit 1
}
grep -Fq 'touch_resampler_ready' "$MALACHITE_STAGE/action.sh" || {
    echo "Missing v1.18.0 touch-resampler diagnostics" >&2
    exit 1
}
grep -Fq 'App IPC: verified (daemon-initiated)' "$MALACHITE_STAGE/action.sh" || {
    echo "Module Action does not verify the Android app transport" >&2
    exit 1
}
grep -Fq 'App IPC: verified (authenticated loopback)' "$MALACHITE_STAGE/action.sh" || {
    echo "Module Action does not report the authenticated loopback transport" >&2
    exit 1
}
grep -Fq 'MALACHITE_MODULE_MODE rom_native_update' "$MALACHITE_STAGE/service.sh" || {
    echo "Missing ROM-native daemon takeover path" >&2
    exit 1
}
grep -Fq 'uninstall-system-updates "$MALACHITE_PACKAGE"' "$MALACHITE_STAGE/uninstall.sh" || {
    echo "Missing ROM-native application rollback path" >&2
    exit 1
}

MALACHITE_MODID="$(sed -n 's/^id=//p' "$MALACHITE_STAGE/module.prop")"
MALACHITE_VERSION_CODE="$(sed -n 's/^versionCode=//p' "$MALACHITE_STAGE/module.prop")"
[[ "$MALACHITE_MODID" =~ ^[a-zA-Z][a-zA-Z0-9._-]+$ ]] || {
    echo "Invalid KernelSU module id: $MALACHITE_MODID" >&2
    exit 1
}
[[ "$MALACHITE_VERSION_CODE" =~ ^[0-9]+$ ]] || {
    echo "Invalid KernelSU versionCode: $MALACHITE_VERSION_CODE" >&2
    exit 1
}

MALACHITE_APK_BADGING="$("$MALACHITE_AAPT2" dump badging "$MALACHITE_STAGE/app/MalachiteEssential.apk")"
MALACHITE_APK_HEADER="$(printf '%s\n' "$MALACHITE_APK_BADGING" | sed -n '1p')"
MALACHITE_APK_PACKAGE="$(printf '%s\n' "$MALACHITE_APK_HEADER" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")"
MALACHITE_APK_VERSION_CODE="$(printf '%s\n' "$MALACHITE_APK_HEADER" | sed -n "s/^package: name='[^']*' versionCode='\([^']*\)'.*/\1/p")"
MALACHITE_APK_VERSION_NAME="$(printf '%s\n' "$MALACHITE_APK_HEADER" | sed -n "s/^package: name='[^']*' versionCode='[^']*' versionName='\([^']*\)'.*/\1/p")"

[ "$MALACHITE_APK_PACKAGE" = "com.jeyemz.malachite.essential" ] || {
    echo "Unexpected APK package: $MALACHITE_APK_PACKAGE" >&2
    exit 1
}
[ "$MALACHITE_APK_VERSION_CODE" = "$MALACHITE_VERSION_CODE" ] || {
    echo "APK/module versionCode mismatch: $MALACHITE_APK_VERSION_CODE / $MALACHITE_VERSION_CODE" >&2
    exit 1
}
[ "$MALACHITE_APK_VERSION_NAME" = "${MALACHITE_VERSION#v}" ] || {
    echo "APK/module version mismatch: $MALACHITE_APK_VERSION_NAME / $MALACHITE_VERSION" >&2
    exit 1
}

"$MALACHITE_APKSIGNER" verify --verbose "$MALACHITE_STAGE/app/MalachiteEssential.apk" >/dev/null
MALACHITE_CERT_DIGEST="$("$MALACHITE_APKSIGNER" verify --print-certs \
    "$MALACHITE_STAGE/app/MalachiteEssential.apk" \
    | sed -n 's/^.*certificate SHA-256 digest: //p' | head -n 1 \
    | tr '[:upper:]' '[:lower:]')"
MALACHITE_EXPECTED_CERT_DIGEST="$(tr -d '[:space:]:' \
    <"$MALACHITE_PROJECT_ROOT/android/package/release-cert.sha256" \
    | tr '[:upper:]' '[:lower:]')"
[[ "$MALACHITE_CERT_DIGEST" =~ ^[0-9a-f]{64}$ ]] || {
    echo "Unable to read APK signing certificate" >&2
    exit 1
}
[ "$MALACHITE_CERT_DIGEST" = "$MALACHITE_EXPECTED_CERT_DIGEST" ] || {
    echo "Official release certificate mismatch" >&2
    echo "expected=$MALACHITE_EXPECTED_CERT_DIGEST" >&2
    echo "actual=$MALACHITE_CERT_DIGEST" >&2
    exit 1
}
"$MALACHITE_ZIPALIGN" -c -P 16 -v 4 "$MALACHITE_STAGE/app/MalachiteEssential.apk" >/dev/null
ANDROID_SDK_ROOT="$MALACHITE_SDK_ROOT" bash "$MALACHITE_PROJECT_ROOT/tools/check-platform-dex.sh" "$MALACHITE_STAGE/app/MalachiteEssential.apk"

file "$MALACHITE_STAGE/bin/malachite_daemon" | grep -q 'ARM aarch64'
file "$MALACHITE_STAGE/bin/malachite_ctl" | grep -q 'ARM aarch64'
readelf -lW "$MALACHITE_STAGE/bin/malachite_daemon" | grep -q '/system/bin/linker64'
readelf -lW "$MALACHITE_STAGE/bin/malachite_ctl" | grep -q '/system/bin/linker64'

for MALACHITE_BINARY in "$MALACHITE_STAGE/bin/malachite_daemon" "$MALACHITE_STAGE/bin/malachite_ctl"; do
    MALACHITE_LOAD_COUNT=0
    while read -r MALACHITE_ALIGNMENT; do
        [ -n "$MALACHITE_ALIGNMENT" ] || continue
        MALACHITE_LOAD_COUNT=$((MALACHITE_LOAD_COUNT + 1))
        if [ "$((MALACHITE_ALIGNMENT))" -lt 16384 ]; then
            echo "ELF alignment below 16 KB: $MALACHITE_BINARY ($MALACHITE_ALIGNMENT)" >&2
            exit 1
        fi
    done < <(readelf -lW "$MALACHITE_BINARY" | awk '$1 == "LOAD" { print $NF }')

    [ "$MALACHITE_LOAD_COUNT" -gt 0 ] || {
        echo "No ELF LOAD segments found: $MALACHITE_BINARY" >&2
        exit 1
    }
done

(
    cd "$MALACHITE_STAGE"
    zip -X -9 "$MALACHITE_ZIP" \
        module.prop customize.sh service.sh action.sh uninstall.sh skip_mount \
        app/MalachiteEssential.apk bin/malachite_daemon bin/malachite_ctl >/dev/null
)

unzip -tq "$MALACHITE_ZIP"
MALACHITE_ENTRIES="$(unzip -Z1 "$MALACHITE_ZIP")"
for MALACHITE_REQUIRED in \
    module.prop customize.sh service.sh action.sh uninstall.sh skip_mount \
    app/MalachiteEssential.apk bin/malachite_daemon bin/malachite_ctl; do
    echo "$MALACHITE_ENTRIES" | grep -Fxq "$MALACHITE_REQUIRED" || {
        echo "Missing module entry: $MALACHITE_REQUIRED" >&2
        exit 1
    }
done

if echo "$MALACHITE_ENTRIES" | grep -Eq '(^|/)system/'; then
    echo "Unexpected system overlay in the root module" >&2
    exit 1
fi
if echo "$MALACHITE_ENTRIES" | grep -Eq '(^|/)(sepolicy\.rule|apply-sepolicy\.sh)$'; then
    echo "Unexpected SELinux patch payload in the root module" >&2
    exit 1
fi

MALACHITE_STAGE_APK_SHA="$(sha256sum "$MALACHITE_STAGE/app/MalachiteEssential.apk" | awk '{print $1}')"
MALACHITE_ZIP_APK_SHA="$(unzip -p "$MALACHITE_ZIP" app/MalachiteEssential.apk | sha256sum | awk '{print $1}')"
[ "$MALACHITE_STAGE_APK_SHA" = "$MALACHITE_ZIP_APK_SHA" ] || {
    echo "APK payload checksum mismatch" >&2
    exit 1
}

cp -f "$MALACHITE_ZIP" "$MALACHITE_STABLE_ZIP"
MALACHITE_ZIP_SHA256="$(sha256sum "$MALACHITE_ZIP" | awk '{print $1}')"
printf '%s  %s\n' "$MALACHITE_ZIP_SHA256" "${MALACHITE_ZIP##*/}" \
    | tee "$MALACHITE_ZIP.sha256"

echo "ROOT_MODULE=PASS"
echo "MANAGERS=KernelSU Next, Magisk"
echo "APK_PACKAGE=$MALACHITE_APK_PACKAGE"
echo "APK_VERSION=$MALACHITE_APK_VERSION_NAME ($MALACHITE_APK_VERSION_CODE)"
echo "APK_CERT_SHA256=$MALACHITE_CERT_DIGEST"
echo "ZIP=$MALACHITE_ZIP"
echo "STABLE_ZIP=$MALACHITE_STABLE_ZIP"
