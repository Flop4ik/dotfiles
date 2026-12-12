#!/usr/bin/env bash
set -euo pipefail

is_active() {
    ! pgrep -x hypridle >/dev/null 2>&1
}

case "${1:-status}" in
    status)
        is_active && echo "true" || echo "false"
        ;;
    on)
        pkill -x hypridle 2>/dev/null || true
        notify-send -a "Caffeine" "Caffeine On" "Screen idle & auto-lock paused"
        ;;
    off)
        if is_active; then
            hyprctl dispatch 'hl.dsp.exec_cmd("hypridle")' >/dev/null 2>&1 || (nohup hypridle >/dev/null 2>&1 &)
        fi
        notify-send -a "Caffeine" "Caffeine Off" "Idle timer restored"
        ;;
    toggle)
        if is_active; then
            "$0" off
        else
            "$0" on
        fi
        ;;
    *)
        echo "Usage: $0 [status|on|off|toggle]" >&2
        exit 1
        ;;
esac
