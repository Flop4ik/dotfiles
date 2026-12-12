#!/usr/bin/env bash
# Tint wlogout's PNG icons with matugen's on_surface colour.
set -euo pipefail

COLORS="${HOME}/.config/hypr/colors.lua"
SRC="/usr/share/wlogout/icons"
DEST="${HOME}/.cache/wlogout-icons"

[ -f "$COLORS" ] || exit 0
command -v magick >/dev/null 2>&1 || exit 0

COLOR="$(sed -n 's/^[[:space:]]*on_surface = "\([0-9a-fA-F]\{6\}\)".*/\1/p' "$COLORS" | head -n 1)"
[ -n "$COLOR" ] || exit 0

mkdir -p "$DEST"
for icon in "$SRC"/*.png; do
    [ -f "$icon" ] || continue
    magick "$icon" -fill "#${COLOR}" -colorize 100 "$DEST/$(basename "$icon")"
done
