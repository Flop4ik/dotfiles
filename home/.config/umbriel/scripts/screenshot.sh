#!/usr/bin/env bash
set -euo pipefail

DIR="${HOME}/Pictures/Screenshots"
mkdir -p "${DIR}"
FILE="${DIR}/Screenshot_$(date +%Y%m%d_%H%M%S).png"

case "${1:-area}" in
    area)
        GEOM="$(slurp)" || exit 0
        grim -g "$GEOM" "$FILE"
        ;;
    screen)
        grim "$FILE"
        ;;
    window)
        GEOM="$(hyprctl -j activewindow | jq -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')"
        grim -g "$GEOM" "$FILE"
        ;;
    *)
        echo "Usage: $0 [area|screen|window]" >&2
        exit 1
        ;;
esac

wl-copy < "$FILE"
if command -v notify-send >/dev/null 2>&1; then
    notify-send -a "Screenshot" -i "$FILE" "Screenshot Captured" "Copied to clipboard & saved to $(basename "$FILE")"
fi
