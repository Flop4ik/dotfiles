#!/usr/bin/env bash
set -euo pipefail

if ! pgrep -x fcitx5 >/dev/null 2>&1; then
    exit 0
fi

im="$(fcitx5-remote -n 2>/dev/null || true)"
if [[ -z "$im" ]]; then
    exit 0
fi

case "$im" in
    keyboard-*)
        printf '{"text":"󰗊","tooltip":"Fcitx5: %s (inactive)\\nClick or Super + Space to toggle","class":"inactive"}\n' "$im"
        ;;
    pinyin*|shuangpin*|rime*|fcitx-*)
        printf '{"text":"󰗊 中","tooltip":"Fcitx5: %s (active)\\nClick or Super + Space to toggle","class":"active"}\n' "$im"
        ;;
    *)
        printf '{"text":"󰗊 %s","tooltip":"Fcitx5: %s\\nClick or Super + Space to toggle","class":"active"}\n' "$im" "$im"
        ;;
esac
