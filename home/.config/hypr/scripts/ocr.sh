#!/usr/bin/env bash
set -euo pipefail

TMP_IMG="$(mktemp --suffix=.png)"
trap 'rm -f "$TMP_IMG"' EXIT

GEOM="$(slurp)" || exit 0
grim -g "$GEOM" "$TMP_IMG"

LANGS="eng"
if tesseract --list-langs 2>/dev/null | grep -qx "rus"; then
    LANGS="rus+eng"
fi

TEXT="$(tesseract "$TMP_IMG" stdout -l "$LANGS" --psm 6 2>/dev/null | sed -e 's/[[:space:]]*$//' | sed -e '/./,$!d')"

if [ -z "$TEXT" ]; then
    notify-send -a "OCR" "No text found" "Could not recognize text in selected area"
    exit 0
fi

printf '%s' "$TEXT" | wl-copy
PREVIEW="$(printf '%s' "$TEXT" | tr '\n' ' ' | cut -c1-120)"
notify-send -a "OCR" "Text copied (${LANGS})" "$PREVIEW"
