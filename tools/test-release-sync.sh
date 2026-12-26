#!/usr/bin/env bash
set -euo pipefail

MALACHITE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_MODULE="$MALACHITE_ROOT/android/kernelsu-next/module.prop"
MALACHITE_MANIFEST="$MALACHITE_ROOT/android/package/AndroidManifest.xml"
MALACHITE_FLUTTER="$MALACHITE_ROOT/ui/flutter/pubspec.yaml"
MALACHITE_MAIN="$MALACHITE_ROOT/ui/flutter/lib/main.dart"
MALACHITE_DAEMON="$MALACHITE_ROOT/runtime/daemon-rust/src/lib.rs"
MALACHITE_HOST="$MALACHITE_ROOT/runtime/host-rust/src/backend_bridge.rs"

MALACHITE_CARGO_VERSION="$(sed -n 's/^version = "\([0-9][0-9.]*\)"$/\1/p' \
    "$MALACHITE_ROOT/Cargo.toml" | head -n 1)"
MALACHITE_MODULE_VERSION="$(sed -n 's/^version=v//p' "$MALACHITE_MODULE")"
MALACHITE_MODULE_CODE="$(sed -n 's/^versionCode=//p' "$MALACHITE_MODULE")"
MALACHITE_MANIFEST_VERSION="$(sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p' \
    "$MALACHITE_MANIFEST")"
MALACHITE_MANIFEST_CODE="$(sed -n 's/.*android:versionCode="\([^"]*\)".*/\1/p' \
    "$MALACHITE_MANIFEST")"
MALACHITE_FLUTTER_VERSION="$(sed -n 's/^version: \([^+]*\)+.*/\1/p' "$MALACHITE_FLUTTER")"
MALACHITE_FLUTTER_CODE="$(sed -n 's/^version: [^+]*+\([0-9]*\).*/\1/p' "$MALACHITE_FLUTTER")"
MALACHITE_CHANGELOG_VERSION="$(sed -n 's/^## \([0-9][0-9.]*\)$/\1/p' \
    "$MALACHITE_ROOT/CHANGELOG.md" | head -n 1)"

for MALACHITE_VERSION in \
    "$MALACHITE_MODULE_VERSION" "$MALACHITE_MANIFEST_VERSION" \
    "$MALACHITE_FLUTTER_VERSION" "$MALACHITE_CHANGELOG_VERSION"; do
    [ "$MALACHITE_VERSION" = "$MALACHITE_CARGO_VERSION" ] || {
        echo "Release version mismatch: $MALACHITE_VERSION / $MALACHITE_CARGO_VERSION" >&2
        exit 1
    }
done

for MALACHITE_CODE in "$MALACHITE_MODULE_CODE" "$MALACHITE_MANIFEST_CODE" "$MALACHITE_FLUTTER_CODE"; do
    [ "$MALACHITE_CODE" = "$MALACHITE_MODULE_CODE" ] || {
        echo "Release versionCode mismatch: $MALACHITE_CODE / $MALACHITE_MODULE_CODE" >&2
        exit 1
    }
done

IFS=. read -r MALACHITE_MAJOR MALACHITE_MINOR MALACHITE_PATCH <<EOF
$MALACHITE_CARGO_VERSION
EOF
MALACHITE_EXPECTED_CODE="$(printf '%d%02d%02d' \
    "$MALACHITE_MAJOR" "$MALACHITE_MINOR" "$MALACHITE_PATCH")"
[ "$MALACHITE_MODULE_CODE" = "$MALACHITE_EXPECTED_CODE" ] || {
    echo "Release versionCode is not derived from the semantic version" >&2
    exit 1
}

grep -Fq "const String malachiteVersionName = '$MALACHITE_CARGO_VERSION';" \
    "$MALACHITE_ROOT/ui/flutter/lib/release_identity.dart" && \
grep -Fq "const int malachiteVersionCode = $MALACHITE_MODULE_CODE;" \
    "$MALACHITE_ROOT/ui/flutter/lib/release_identity.dart" && \
grep -Fq "version: 'v\$malachiteVersionName'" "$MALACHITE_MAIN" || {
    echo "In-app release label is not synchronized" >&2
    exit 1
}

MALACHITE_DAEMON_SOCKET="$(sed -n 's/^pub const SOCKET_NAME: &str = "\([^"]*\)";/\1/p' \
    "$MALACHITE_DAEMON")"
MALACHITE_HOST_SOCKET="$(sed -n 's/^const SOCKET_NAME: &str = "\([^"]*\)";/\1/p' \
    "$MALACHITE_HOST")"
MALACHITE_DAEMON_REVERSE="$(sed -n 's/^pub const REVERSE_SOCKET_NAME: &str = "\([^"]*\)";/\1/p' \
    "$MALACHITE_DAEMON")"
MALACHITE_HOST_REVERSE="$(sed -n 's/^const REVERSE_SOCKET_NAME: &str = "\([^"]*\)";/\1/p' \
    "$MALACHITE_HOST")"
MALACHITE_PROTOCOL="$(sed -n 's/^pub const PROTOCOL_VERSION: &str = "\([^"]*\)";/\1/p' \
    "$MALACHITE_DAEMON")"

[ -n "$MALACHITE_DAEMON_SOCKET" ] && [ "$MALACHITE_DAEMON_SOCKET" = "$MALACHITE_HOST_SOCKET" ] || {
    echo "App/daemon primary socket mismatch" >&2
    exit 1
}
[ -n "$MALACHITE_DAEMON_REVERSE" ] && [ "$MALACHITE_DAEMON_REVERSE" = "$MALACHITE_HOST_REVERSE" ] || {
    echo "App/daemon reverse socket mismatch" >&2
    exit 1
}
grep -Fq "Some(\"$MALACHITE_PROTOCOL\")" "$MALACHITE_HOST" || {
    echo "App/daemon protocol mismatch" >&2
    exit 1
}

for MALACHITE_PACKAGER in \
    "$MALACHITE_ROOT/tools/build-kernelsu-next-module.sh" \
    "$MALACHITE_ROOT/tools/export-aosp-bundle.sh"; do
    grep -Fq 'build-and-install.sh' "$MALACHITE_PACKAGER"
    grep -Fq 'Malachite-Essential.apk' "$MALACHITE_PACKAGER"
    grep -Fq 'host-cargo/aarch64-linux-android/release/malachite_daemon' "$MALACHITE_PACKAGER"
    grep -Fq -- '--strip-unneeded' "$MALACHITE_PACKAGER"
done

echo 'RELEASE_SYNC_CONTRACT_TEST=PASS'
