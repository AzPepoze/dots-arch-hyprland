#!/usr/bin/env bash
# Usage: ocr_to_clipboard.sh <image>
# Reads text in every installed Tesseract language and copies it to the clipboard.
set -euo pipefail

image=$1
source "$(dirname "${BASH_SOURCE[0]}")/langs.sh"
# Thai and other unspaced scripts otherwise get a space between every letter.
tesseract "$image" stdout -l "$OCR_LANGS" -c preserve_interword_spaces=1 | wl-copy
