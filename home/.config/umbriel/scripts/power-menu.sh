#!/usr/bin/env bash
set -euo pipefail

if ! command -v wlogout >/dev/null 2>&1; then
    notify-send -a "Power Menu" "wlogout is not installed"
    exit 1
fi

# Keep the 3x2 grid compact instead of letting wlogout fill the whole display.
MARGIN_LR=260
MARGIN_TB=160

if command -v umbriel >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    read -r SCREEN_W SCREEN_H < <(
        umbriel outputs --json 2>/dev/null |
            jq -r '[.[] | select(.focused == true)][0] | "\(.usable_area.width) \(.usable_area.height)"' 2>/dev/null
    ) || true

    if [[ "${SCREEN_W:-}" =~ ^[0-9]+$ ]] && [[ "${SCREEN_H:-}" =~ ^[0-9]+$ ]]; then
        GRID_W=720
        GRID_H=460
        MARGIN_LR=$(( (SCREEN_W - GRID_W) / 2 ))
        MARGIN_TB=$(( (SCREEN_H - GRID_H) / 2 ))
        [ "$MARGIN_LR" -lt 40 ] && MARGIN_LR=40
        [ "$MARGIN_TB" -lt 40 ] && MARGIN_TB=40
    fi
fi

exec wlogout \
    --protocol layer-shell \
    --buttons-per-row 3 \
    --show-binds \
    --margin-left "$MARGIN_LR" \
    --margin-right "$MARGIN_LR" \
    --margin-top "$MARGIN_TB" \
    --margin-bottom "$MARGIN_TB" \
    --column-spacing 14 \
    --row-spacing 14
