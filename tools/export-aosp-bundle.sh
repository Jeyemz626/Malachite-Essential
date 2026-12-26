#!/usr/bin/env bash
set -euo pipefail

MALACHITE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_STAMP="$(date +%Y%m%d-%H%M%S)"
MALACHITE_DESTINATION="${1:-$MALACHITE_ROOT/dist/aosp/MalachiteEssential-$MALACHITE_STAMP}"
MALACHITE_BUILD_DIR="$MALACHITE_ROOT/out/aosp-export/$MALACHITE_STAMP/build"
MALACHITE_TEMPLATE="$MALACHITE_ROOT/android/aosp"
MALACHITE_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Android/Sdk}}"
MALACHITE_NDK_VERSION="$(find "$MALACHITE_SDK_ROOT/ndk" -mindepth 1 -maxdepth 1 \
    -type d -printf '%f\n' | sort -V | tail -1)"
MALACHITE_STRIP="$MALACHITE_SDK_ROOT/ndk/$MALACHITE_NDK_VERSION/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"

[ -n "${MALACHITE_KEYSTORE:-}" ] || {
    echo "MALACHITE_KEYSTORE is required for a reproducibly signed AOSP bundle." >&2
    echo "ROM maintainers must keep the same private key for every update." >&2
    exit 1
}
[ -f "$MALACHITE_KEYSTORE" ] || {
    echo "MALACHITE_KEYSTORE does not exist: $MALACHITE_KEYSTORE" >&2
    exit 1
}

for MALACHITE_TOOL in openssl readelf sha256sum unzip; do
    command -v "$MALACHITE_TOOL" >/dev/null 2>&1 || {
        echo "Missing AOSP export tool: $MALACHITE_TOOL" >&2
        exit 1
    }
done
[ -x "$MALACHITE_STRIP" ] || {
    echo "Missing Android LLVM strip tool: $MALACHITE_STRIP" >&2
    exit 1
}

"$MALACHITE_ROOT/tools/test-aosp-integration.sh"
"$MALACHITE_ROOT/tools/test-release-sync.sh"

if [ -e "$MALACHITE_DESTINATION" ]; then
    echo "Destination already exists: $MALACHITE_DESTINATION" >&2
    exit 1
fi

MALACHITE_BUILD_ONLY=1 \
MALACHITE_OUTPUT_DIR="$MALACHITE_BUILD_DIR" \
    "$MALACHITE_ROOT/build-and-install.sh"

MALACHITE_APK="$MALACHITE_BUILD_DIR/Malachite-Essential.apk"
MALACHITE_DAEMON="$MALACHITE_BUILD_DIR/host-cargo/aarch64-linux-android/release/malachite_daemon"
MALACHITE_CTL="$MALACHITE_BUILD_DIR/host-cargo/aarch64-linux-android/release/malachite_ctl"
MALACHITE_BUILD_TOOLS="$(find "$MALACHITE_SDK_ROOT/build-tools" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V | tail -1)"
MALACHITE_APKSIGNER="$MALACHITE_SDK_ROOT/build-tools/$MALACHITE_BUILD_TOOLS/apksigner"

[ -x "$MALACHITE_APKSIGNER" ] || {
    echo "Missing Android APK signer: $MALACHITE_APKSIGNER" >&2
    exit 1
}

for MALACHITE_ARTIFACT in "$MALACHITE_APK" "$MALACHITE_DAEMON" "$MALACHITE_CTL"; do
    [ -f "$MALACHITE_ARTIFACT" ] || {
        echo "Missing AOSP artifact: $MALACHITE_ARTIFACT" >&2
        exit 1
    }
done

mkdir -p "$MALACHITE_DESTINATION/prebuilt" "$MALACHITE_DESTINATION/docs"
cp -a "$MALACHITE_TEMPLATE/Android.bp" "$MALACHITE_DESTINATION/Android.bp"
cp -a "$MALACHITE_TEMPLATE/malachite-essential.mk" "$MALACHITE_DESTINATION/malachite-essential.mk"
cp -a "$MALACHITE_TEMPLATE/BoardConfigMalachiteEssential.mk" "$MALACHITE_DESTINATION/BoardConfigMalachiteEssential.mk"
cp -a "$MALACHITE_TEMPLATE/malachite_daemon.rc" "$MALACHITE_DESTINATION/malachite_daemon.rc"
cp -a "$MALACHITE_TEMPLATE/sepolicy" "$MALACHITE_DESTINATION/sepolicy"
cp -a "$MALACHITE_TEMPLATE/README.md" "$MALACHITE_DESTINATION/README.md"
cp -a "$MALACHITE_ROOT/docs/ROM_INTEGRATION.md" "$MALACHITE_DESTINATION/docs/ROM_INTEGRATION.md"
cp -a "$MALACHITE_ROOT/docs/UNPACKED_ROM_INTEGRATION.md" "$MALACHITE_DESTINATION/docs/UNPACKED_ROM_INTEGRATION.md"
cp -a "$MALACHITE_ROOT/docs/UNPACKED_ROM_PORTER_GUIDE.md" "$MALACHITE_DESTINATION/docs/UNPACKED_ROM_PORTER_GUIDE.md"
mkdir -p "$MALACHITE_DESTINATION/tools"
cp -a "$MALACHITE_ROOT/tools/prepare-aosp-touch-policy.py" "$MALACHITE_DESTINATION/tools/prepare-aosp-touch-policy.py"
install -m 0644 "$MALACHITE_APK" "$MALACHITE_DESTINATION/prebuilt/MalachiteEssential.apk"
install -m 0755 "$MALACHITE_DAEMON" "$MALACHITE_DESTINATION/prebuilt/malachite_daemon"
install -m 0755 "$MALACHITE_CTL" "$MALACHITE_DESTINATION/prebuilt/malachite_ctl"
"$MALACHITE_STRIP" --strip-unneeded "$MALACHITE_DESTINATION/prebuilt/malachite_daemon"
"$MALACHITE_STRIP" --strip-unneeded "$MALACHITE_DESTINATION/prebuilt/malachite_ctl"

"$MALACHITE_APKSIGNER" verify --print-certs-pem "$MALACHITE_APK" 2>/dev/null \
    | sed -n '/-----BEGIN CERTIFICATE-----/,/-----END CERTIFICATE-----/p' \
    >"$MALACHITE_DESTINATION/prebuilt/MalachiteEssential.x509.pem"
openssl x509 -in "$MALACHITE_DESTINATION/prebuilt/MalachiteEssential.x509.pem" \
    -noout -subject >/dev/null
MALACHITE_APK_CERT_DIGEST="$("$MALACHITE_APKSIGNER" verify --print-certs "$MALACHITE_APK" \
    2>/dev/null | sed -n 's/^.*certificate SHA-256 digest: //p' | head -n 1 \
    | tr '[:upper:]' '[:lower:]')"
MALACHITE_PEM_CERT_DIGEST="$(openssl x509 \
    -in "$MALACHITE_DESTINATION/prebuilt/MalachiteEssential.x509.pem" -outform DER \
    | sha256sum | awk '{print $1}')"
[[ "$MALACHITE_APK_CERT_DIGEST" =~ ^[0-9a-f]{64}$ ]] || {
    echo "Unable to read the exported APK certificate" >&2
    exit 1
}
[ "$MALACHITE_APK_CERT_DIGEST" = "$MALACHITE_PEM_CERT_DIGEST" ] || {
    echo "Exported APK and SELinux public certificate do not match" >&2
    exit 1
}
openssl x509 -in "$MALACHITE_DESTINATION/prebuilt/MalachiteEssential.x509.pem" \
    -noout -subject -issuer -dates -fingerprint -sha256 \
    >"$MALACHITE_DESTINATION/SIGNING-CERTIFICATE.txt"

ANDROID_SDK_ROOT="$MALACHITE_SDK_ROOT" bash "$MALACHITE_ROOT/tools/check-platform-dex.sh" "$MALACHITE_DESTINATION/prebuilt/MalachiteEssential.apk"

file "$MALACHITE_DESTINATION/prebuilt/malachite_daemon" | grep -q 'ARM aarch64'
file "$MALACHITE_DESTINATION/prebuilt/malachite_ctl" | grep -q 'ARM aarch64'

MALACHITE_DAEMON_NEEDED="$(readelf -d "$MALACHITE_DESTINATION/prebuilt/malachite_daemon" \
    | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p' | LC_ALL=C sort)"
MALACHITE_CTL_NEEDED="$(readelf -d "$MALACHITE_DESTINATION/prebuilt/malachite_ctl" \
    | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p' | LC_ALL=C sort)"
MALACHITE_EXPECTED_DAEMON_NEEDED=$'libbinder_ndk.so\nlibc.so\nlibdl.so'
MALACHITE_EXPECTED_CTL_NEEDED=$'libc.so\nlibdl.so'
[ "$MALACHITE_DAEMON_NEEDED" = "$MALACHITE_EXPECTED_DAEMON_NEEDED" ] || {
    echo "malachite_daemon dependencies do not match Android.bp" >&2
    printf '%s\n' "$MALACHITE_DAEMON_NEEDED" >&2
    exit 1
}
[ "$MALACHITE_CTL_NEEDED" = "$MALACHITE_EXPECTED_CTL_NEEDED" ] || {
    echo "malachite_ctl dependencies do not match Android.bp" >&2
    printf '%s\n' "$MALACHITE_CTL_NEEDED" >&2
    exit 1
}

(
    cd "$MALACHITE_DESTINATION"
    find . -type f ! -name SHA256SUMS -print0 \
        | LC_ALL=C sort -z \
        | xargs -0 sha256sum \
        > SHA256SUMS
)

echo "AOSP_EXPORT=PASS"
echo "APK_CERT_SHA256=$MALACHITE_APK_CERT_DIGEST"
echo "DIRECTORY=$MALACHITE_DESTINATION"
