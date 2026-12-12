#!/usr/bin/env bash
set -euo pipefail

name="${1:?workspace name required}"
class="${2:?window class required}"
shift 2

if ! hyprctl clients -j | jq -e --arg cls "$class" '.[] | select(.class == $cls)' >/dev/null 2>&1; then
    hyprctl dispatch exec "[workspace special:$name silent] $*"
    sleep 0.25
fi

hyprctl dispatch togglespecialworkspace "$name"
