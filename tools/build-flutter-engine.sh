#!/usr/bin/env bash
set -euo pipefail

MALACHITE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_FLUTTER_BIN="$(command -v flutter 2>/dev/null || true)"

[ -n "$MALACHITE_FLUTTER_BIN" ] || {
    echo "Flutter is not in PATH" >&2
    exit 1
}

MALACHITE_FLUTTER_BIN="$(readlink -f "$MALACHITE_FLUTTER_BIN")"
MALACHITE_FLUTTER_ROOT="$(cd "$(dirname "$MALACHITE_FLUTTER_BIN")/.." && pwd)"
MALACHITE_ENGINE_SRC="${MALACHITE_FLUTTER_ENGINE_SRC:-$MALACHITE_FLUTTER_ROOT/engine/src}"
MALACHITE_ENGINE_OUT="$MALACHITE_ENGINE_SRC/out/android_release_arm64"
MALACHITE_PREBUILT="$MALACHITE_ROOT/runtime/flutter-engine/prebuilt/android-arm64"

[ -x "$MALACHITE_ENGINE_SRC/flutter/tools/gn" ] || {
    echo "Flutter engine checkout not found: $MALACHITE_ENGINE_SRC" >&2
    echo "Set MALACHITE_FLUTTER_ENGINE_SRC to the engine src directory" >&2
    exit 1
}

command -v ninja >/dev/null 2>&1 || {
    echo "ninja is required" >&2
    exit 1
}

MALACHITE_EXPECTED_REVISION="$(tr -d '[:space:]' <"$MALACHITE_FLUTTER_ROOT/bin/internal/engine.version")"
MALACHITE_ACTUAL_REVISION="$(git -C "$MALACHITE_ENGINE_SRC" rev-parse HEAD 2>/dev/null || true)"

if [ -n "$MALACHITE_ACTUAL_REVISION" ] && [ "$MALACHITE_ACTUAL_REVISION" != "$MALACHITE_EXPECTED_REVISION" ]; then
    echo "Flutter framework and engine revisions do not match" >&2
    echo "framework engine: $MALACHITE_EXPECTED_REVISION" >&2
    echo "engine checkout:  $MALACHITE_ACTUAL_REVISION" >&2
    exit 1
fi

(
    cd "$MALACHITE_ENGINE_SRC"
    ./flutter/tools/gn \
        --android \
        --android-cpu arm64 \
        --runtime-mode release \
        --no-lto
)

ninja -C "$MALACHITE_ENGINE_OUT" \
    flutter/shell/platform/embedder:flutter_engine_library

for MALACHITE_ARTIFACT in \
    "$MALACHITE_ENGINE_OUT/libflutter_engine.so" \
    "$MALACHITE_ENGINE_OUT/icudtl.dat" \
    "$MALACHITE_ENGINE_SRC/flutter/shell/platform/embedder/embedder.h"; do
    [ -f "$MALACHITE_ARTIFACT" ] || {
        echo "Missing engine artifact: $MALACHITE_ARTIFACT" >&2
        exit 1
    }
done

mkdir -p "$MALACHITE_PREBUILT" "$MALACHITE_ROOT/runtime/flutter-engine/include"
install -m 0644 "$MALACHITE_ENGINE_OUT/libflutter_engine.so" "$MALACHITE_PREBUILT/libflutter_engine.so"
install -m 0644 "$MALACHITE_ENGINE_OUT/icudtl.dat" "$MALACHITE_PREBUILT/icudtl.dat"
install -m 0644 \
    "$MALACHITE_ENGINE_SRC/flutter/shell/platform/embedder/embedder.h" \
    "$MALACHITE_ROOT/runtime/flutter-engine/include/embedder.h"

echo "FLUTTER_ENGINE_BUILD=PASS"
echo "ENGINE_REVISION=$MALACHITE_EXPECTED_REVISION"
echo "PREBUILT_DIR=$MALACHITE_PREBUILT"
