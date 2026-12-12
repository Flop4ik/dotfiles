#!/usr/bin/env bash
set -uo pipefail

# Toggle the fcitx5 input method (Chinese/Pinyin etc.) from Super+Space.
# While the IME is active, force the Umbriel XKB layout to English so typing
# Latin still works; restore the previous layout when it is turned off again.

if ! pgrep -x fcitx5 >/dev/null 2>&1; then
    fcitx5 -d >/dev/null 2>&1 || true
    sleep 0.2
fi

STATE_FILE="${XDG_RUNTIME_DIR:-/tmp}/fcitx5-prev-layout"

current_layout() {
    umbriel keyboard-layouts 2>/dev/null | sed -n 's/^\* //p' | head -1
}

layout_count() {
    umbriel keyboard-layouts 2>/dev/null | wc -l
}

layout_by_cycle() {
    local target="$1" i n
    [ -z "$target" ] && return 0
    n=$(layout_count)
    [ "$n" -ge 1 ] 2>/dev/null || return 0
    for ((i = 0; i < n; i++)); do
        [ "$(current_layout)" = "$target" ] && return 0
        umbriel msg keyboard-layout-next >/dev/null 2>&1 || return 0
    done
}

english_layout() {
    umbriel keyboard-layouts 2>/dev/null \
        | grep -im1 'english' \
        | sed -e 's/^\* //' -e 's/^[[:space:]]*//'
}

state="$(fcitx5-remote 2>/dev/null || echo 0)"

if [[ "$state" == "1" ]]; then
    # Inactive -> activate. Remember the layout, switch XKB to English.
    current_layout > "$STATE_FILE" 2>/dev/null || true
    layout_by_cycle "$(english_layout)"
    fcitx5-remote -o >/dev/null 2>&1 || true
elif [[ "$state" == "2" ]]; then
    # Active -> deactivate. Restore the saved layout.
    fcitx5-remote -c >/dev/null 2>&1 || true
    if [[ -f "$STATE_FILE" ]]; then
        layout_by_cycle "$(cat "$STATE_FILE")"
        rm -f "$STATE_FILE"
    fi
fi

pkill -SIGRTMIN+10 waybar 2>/dev/null || true
