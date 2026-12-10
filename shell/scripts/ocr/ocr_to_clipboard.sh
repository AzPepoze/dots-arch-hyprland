#!/usr/bin/env bash
# Usage: ocr_to_clipboard.sh <image>
# Reads text in every installed Tesseract language and copies it to the clipboard.
set -euo pipefail

image=$1
# osd only detects orientation/script; it is not a language to read.
langs=$(tesseract --list-langs 2>/dev/null | awk 'NR>1 && $1!="osd" {print $1}' | paste -sd+)
# Thai and other unspaced scripts otherwise get a space between every letter.
tesseract "$image" stdout -l "${langs:-eng}" -c preserve_interword_spaces=1 | wl-copy
