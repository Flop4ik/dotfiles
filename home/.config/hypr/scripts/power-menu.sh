#!/usr/bin/env bash
set -euo pipefail

ROFI_THEME="${HOME}/.config/rofi/menu.rasi"

OPT_LOCK="  Lock"
OPT_SUSPEND="󰤄  Suspend"
OPT_LOGOUT="󰍃  Logout"
OPT_REBOOT="󰜉  Reboot"
OPT_SHUTDOWN="  Shutdown"

CHOICE="$(printf '%s\n%s\n%s\n%s\n%s\n' \
    "$OPT_LOCK" \
    "$OPT_SUSPEND" \
    "$OPT_LOGOUT" \
    "$OPT_REBOOT" \
    "$OPT_SHUTDOWN" \
    | rofi -dmenu -i -p "Power" -theme "${ROFI_THEME}")" || exit 0

case "$CHOICE" in
    "$OPT_LOCK")
        pidof hyprlock >/dev/null || hyprlock
        ;;
    "$OPT_SUSPEND")
        systemctl suspend
        ;;
    "$OPT_LOGOUT")
        command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'
        ;;
    "$OPT_REBOOT")
        systemctl reboot
        ;;
    "$OPT_SHUTDOWN")
        systemctl poweroff
        ;;
esac
