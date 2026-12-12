#!/bin/sh
# Streaming waybar module for the Umbriel keyboard layout.
# Waybar reads one JSON object per line (custom module with no interval).
umbriel subscribe keyboard_layout | while IFS= read -r line; do
    printf '%s\n' "$line" | jq -c '
        (.data.names[.data.current_index] // "?") as $n
        | (if ($n | test("Russian|RU|Рус"; "i")) then "RU"
           elif ($n | test("English|US"; "i")) then "EN"
           else $n end) as $short
        | {
            text: ("󰌌  " + $short),
            tooltip: ("Keyboard: " + $n + "\nClick to switch"),
            class: ($short | ascii_downcase)
          }'
done
