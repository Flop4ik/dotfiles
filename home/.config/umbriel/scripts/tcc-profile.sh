#!/usr/bin/env bash
set -euo pipefail

DBUS_DEST="com.tuxedocomputers.tccd"
DBUS_PATH="/com/tuxedocomputers/tccd"
DBUS_IFACE="com.tuxedocomputers.tccd"
POWER_CSS="${HOME}/.config/swaync/power-active.css"

PROFILES=(
    "__default_custom_profile__"
    "__legacy_cool_and_breezy__"
    "__custom_cool_mid__"
    "__legacy_powersave_extreme__"
)

get_active_id() {
    local raw
    raw="$(busctl call "$DBUS_DEST" "$DBUS_PATH" "$DBUS_IFACE" GetActiveProfileJSON)"
    python3 -c '
import json, sys
raw = sys.stdin.read().strip()
if raw.startswith("s \"") and raw.endswith("\""):
    s = bytes(raw[3:-1], "utf-8").decode("unicode_escape")
    data = json.loads(s)
    print(data.get("id", ""))
' <<< "$raw"
}

index_by_id() {
    local target_id="$1" i
    for i in "${!PROFILES[@]}"; do
        if [ "${PROFILES[$i]}" = "$target_id" ]; then
            echo $((i + 1))
            return 0
        fi
    done
    echo 0
}

update_power_css() {
    local idx="$1"
    if [ "$idx" -gt 0 ]; then
        cat > "$POWER_CSS" <<EOF
.widget-buttons-grid.power > flowbox > flowboxchild:nth-child(${idx}) > button,
.widget-buttons-grid.power > flowbox > flowboxchild:nth-child(${idx}) > button:hover {
    background: @m3-primary;
    color: @m3-on-primary;
    font-weight: 700;
}
EOF
    else
        : > "$POWER_CSS"
    fi

    if pgrep -x swaync >/dev/null 2>&1; then
        swaync-client -rs >/dev/null 2>&1 || true
    fi
}

set_profile() {
    local id="$1" res
    res="$(busctl call "$DBUS_DEST" "$DBUS_PATH" "$DBUS_IFACE" SetTempProfileById s "$id")"
    if [ "$res" != "b true" ]; then
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -a "TUXEDO Control Center" -u critical "Failed to switch profile" "tccd returned: $res"
        fi
        return 1
    fi

    local ppd_profile
    case "$id" in
        __default_custom_profile__|__legacy_cool_and_breezy__)
            ppd_profile="performance"
            ;;
        __legacy_powersave_extreme__)
            ppd_profile="power-saver"
            ;;
        *)
            ppd_profile="balanced"
            ;;
    esac
    if command -v powerprofilesctl >/dev/null 2>&1 && systemctl is-active --quiet power-profiles-daemon 2>/dev/null; then
        (powerprofilesctl set "$ppd_profile" >/dev/null 2>&1 || true) &
    fi

    update_power_css "$(index_by_id "$id")"
}

cycle_profile() {
    local current_id next_idx=0 i
    current_id="$(get_active_id)"

    for i in "${!PROFILES[@]}"; do
        if [ "${PROFILES[$i]}" = "$current_id" ]; then
            next_idx=$(( (i + 1) % ${#PROFILES[@]} ))
            break
        fi
    done

    set_profile "${PROFILES[$next_idx]}"
}

case "${1:-get}" in
    get)
        get_active_id
        ;;
    is)
        if [ $# -lt 2 ]; then
            echo "Usage: $0 is <profile_id>" >&2
            exit 1
        fi
        if [ "$(get_active_id)" = "$2" ]; then
            echo "true"
        else
            echo "false"
        fi
        ;;
    sync)
        update_power_css "$(index_by_id "$(get_active_id)")"
        ;;
    cycle)
        cycle_profile
        ;;
    set)
        if [ $# -lt 2 ]; then
            echo "Usage: $0 set <profile_id>" >&2
            exit 1
        fi
        set_profile "$2"
        ;;
    *)
        echo "Usage: $0 [get|is <profile_id>|sync|cycle|set <profile_id>]" >&2
        exit 1
        ;;
esac
