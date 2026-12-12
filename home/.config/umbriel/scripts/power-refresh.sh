#!/usr/bin/env bash
set -euo pipefail

RES="2560x1600"
HZ_AC="300"
HZ_BAT="60"
LOW_BAT_PCT=15
PID_FILE="${XDG_RUNTIME_DIR:-/tmp}/power-refresh.pid"
TCC_SCRIPT="${HOME}/.config/umbriel/scripts/tcc-profile.sh"
ECO_ACTIVE=0
ECO_PREV_PROFILE=""
ECO_PREV_BRIGHTNESS=""

detect_output() {
    local detected
    detected="$(hyprctl monitors 2>/dev/null | awk '/^Monitor eDP-/ {print $2; exit}')"
    echo "${detected:-eDP-1}"
}

get_current_hz() {
    hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    mons = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for m in mons:
    if m.get("name", "").startswith("eDP-"):
        print(int(round(float(m.get("refreshRate", 0)))))
        break
'
}

notify_waybar() {
    pkill -RTMIN+9 waybar 2>/dev/null || true
}

is_on_ac() {
    local ps_dir ps_type online
    for ps_dir in /sys/class/power_supply/*; do
        [ -r "$ps_dir/type" ] || continue
        ps_type="$(<"$ps_dir/type")"
        if [ "$ps_type" = "Mains" ] && [ -r "$ps_dir/online" ]; then
            online="$(<"$ps_dir/online")"
            if [ "$online" = "1" ]; then
                return 0
            fi
        fi
    done
    return 1
}

get_battery_info() {
    local ps_dir ps_type cap status
    for ps_dir in /sys/class/power_supply/*; do
        [ -r "$ps_dir/type" ] || continue
        ps_type="$(<"$ps_dir/type")"
        if [ "$ps_type" = "Battery" ] && [ -r "$ps_dir/capacity" ] && [ -r "$ps_dir/status" ]; then
            if [ -r "$ps_dir/scope" ] && [ "$(<"$ps_dir/scope")" = "Device" ]; then
                continue
            fi
            cap="$(<"$ps_dir/capacity")"
            status="$(<"$ps_dir/status")"
            echo "$cap $status"
            return 0
        fi
    done
    return 1
}

target_hz() {
    if is_on_ac; then
        echo "$HZ_AC"
    else
        echo "$HZ_BAT"
    fi
}

apply_hz() {
    local hz="$1"
    local output out
    output="$(detect_output)"
    out="$(hyprctl eval "hl.monitor({ output = \"${output}\", mode = \"${RES}@${hz}\", position = \"auto\", scale = \"auto\" })")" || return 1
    if [ "$out" = "ok" ]; then
        notify_waybar
        return 0
    fi
    return 1
}

run_status() {
    local output hz
    output="$(detect_output)"
    hz="$(get_current_hz)"
    hz="${hz:-?}"
    printf '{"text": "%sHz", "tooltip": "%s: %sHz\\nClick to switch (%sHz / %sHz)"}\n' \
        "$hz" "$output" "$hz" "$HZ_BAT" "$HZ_AC"
}

run_toggle() {
    local cur
    cur="$(get_current_hz)"
    if [ -n "$cur" ] && [ "$cur" -lt 120 ]; then
        apply_hz "$HZ_AC"
    else
        apply_hz "$HZ_BAT"
    fi
}

run_once() {
    apply_hz "$(target_hz)"
}

LOW_BAT_TRIGGERED=0

get_brightness_raw() {
    brightnessctl -m 2>/dev/null | awk -F, 'NR == 1 { print $3 }'
}

restore_after_eco() {
    [ "$ECO_ACTIVE" -eq 1 ] || return 0

    local current
    current="$("$TCC_SCRIPT" get 2>/dev/null || true)"
    if [ "$current" = "__legacy_powersave_extreme__" ]; then
        if [ -n "$ECO_PREV_PROFILE" ]; then
            "$TCC_SCRIPT" set "$ECO_PREV_PROFILE" >/dev/null 2>&1 || true
        fi
        if [ -n "$ECO_PREV_BRIGHTNESS" ]; then
            brightnessctl set "$ECO_PREV_BRIGHTNESS" >/dev/null 2>&1 || true
        fi
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -a "Battery" "Eco mode off" "Профиль и яркость восстановлены"
        fi
    fi

    ECO_ACTIVE=0
    ECO_PREV_PROFILE=""
    ECO_PREV_BRIGHTNESS=""
}

check_low_battery() {
    if is_on_ac; then
        restore_after_eco
        LOW_BAT_TRIGGERED=0
        return 0
    fi
    local info cap status
    info="$(get_battery_info)" || return 0
    cap="${info%% *}"
    status="${info#* }"
    if [ "$status" != "Discharging" ]; then
        LOW_BAT_TRIGGERED=0
        return 0
    fi
    if [ "$cap" -gt $((LOW_BAT_PCT + 5)) ]; then
        LOW_BAT_TRIGGERED=0
        return 0
    fi
    if [ "$cap" -le "$LOW_BAT_PCT" ] && [ "$LOW_BAT_TRIGGERED" -eq 0 ]; then
        LOW_BAT_TRIGGERED=1
        ECO_PREV_PROFILE="$("$TCC_SCRIPT" get 2>/dev/null || true)"
        ECO_PREV_BRIGHTNESS="$(get_brightness_raw)"
        ECO_ACTIVE=1
        if [ -x "$TCC_SCRIPT" ]; then
            "$TCC_SCRIPT" set __legacy_powersave_extreme__ >/dev/null 2>&1 || true
        fi
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -a "Battery" -u critical "Низкий заряд (${cap}%)" "Включён режим питания Eco"
        fi
    fi
}

run_watch() {
    if [ -f "$PID_FILE" ]; then
        local old_pid
        old_pid="$(<"$PID_FILE")"
        if [ -n "$old_pid" ] && [ "$old_pid" != "$$" ] && kill -0 "$old_pid" 2>/dev/null; then
            kill "$old_pid" 2>/dev/null || true
        fi
    fi
    echo "$$" > "$PID_FILE"
    trap 'rm -f "$PID_FILE"' EXIT

    local last_hz="" current_hz line rc
    current_hz="$(target_hz)"
    if apply_hz "$current_hz"; then
        last_hz="$current_hz"
    fi
    check_low_battery

    while true; do
        if IFS= read -t 30 -r line; then
            case "$line" in
                UDEV*)
                    current_hz="$(target_hz)"
                    if [ "$current_hz" != "$last_hz" ]; then
                        if apply_hz "$current_hz"; then
                            last_hz="$current_hz"
                        fi
                    fi
                    check_low_battery
                    ;;
            esac
        else
            rc=$?
            if [ "$rc" -le 128 ]; then
                break
            fi
            check_low_battery
        fi
    done < <(udevadm monitor --subsystem-match=power_supply --udev)
}

case "${1:---once}" in
    --once)
        run_once
        ;;
    --watch)
        run_watch
        ;;
    --status)
        run_status
        ;;
    --toggle)
        run_toggle
        ;;
    *)
        echo "Usage: $0 [--once|--watch|--status|--toggle]" >&2
        exit 1
        ;;
esac
