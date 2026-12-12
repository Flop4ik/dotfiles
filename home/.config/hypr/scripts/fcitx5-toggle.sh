#!/usr/bin/env bash
set -euo pipefail

# Toggle fcitx5 Pinyin while forcing Hyprland XKB layout to English (index 0)
# when Pinyin is enabled, and restoring the previous layout when disabled.

if ! pgrep -x fcitx5 >/dev/null 2>&1; then
    exit 0
fi

STATE_FILE="${XDG_RUNTIME_DIR:-/tmp}/fcitx5-prev-layout"
US_LAYOUT_INDEX=0

get_current_layout_index() {
    hyprctl devices -j 2>/dev/null | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
except Exception:
    print(0)
    sys.exit(0)

ignored_prefixes = ("hl-virtual-keyboard", "video-bus", "power-button", "sleep-button")
keyboards = [
    kb for kb in data.get("keyboards", [])
    if not any(kb.get("name", "").startswith(p) for p in ignored_prefixes)
]

for kb in keyboards:
    idx = kb.get("active_layout_index", 0)
    if isinstance(idx, int) and idx != 0:
        print(idx)
        sys.exit(0)

print(0)
'
}

state="$(fcitx5-remote 2>/dev/null || echo 0)"

if [[ "$state" == "1" ]]; then
    prev_layout="$(get_current_layout_index)"
    printf '%s\n' "$prev_layout" > "$STATE_FILE"
    hyprctl switchxkblayout all "$US_LAYOUT_INDEX" >/dev/null 2>&1 || true
    fcitx5-remote -o >/dev/null 2>&1 || true
elif [[ "$state" == "2" ]]; then
    fcitx5-remote -c >/dev/null 2>&1 || true
    prev_layout="$US_LAYOUT_INDEX"
    if [[ -f "$STATE_FILE" ]]; then
        saved="$(tr -d '[:space:]' < "$STATE_FILE" || true)"
        if [[ "$saved" =~ ^[0-9]+$ ]]; then
            prev_layout="$saved"
        fi
        rm -f "$STATE_FILE"
    fi
    hyprctl switchxkblayout all "$prev_layout" >/dev/null 2>&1 || true
fi

pkill -SIGRTMIN+10 waybar 2>/dev/null || true
