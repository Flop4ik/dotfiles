#!/usr/bin/env bash
set -euo pipefail

MEDIA_THEME="${HOME}/.config/rofi/mediaplayer.rasi"
FALLBACK_THEME="${HOME}/.config/rofi/menu.rasi"
ART_CACHE="${HOME}/.cache/media-art"

if ! command -v playerctl >/dev/null 2>&1; then
    notify-send -a "Media Player" "playerctl not installed"
    exit 1
fi

PLAYERS="$(playerctl -l 2>/dev/null || true)"
if [ -z "$PLAYERS" ]; then
    rofi -e "No active media players found." -theme "${FALLBACK_THEME}"
    exit 0
fi

ACTIVE_FILE="${HOME}/.cache/active_player"
PLAYER=""
if [ -f "$ACTIVE_FILE" ]; then
    SAVED="$(cat "$ACTIVE_FILE")"
    if printf '%s\n' "$PLAYERS" | grep -qxF "$SAVED"; then
        PLAYER="$SAVED"
    fi
fi
[ -z "$PLAYER" ] && PLAYER="$(printf '%s\n' "$PLAYERS" | head -n 1)"

pctl() {
    playerctl -p "$PLAYER" "$@"
}

escape_markup() {
    python3 -c 'import html, sys; print(html.escape(sys.stdin.read().rstrip("\n"), quote=False))' <<< "$1"
}

truncate_str() {
    local text="$1" max_len="$2"
    python3 -c '
import sys
s = sys.stdin.read().rstrip("\n")
n = int(sys.argv[1])
print(s if len(s) <= n else s[: max(0, n - 3)].rstrip() + "...")
' "$max_len" <<< "$text"
}

resolve_art() {
    local url="$1" raw_path="" hash out_png
    [ -n "$url" ] || return 0
    mkdir -p "$ART_CACHE"

    case "$url" in
        file://*)
            raw_path="$(python3 -c 'import sys, urllib.parse; print(urllib.parse.unquote(sys.stdin.read().strip()[7:]))' <<< "$url")"
            [ -f "$raw_path" ] || return 0
            ;;
        http://*|https://*)
            hash="$(printf '%s' "$url" | md5sum | cut -d' ' -f1)"
            raw_path="${ART_CACHE}/${hash}.orig"
            if [ ! -f "$raw_path" ]; then
                curl -fsSL --max-time 2 "$url" -o "$raw_path" 2>/dev/null || return 0
            fi
            ;;
        *)
            return 0
            ;;
    esac

    hash="$(printf '%s' "$url" | md5sum | cut -d' ' -f1)"
    out_png="${ART_CACHE}/${hash}.png"
    if [ ! -f "$out_png" ] || [ "$raw_path" -nt "$out_png" ]; then
        if command -v magick >/dev/null 2>&1; then
            magick "${raw_path}[0]" -auto-orient -thumbnail "176x176^" -gravity center -extent "176x176" "$out_png" 2>/dev/null || return 0
        else
            out_png="$raw_path"
        fi
    fi
    printf '%s' "$out_png"
}

STATUS="$(pctl status 2>/dev/null || echo "Stopped")"
TITLE="$(pctl metadata title 2>/dev/null || echo "Unknown Track")"
ARTIST="$(pctl metadata artist 2>/dev/null || echo "Unknown Artist")"
ALBUM="$(pctl metadata album 2>/dev/null || echo "")"
POS="$(pctl position --format '{{duration(position)}}' 2>/dev/null || echo "")"
LEN="$(pctl metadata --format '{{duration(mpris:length)}}' 2>/dev/null || echo "")"
LOOP="$(pctl loop 2>/dev/null || echo "None")"
SHUFFLE="$(pctl shuffle 2>/dev/null || echo "Off")"
ART_URL="$(pctl metadata mpris:artUrl 2>/dev/null || echo "")"
ART_FILE="$(resolve_art "$ART_URL")"

ICON_PREV="󰒮"
ICON_NEXT="󰒭"
if [ "$STATUS" = "Playing" ]; then
    ICON_TOGGLE=""
else
    ICON_TOGGLE=""
fi

case "$LOOP" in
    Playlist) ICON_LOOP="󰑖" ;;
    Track)    ICON_LOOP="󰑘" ;;
    *)        ICON_LOOP="󰑗" ;;
esac

if [ "$SHUFFLE" = "On" ]; then
    ICON_SHUFFLE="󰒟"
else
    ICON_SHUFFLE="󰒞"
fi
ICON_PLAYER="󰓃"

TIME_STR=""
if [ -n "$POS" ] && [ -n "$LEN" ]; then
    TIME_STR="  •  ${POS} / ${LEN}"
fi

SUBTITLE="${ARTIST}"
[ -n "$ALBUM" ] && SUBTITLE="${ARTIST} — ${ALBUM}"

TITLE_SHORT="$(truncate_str "$TITLE" 30)"
SUBTITLE_SHORT="$(truncate_str "$SUBTITLE" 38)"

TITLE_ESC="$(escape_markup "$TITLE_SHORT")"
SUBTITLE_ESC="$(escape_markup "$SUBTITLE_SHORT")"
META_ESC="$(escape_markup "${PLAYER} (${STATUS})${TIME_STR}")"

MESG="<span size='large' weight='bold'>${TITLE_ESC}</span>
<span alpha='85%'>${SUBTITLE_ESC}</span>
<span size='small' alpha='65%'>${META_ESC}</span>"

PLAYER_COUNT="$(printf '%s\n' "$PLAYERS" | wc -l)"
COLS=5
if [ "$PLAYER_COUNT" -gt 1 ]; then
    COLS=6
fi

THEME_OVERRIDE="listview { columns: ${COLS}; }"
if [ -n "$ART_FILE" ] && [ -f "$ART_FILE" ]; then
    THEME_OVERRIDE="${THEME_OVERRIDE} artbox { background-image: url(\"${ART_FILE}\", height); }"
fi

build_menu() {
    printf '%s\n' "$ICON_PREV"
    printf '%s\n' "$ICON_TOGGLE"
    printf '%s\n' "$ICON_NEXT"
    printf '%s\n' "$ICON_LOOP"
    printf '%s\n' "$ICON_SHUFFLE"
    if [ "$PLAYER_COUNT" -gt 1 ]; then
        printf '%s\n' "$ICON_PLAYER"
    fi
}

CHOICE="$(build_menu | rofi -dmenu -mesg "$MESG" -selected-row 1 -hover-select -me-select-entry "" -me-accept-entry "MousePrimary" -theme "${MEDIA_THEME}" -theme-str "${THEME_OVERRIDE}")" || exit 0

case "$CHOICE" in
    "$ICON_TOGGLE")
        pctl play-pause
        ;;
    "$ICON_NEXT")
        pctl next
        ;;
    "$ICON_PREV")
        pctl previous
        ;;
    "$ICON_LOOP")
        case "$LOOP" in
            None) pctl loop Playlist ;;
            Playlist) pctl loop Track ;;
            *) pctl loop None ;;
        esac
        ;;
    "$ICON_SHUFFLE")
        if [ "$SHUFFLE" = "On" ]; then
            pctl shuffle Off
        else
            pctl shuffle On
        fi
        ;;
    "$ICON_PLAYER")
        NEXT_PLAYER="$(printf '%s\n' "$PLAYERS" | rofi -dmenu -i -p "Select Player" -theme "${FALLBACK_THEME}")" || exit 0
        if [ -n "$NEXT_PLAYER" ]; then
            echo "$NEXT_PLAYER" > "$ACTIVE_FILE"
        fi
        ;;
esac
