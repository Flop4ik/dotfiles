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

make_thumb() {
    local src="$1" out="$2"
    command -v magick >/dev/null 2>&1 || return 1
    magick "${src}[0]" -auto-orient -thumbnail "176x176^" -gravity center -extent "176x176" "$out" 2>/dev/null
}

prefetch_art() {
    local url="$1" raw="$2" out="$3" key="$4"
    (
        if command -v flock >/dev/null 2>&1; then
            exec 9>"${ART_CACHE}/${key}.lock"
            flock -n 9 || exit 0
        fi
        curl -fsSL --max-time 4 "$url" -o "$raw" 2>/dev/null || exit 0
        make_thumb "$raw" "$out" || true
    ) >/dev/null 2>&1 &
    disown 2>/dev/null || true
}

resolve_art() {
    local url="$1" raw_path="" hash out_png
    [ -n "$url" ] || return 0
    mkdir -p "$ART_CACHE"

    case "$url" in
        file://*)
            raw_path="$(python3 -c 'import sys, urllib.parse; print(urllib.parse.unquote(sys.stdin.read().strip()[7:]))' <<< "$url")"
            [ -f "$raw_path" ] || return 0
            hash="$(printf '%s' "$url" | md5sum | cut -d' ' -f1)"
            out_png="${ART_CACHE}/${hash}.png"
            if [ ! -f "$out_png" ] || [ "$raw_path" -nt "$out_png" ]; then
                make_thumb "$raw_path" "$out_png" || out_png="$raw_path"
            fi
            printf '%s' "$out_png"
            ;;
        http://*|https://*)
            hash="$(printf '%s' "$url" | md5sum | cut -d' ' -f1)"
            raw_path="${ART_CACHE}/${hash}.orig"
            out_png="${ART_CACHE}/${hash}.png"

            if [ ! -f "$out_png" ]; then
                if [ -f "$raw_path" ]; then
                    make_thumb "$raw_path" "$out_png" || return 0
                else
                    # Fetch in the background; do not block the menu on the network.
                    prefetch_art "$url" "$raw_path" "$out_png" "$hash"
                    return 0
                fi
            fi
            printf '%s' "$out_png"
            ;;
    esac
}

volume_state() {
    local raw=""
    VOL_PCT=0
    VOL_MUTED=0

    if command -v wpctl >/dev/null 2>&1; then
        raw="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)"
    fi

    if [ -n "$raw" ]; then
        VOL_PCT="$(awk '/Volume:/ {printf "%d", $2 * 100}' <<< "$raw")"
        case "$raw" in
            *MUTED*) VOL_MUTED=1 ;;
        esac
    elif command -v pamixer >/dev/null 2>&1; then
        VOL_PCT="$(pamixer --get-volume 2>/dev/null || echo 0)"
        pamixer --get-mute >/dev/null 2>&1 && VOL_MUTED=1 || VOL_MUTED=0
    fi

}

volume_up() {
    command -v wpctl >/dev/null 2>&1 || return 0
    wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true
    wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+ >/dev/null 2>&1 || true
}

volume_down() {
    command -v wpctl >/dev/null 2>&1 || return 0
    wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- >/dev/null 2>&1 || true
}

volume_mute() {
    if command -v wpctl >/dev/null 2>&1; then
        wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle >/dev/null 2>&1 || true
    elif command -v pamixer >/dev/null 2>&1; then
        pamixer --toggle-mute >/dev/null 2>&1 || true
    fi
}

ICON_PREV="󰒮"
ICON_NEXT="󰒭"
ICON_LOOP="󰑗"
ICON_SHUFFLE="󰒞"
ICON_VOL_DOWN="󰕿"
ICON_VOL_MUTE="󰝟"
ICON_VOL_UP="󰕾"
ICON_PLAYER="󰓃"

PLAYER_COUNT="$(printf '%s\n' "$PLAYERS" | wc -l)"

while :; do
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

    volume_state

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

    if [ "$VOL_MUTED" -eq 1 ]; then
        VOLUME_STR="${VOL_PCT}% muted"
    else
        VOLUME_STR="${VOL_PCT}%"
    fi

    MESG="<span size='large' weight='bold'>${TITLE_ESC}</span>
<span alpha='85%'>${SUBTITLE_ESC}</span>
<span size='small' alpha='65%'>${META_ESC}</span>
<span size='small' alpha='55%'>Volume ${VOLUME_STR}</span>"

    THEME_OVERRIDE=""
    if [ -n "$ART_FILE" ] && [ -f "$ART_FILE" ]; then
        THEME_OVERRIDE="artbox { background-image: url(\"${ART_FILE}\", height); }"
    fi

    build_menu() {
        printf '%s\n' "$ICON_PREV"
        printf '%s\n' "$ICON_TOGGLE"
        printf '%s\n' "$ICON_NEXT"
        printf '%s\n' "$ICON_LOOP"
        printf '%s\n' "$ICON_SHUFFLE"
        printf '%s\n' "$ICON_PLAYER"
        printf '%s\n' "$ICON_VOL_DOWN"
        printf '%s\n' "$ICON_VOL_MUTE"
        printf '%s\n' "$ICON_VOL_UP"
    }

    ROFI_ARGS=(
        -dmenu
        -mesg "$MESG"
        -selected-row 1
        -hover-select
        -me-select-entry ""
        -me-accept-entry "MousePrimary"
        -theme "${MEDIA_THEME}"
    )
    if [ -n "$THEME_OVERRIDE" ]; then
        ROFI_ARGS+=( -theme-str "$THEME_OVERRIDE" )
    fi

    CHOICE="$(build_menu | rofi "${ROFI_ARGS[@]}")" || exit 0

    case "$CHOICE" in
        "$ICON_TOGGLE")
            pctl play-pause
            break
            ;;
        "$ICON_NEXT")
            pctl next
            break
            ;;
        "$ICON_PREV")
            pctl previous
            break
            ;;
        "$ICON_LOOP")
            case "$LOOP" in
                None) pctl loop Playlist ;;
                Playlist) pctl loop Track ;;
                *) pctl loop None ;;
            esac
            break
            ;;
        "$ICON_SHUFFLE")
            if [ "$SHUFFLE" = "On" ]; then
                pctl shuffle Off
            else
                pctl shuffle On
            fi
            break
            ;;
        "$ICON_PLAYER")
            NEXT_PLAYER="$(printf '%s\n' "$PLAYERS" | rofi -dmenu -i -p "Select Player" -theme "${FALLBACK_THEME}")" || exit 0
            if [ -n "$NEXT_PLAYER" ]; then
                echo "$NEXT_PLAYER" > "$ACTIVE_FILE"
                PLAYER="$NEXT_PLAYER"
                continue
            fi
            ;;
        "$ICON_VOL_DOWN")
            volume_down
            continue
            ;;
        "$ICON_VOL_MUTE")
            volume_mute
            continue
            ;;
        "$ICON_VOL_UP")
            volume_up
            continue
            ;;
        *)
            exit 0
            ;;
    esac
done
