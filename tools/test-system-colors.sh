#!/usr/bin/env bash
set -euo pipefail

MALACHITE_PALETTE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MALACHITE_PALETTE_TEST_DIR="$(mktemp -d -t malachite-system-colors.XXXXXXXX)"
trap 'rm -f "$MALACHITE_PALETTE_TEST_DIR/host-tests"; rmdir "$MALACHITE_PALETTE_TEST_DIR"' EXIT

cargo test --manifest-path "$MALACHITE_PALETTE_ROOT/Cargo.toml" \
    -p malachite-essential-daemon system_colors::tests
rustc --edition=2024 --test "$MALACHITE_PALETTE_ROOT/tools/tests/system-colors-host.rs" \
    -o "$MALACHITE_PALETTE_TEST_DIR/host-tests"
"$MALACHITE_PALETTE_TEST_DIR/host-tests"

cd "$MALACHITE_PALETTE_ROOT/ui/flutter"
flutter test test/system_colors_test.dart test/system_colors_preview_test.dart \
    test/system_colors_monitor_test.dart test/backend_connection_test.dart
