#!/usr/bin/env bash
set -euo pipefail

WALL_DIR="${HOME}/Pictures/Wallpapers"
CACHE_WALL="${HOME}/.cache/current_wallpaper"
CACHE_MODE="${HOME}/.cache/theme_mode"
CACHE_ACCENT="${HOME}/.cache/theme_accent"
CACHE_TRANSITION="${HOME}/.cache/wall_transition"
CACHE_TRANSITION_IDX="${HOME}/.cache/wall_transition_idx"
MATUGEN_CFG="${HOME}/.config/matugen/config.toml"
PINK_SEED="#f472b6"

seed_wallpapers() {
    if mkdir -p "${WALL_DIR}" 2>/dev/null; then
        if [ -z "$(find "${WALL_DIR}" -maxdepth 2 \( -type f -o -type l \) \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | head -n 1)" ]; then
            for src in /usr/share/hypr/wall*.png /usr/share/endeavouros/backgrounds/*.png; do
                [ -f "$src" ] && ln -sf "$src" "${WALL_DIR}/$(basename "$src")"
            done
        fi
    fi
}

find_default_wallpaper() {
    local found=""
    if [ -d "${WALL_DIR}" ]; then
        found="$(find -L "${WALL_DIR}" -maxdepth 2 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort | head -n 1)"
    fi
    if [ -z "$found" ]; then
        found="$(find /usr/share/endeavouros/backgrounds /usr/share/hypr -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort | head -n 1)"
    fi
    printf '%s\n' "$found"
}

get_mode() {
    if [ -f "${CACHE_MODE}" ]; then
        cat "${CACHE_MODE}"
    else
        echo "dark"
    fi
}

get_accent() {
    if [ -f "${CACHE_ACCENT}" ]; then
        cat "${CACHE_ACCENT}"
    else
        echo "pink"
    fi
}

get_transition() {
    if [ -f "${CACHE_TRANSITION}" ]; then
        cat "${CACHE_TRANSITION}"
    else
        echo "expressive"
    fi
}

resolve_session_env() {
    local runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -d "$runtime_dir" ]; then
        local sock
        sock="$(find "$runtime_dir" -maxdepth 1 -type s -name 'wayland-*' ! -name '*.lock' 2>/dev/null | sort | head -n 1 || true)"
        if [ -n "$sock" ]; then
            export WAYLAND_DISPLAY="$(basename "$sock")"
        fi
    fi
    if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -d "${runtime_dir}/hypr" ]; then
        local sig
        sig="$(find "${runtime_dir}/hypr" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -n 1 || true)"
        if [ -n "$sig" ]; then
            export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$sig")"
        fi
    fi
}

get_fps() {
    local fps="60"
    if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v jq >/dev/null 2>&1; then
        fps="$(hyprctl monitors -j 2>/dev/null | jq -r '[.[] | select(.focused == true).refreshRate] | first // 60 | round' 2>/dev/null || echo 60)"
    fi
    if ! [[ "${fps:-}" =~ ^[0-9]+$ ]] || [ "$fps" -lt 30 ]; then
        fps=60
    elif [ "$fps" -gt 300 ]; then
        fps=300
    fi
    printf '%s\n' "$fps"
}

get_cursor_pos() {
    if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        local pos
        pos="$(hyprctl cursorpos 2>/dev/null | tr -d ' ' || true)"
        if [[ "$pos" =~ ^[0-9]+,[0-9]+$ ]]; then
            printf '%s\n' "$pos"
            return 0
        fi
    fi
    echo "0.5,0.5"
}

ensure_awww() {
    resolve_session_env
    if [ -z "${WAYLAND_DISPLAY:-}" ]; then
        return 1
    fi
    if awww query >/dev/null 2>&1; then
        return 0
    fi
    pkill -x awww-daemon >/dev/null 2>&1 || true
    awww-daemon >/dev/null 2>&1 &
    disown
    for _ in $(seq 1 30); do
        if awww query >/dev/null 2>&1; then
            return 0
        fi
        sleep 0.1
    done
    return 1
}

run_awww_img() {
    local wall="$1"
    shift
    if awww img "$wall" "$@" >/dev/null 2>&1; then
        return 0
    fi
    awww img "$wall" --transition-type simple --transition-fps "$(get_fps)" --transition-duration 0.6 >/dev/null 2>&1 \
        || awww img "$wall" --transition-type none
}

animate_wallpaper() {
    local wall="$1"
    local is_init="${2:-0}"
    local fps
    fps="$(get_fps)"

    if [ "$is_init" -eq 1 ]; then
        run_awww_img "$wall" \
            --transition-type fade \
            --transition-bezier 0.05,0.7,0.1,1.0 \
            --transition-fps "$fps" \
            --transition-duration 0.8
        return $?
    fi

    local style
    style="$(get_transition)"
    if [ "$style" = "expressive" ]; then
        local modes=(wave grow wipe outer)
        local idx=0
        if [ -f "${CACHE_TRANSITION_IDX}" ]; then
            idx="$(cat "${CACHE_TRANSITION_IDX}" 2>/dev/null || echo 0)"
        fi
        [[ "$idx" =~ ^[0-9]+$ ]] || idx=0
        style="${modes[$((idx % ${#modes[@]}))]}"
        echo $(( (idx + 1) % ${#modes[@]} )) > "${CACHE_TRANSITION_IDX}" 2>/dev/null || true
    fi

    local pos
    pos="$(get_cursor_pos)"

    case "$style" in
        wave)
            run_awww_img "$wall" \
                --transition-type wave \
                --transition-angle 35 \
                --transition-wave 32,24 \
                --transition-bezier 0.05,0.7,0.1,1.0 \
                --transition-fps "$fps" \
                --transition-duration 1.5
            ;;
        grow)
            run_awww_img "$wall" \
                --transition-type grow \
                --transition-pos "$pos" \
                --invert-y \
                --transition-bezier 0.05,0.7,0.1,1.0 \
                --transition-fps "$fps" \
                --transition-duration 1.35
            ;;
        outer)
            run_awww_img "$wall" \
                --transition-type outer \
                --transition-pos 0.5,0.5 \
                --transition-bezier 0.05,0.7,0.1,1.0 \
                --transition-fps "$fps" \
                --transition-duration 1.35
            ;;
        wipe)
            run_awww_img "$wall" \
                --transition-type wipe \
                --transition-angle 30 \
                --transition-bezier 0.2,0.0,0.0,1.0 \
                --transition-fps "$fps" \
                --transition-duration 1.25
            ;;
        fade|*)
            run_awww_img "$wall" \
                --transition-type fade \
                --transition-bezier 0.2,0.0,0.0,1.0 \
                --transition-fps "$fps" \
                --transition-duration 1.2
            ;;
    esac
}

get_notify_icon() {
    local wall="$1"
    local hash_name thumb
    hash_name="$(printf '%s' "$wall" | md5sum | awk '{print $1}').png"
    thumb="${HOME}/.cache/wall-thumbs/${hash_name}"
    if [ -f "$thumb" ]; then
        printf '%s\n' "$thumb"
    else
        echo "preferences-desktop-wallpaper"
    fi
}

apply_wallpaper() {
    local wall="$1"
    local mode="$2"
    local accent="$3"
    local skip_notify="${4:-0}"

    if [ ! -f "$wall" ]; then
        echo "Wallpaper not found: $wall" >&2
        exit 1
    fi

    resolve_session_env
    mkdir -p "$(dirname "${CACHE_WALL}")" 2>/dev/null || true
    echo "$wall" > "${CACHE_WALL}" 2>/dev/null || true
    echo "$mode" > "${CACHE_MODE}" 2>/dev/null || true
    echo "$accent" > "${CACHE_ACCENT}" 2>/dev/null || true

    # Generate Material 3 palette (pink accent by default, or wallpaper-derived)
    if [ "$accent" = "wallpaper" ]; then
        matugen --config "${MATUGEN_CFG}" image "$wall" --source-color-index 0 -m "$mode" >/dev/null
    else
        matugen --config "${MATUGEN_CFG}" color hex "${PINK_SEED}" -t scheme-tonal-spot -m "$mode" >/dev/null
    fi

    # Keep the pointer and logout icons in the same Material You palette.
    "${HOME}/.config/umbriel/scripts/matugen-cursor.sh" "$mode" || true
    "${HOME}/.config/umbriel/scripts/wlogout-icons.sh" || true

    # Animate wallpaper transition smoothly first so app reloads cannot block it
    if ensure_awww; then
        animate_wallpaper "$wall" "$skip_notify"
    fi

    # Sync GTK color-scheme preference if gsettings exists
    if command -v gsettings >/dev/null 2>&1; then
        if [ "$mode" = "light" ]; then
            gsettings set org.gnome.desktop.interface color-scheme 'prefer-light' >/dev/null 2>&1 || true
        else
            gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' >/dev/null 2>&1 || true
        fi
    fi

    # Reload running apps cleanly
    if pgrep -x waybar >/dev/null 2>&1; then
        pkill -SIGUSR2 waybar || true
    fi
    if pgrep -x swaync >/dev/null 2>&1; then
        swaync-client -rs >/dev/null 2>&1 || true
    fi
    if pgrep -x kitty >/dev/null 2>&1; then
        pkill -SIGUSR1 kitty || true
    fi
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        hyprctl reload >/dev/null 2>&1 || true
    fi

    if [ "$skip_notify" -eq 0 ] && command -v notify-send >/dev/null 2>&1 && pgrep -x swaync >/dev/null 2>&1; then
        notify-send -a "Material 3 Theme" -i "$(get_notify_icon "$wall")" "Theme Updated" "$(basename "$wall") (${mode} • ${accent})"
    fi
}

seed_wallpapers
MODE="$(get_mode)"
ACCENT="$(get_accent)"

resolve_current_wall() {
    local wall=""
    if [ -f "${CACHE_WALL}" ]; then
        wall="$(cat "${CACHE_WALL}")"
    fi
    if [ -z "$wall" ] || [ ! -f "$wall" ]; then
        wall="$(find_default_wallpaper)"
    fi
    printf '%s\n' "$wall"
}

case "${1:-}" in
    --init)
        WALL="$(resolve_current_wall)"
        if [ -n "$WALL" ]; then
            apply_wallpaper "$WALL" "$MODE" "$ACCENT" 1
        fi
        ;;
    --toggle-mode)
        if [ "$MODE" = "dark" ]; then
            MODE="light"
        else
            MODE="dark"
        fi
        WALL="$(resolve_current_wall)"
        apply_wallpaper "$WALL" "$MODE" "$ACCENT" 0
        ;;
    --toggle-accent)
        if [ "$ACCENT" = "pink" ]; then
            ACCENT="wallpaper"
        else
            ACCENT="pink"
        fi
        WALL="$(resolve_current_wall)"
        apply_wallpaper "$WALL" "$MODE" "$ACCENT" 0
        ;;
    --cycle-transition)
        CURRENT_T="$(get_transition)"
        case "$CURRENT_T" in
            expressive) NEXT_T="wave" ;;
            wave)       NEXT_T="grow" ;;
            grow)       NEXT_T="wipe" ;;
            wipe)       NEXT_T="outer" ;;
            outer)      NEXT_T="fade" ;;
            *)          NEXT_T="expressive" ;;
        esac
        mkdir -p "$(dirname "${CACHE_TRANSITION}")" 2>/dev/null || true
        echo "$NEXT_T" > "${CACHE_TRANSITION}"
        if command -v notify-send >/dev/null 2>&1 && pgrep -x swaync >/dev/null 2>&1; then
            notify-send -a "Wallpaper Animation" "Transition Style" "Set to: ${NEXT_T}"
        fi
        ;;
    --random)
        WALL="$(find -L "${WALL_DIR}" -maxdepth 2 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | shuf -n 1)"
        if [ -n "$WALL" ]; then
            apply_wallpaper "$WALL" "$MODE" "$ACCENT" 0
        fi
        ;;
    "")
        echo "Usage: $0 <image_path> | --init | --toggle-mode | --toggle-accent | --cycle-transition | --random" >&2
        exit 1
        ;;
    *)
        apply_wallpaper "$1" "$MODE" "$ACCENT" 0
        ;;
esac
