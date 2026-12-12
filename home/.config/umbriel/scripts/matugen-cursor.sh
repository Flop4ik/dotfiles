#!/usr/bin/env bash
# Recolour the Catppuccin cursor set with matugen's Material You palette.
# Called by set-wallpaper.sh after matugen has written ~/.config/hypr/colors.lua.
set -euo pipefail

COLORS="${HOME}/.config/hypr/colors.lua"
DEST="${HOME}/.local/share/icons/matugen-cursors"
CACHE_KEY="${HOME}/.cache/matugen-cursor-key"
THEME="matugen-cursors"

[ -f "$COLORS" ] || exit 0

hex() {
    sed -n "s/^[[:space:]]*$1 = \"\([0-9a-fA-F]\{6\}\)\".*/\1/p" "$COLORS" | head -n 1
}

PRIMARY="$(hex primary)"
SURFACE="$(hex surface)"
ON_SURFACE="$(hex on_surface)"

MODE="${1:-}"
if [ -z "$MODE" ]; then
    MODE="$(cat "${HOME}/.cache/theme_mode" 2>/dev/null || echo dark)"
fi

# Dark outline on a light desktop, dark outline on a dark desktop.
if [ "$MODE" = "light" ] && [ -n "$ON_SURFACE" ]; then
    BASE="$ON_SURFACE"
else
    BASE="$SURFACE"
fi

[ -n "$PRIMARY" ] && [ -n "$BASE" ] || exit 0

KEY="${PRIMARY}-${BASE}"
if [ -f "$CACHE_KEY" ] && [ "$(cat "$CACHE_KEY")" = "$KEY" ] && [ -f "$DEST/manifest.hl" ]; then
    : # palette unchanged, keep the current theme
else
    python3 "${HOME}/.config/umbriel/scripts/gen_cursor.py" "$PRIMARY" "$BASE"
    printf '%s\n' "$KEY" > "$CACHE_KEY"
fi

# Older sessions (and some X11 apps) still ask for the Catppuccin name from
# XCURSOR_THEME. Point that name at the generated theme too, so the running
# session switches without a re-login.
ALIAS="${HOME}/.icons/catppuccin-mocha-mauve-cursors"
if [ ! -e "$ALIAS" ] || [ -L "$ALIAS" ]; then
    mkdir -p "${HOME}/.icons"
    ln -sfn "$DEST" "$ALIAS"
fi

# Tell GTK apps and the running compositor about the new cursor theme.
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface cursor-theme "$THEME" >/dev/null 2>&1 || true
fi
if command -v umbriel >/dev/null 2>&1; then
    umbriel config set input.cursor.theme "\"$THEME\"" >/dev/null 2>&1 || true
fi
