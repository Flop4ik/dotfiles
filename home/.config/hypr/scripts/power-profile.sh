#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: $0 <get|set <profile>|is <profile>|cycle>" >&2
    exit 1
}

get_profile() {
    powerprofilesctl get 2>/dev/null || echo "balanced"
}

refresh_panel() {
    if pgrep -x swaync >/dev/null 2>&1; then
        (sleep 0.05 && swaync-client -R >/dev/null 2>&1) &
    fi
}

set_profile() {
    local profile="$1"
    if ! powerprofilesctl set "$profile"; then
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -a "Power Mode" -u critical "Failed to set $profile" "powerprofilesctl returned an error"
        fi
        exit 1
    fi
    refresh_panel
}

case "${1:-}" in
    get)
        get_profile
        ;;
    is)
        [ $# -ge 2 ] || usage
        if [ "$(get_profile)" = "$2" ]; then
            echo "true"
        else
            echo "false"
        fi
        ;;
    set)
        [ $# -ge 2 ] || usage
        profile="$2"
        case "$profile" in
            power-saver|balanced|performance)
                set_profile "$profile"
                ;;
            *)
                echo "Unknown power profile: $profile" >&2
                exit 1
                ;;
        esac
        ;;
    cycle)
        case "$(get_profile)" in
            power-saver) next="balanced" ;;
            balanced)    next="performance" ;;
            *)           next="power-saver" ;;
        esac
        set_profile "$next"
        ;;
    *)
        usage
        ;;
esac
