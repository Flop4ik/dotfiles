#!/usr/bin/env bash
set -euo pipefail

WALL_DIR="${HOME}/Pictures/Wallpapers"
THUMB_DIR="${HOME}/.cache/wall-thumbs"
SET_SCRIPT="${HOME}/.config/umbriel/scripts/set-wallpaper.sh"
ROFI_THEME="${HOME}/.config/rofi/wallpaper.rasi"

mkdir -p "${THUMB_DIR}"

# Seed system wallpapers if user folder is empty
if mkdir -p "${WALL_DIR}" 2>/dev/null; then
    if [ -z "$(find -L "${WALL_DIR}" -maxdepth 2 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | head -n 1)" ]; then
        for src in /usr/share/hypr/wall*.png /usr/share/endeavouros/backgrounds/*.png; do
            [ -f "$src" ] && ln -sf "$src" "${WALL_DIR}/$(basename "$src")"
        done
    fi
fi

mapfile -t WALLS < <(find -L "${WALL_DIR}" -maxdepth 2 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort)
if [ ${#WALLS[@]} -eq 0 ]; then
    mapfile -t WALLS < <(find /usr/share/endeavouros/backgrounds /usr/share/hypr -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort)
fi

if [ ${#WALLS[@]} -eq 0 ]; then
    notify-send -a "Wallpaper Menu" "No wallpapers found" "Add images to ${WALL_DIR}"
    exit 1
fi

# Generate missing thumbnails quickly using ImageMagick
for img in "${WALLS[@]}"; do
    hash_name="$(printf '%s' "$img" | md5sum | awk '{print $1}').png"
    thumb="${THUMB_DIR}/${hash_name}"
    if [ ! -f "$thumb" ] || [ "$img" -nt "$thumb" ]; then
        magick "$img"[0] -auto-orient -thumbnail "360x220^" -gravity center -extent "360x220" "$thumb" 2>/dev/null &
    fi
done
wait

build_menu() {
    for img in "${WALLS[@]}"; do
        name="$(basename "$img")"
        hash_name="$(printf '%s' "$img" | md5sum | awk '{print $1}').png"
        thumb="${THUMB_DIR}/${hash_name}"
        if [ -f "$thumb" ]; then
            printf '%s\0icon\x1f%s\n' "$name" "$thumb"
        else
            printf '%s\0icon\x1f%s\n' "$name" "$img"
        fi
    done
}

CHOICE="$(build_menu | rofi -dmenu -i -p "Wallpapers" -show-icons -theme "${ROFI_THEME}")" || exit 0

case "$CHOICE" in
    "")
        exit 0
        ;;
    *)
        for img in "${WALLS[@]}"; do
            if [ "$(basename "$img")" = "$CHOICE" ]; then
                exec "${SET_SCRIPT}" "$img"
            fi
        done
        ;;
esac
