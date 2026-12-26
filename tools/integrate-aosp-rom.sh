#!/usr/bin/env bash
set -euo pipefail

MALACHITE_PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

usage() {
    cat <<'EOF'
Usage:
  tools/integrate-aosp-rom.sh <aosp-root>
  tools/integrate-aosp-rom.sh <aosp-root> <product-makefile> <boardconfig>

Builds and verifies Malachite Essential, then stages a self-contained integration
at vendor/malachite-essential in an existing AOSP ROM source tree.

With the optional device-tree file arguments, the script also adds both exact
include lines idempotently. Paths may be absolute or relative to <aosp-root>.
With only <aosp-root>, it stages the bundle and prints the two lines.
EOF
}

if [ "$#" -ne 1 ] && [ "$#" -ne 3 ]; then
    usage >&2
    exit 2
fi

MALACHITE_AOSP_ROOT="$(readlink -f "$1")"
MALACHITE_DESTINATION="$MALACHITE_AOSP_ROOT/vendor/malachite-essential"

[ -f "$MALACHITE_AOSP_ROOT/build/make/core/envsetup.mk" ] || {
    echo "Not an AOSP source root: $MALACHITE_AOSP_ROOT" >&2
    exit 1
}

if [ -e "$MALACHITE_DESTINATION" ]; then
    echo "Destination already exists: $MALACHITE_DESTINATION" >&2
    echo "Remove or archive it explicitly before staging a replacement." >&2
    exit 1
fi

MALACHITE_PRODUCT_INCLUDE='$(call inherit-product, vendor/malachite-essential/malachite-essential.mk)'
MALACHITE_BOARD_INCLUDE='include vendor/malachite-essential/BoardConfigMalachiteEssential.mk'
MALACHITE_WIRED=0

resolve_tree_file() {
    local MALACHITE_REQUESTED="$1"
    local MALACHITE_RESOLVED
    case "$MALACHITE_REQUESTED" in
        /*) MALACHITE_RESOLVED="$(readlink -f "$MALACHITE_REQUESTED")" ;;
        *) MALACHITE_RESOLVED="$(readlink -f "$MALACHITE_AOSP_ROOT/$MALACHITE_REQUESTED")" ;;
    esac
    case "$MALACHITE_RESOLVED" in
        "$MALACHITE_AOSP_ROOT"/*) ;;
        *)
            echo "Device-tree file is outside the AOSP root: $MALACHITE_REQUESTED" >&2
            exit 1
            ;;
    esac
    [ -f "$MALACHITE_RESOLVED" ] || {
        echo "Device-tree file does not exist: $MALACHITE_RESOLVED" >&2
        exit 1
    }
    printf '%s\n' "$MALACHITE_RESOLVED"
}

append_include_once() {
    local MALACHITE_FILE="$1"
    local MALACHITE_LINE="$2"
    if grep -Fxq "$MALACHITE_LINE" "$MALACHITE_FILE"; then
        return 0
    fi
    printf '\n# Malachite Essential\n%s\n' "$MALACHITE_LINE" >>"$MALACHITE_FILE"
}

if [ "$#" -eq 3 ]; then
    MALACHITE_PRODUCT_FILE="$(resolve_tree_file "$2")"
    MALACHITE_BOARD_FILE="$(resolve_tree_file "$3")"
    for MALACHITE_DEVICE_TREE_FILE in "$MALACHITE_PRODUCT_FILE" "$MALACHITE_BOARD_FILE"; do
        [ -w "$MALACHITE_DEVICE_TREE_FILE" ] || {
            echo "Device-tree file is not writable: $MALACHITE_DEVICE_TREE_FILE" >&2
            exit 1
        }
    done
fi

"$MALACHITE_PROJECT_ROOT/tools/export-aosp-bundle.sh" "$MALACHITE_DESTINATION"

if [ "$#" -eq 3 ]; then
    append_include_once "$MALACHITE_PRODUCT_FILE" "$MALACHITE_PRODUCT_INCLUDE"
    append_include_once "$MALACHITE_BOARD_FILE" "$MALACHITE_BOARD_INCLUDE"
    MALACHITE_WIRED=1
fi

cat <<EOF

AOSP_INTEGRATION=PASS
STAGED_AT=$MALACHITE_DESTINATION
DEVICE_TREE_WIRED=$MALACHITE_WIRED
EOF

if [ "$MALACHITE_WIRED" -eq 0 ]; then
    cat <<EOF
Add this line to the Malachite product makefile:

  $MALACHITE_PRODUCT_INCLUDE

Add this line to device/xiaomi/malachite/BoardConfig.mk:

  $MALACHITE_BOARD_INCLUDE
EOF
fi

cat <<EOF
Before building, review the native touch platform exception:

  python3 vendor/malachite-essential/tools/prepare-aosp-touch-policy.py "$MALACHITE_AOSP_ROOT"

This is a preview, not an automatic policy modification. Follow the staged
docs/ROM_INTEGRATION.md and apply only after maintainer review.
Then run the normal ROM build. For a focused validation first:

  m MalachiteEssential malachite_daemon malachite_ctl selinux_policy
EOF
