#!/usr/bin/env bash
# Usage: ocr_boxes.sh <image>
# Prints a JSON array of paragraphs: [{"text": "...", "vertices": [{x,y} x4]}] in pixel coords (TL, TR, BR, BL).
set -euo pipefail

image=$1
source "$(dirname "${BASH_SOURCE[0]}")/langs.sh"
tesseract "$image" stdout -l "$OCR_LANGS" -c preserve_interword_spaces=1 tsv | python3 -I -c '
import csv, json, sys

paragraphs = {}
for row in csv.DictReader(sys.stdin, delimiter="\t", quoting=csv.QUOTE_NONE):
    if row["level"] != "5" or float(row["conf"]) < 0 or not row["text"].strip():
        continue
    paragraphs.setdefault((row["block_num"], row["par_num"]), []).append(row)

result = []
for words in paragraphs.values():
    lines = {}
    for word in words:
        lines.setdefault(word["line_num"], []).append(word)
    text = "\n".join(" ".join(w["text"] for w in line) for line in lines.values())
    left = min(int(w["left"]) for w in words)
    top = min(int(w["top"]) for w in words)
    right = max(int(w["left"]) + int(w["width"]) for w in words)
    bottom = max(int(w["top"]) + int(w["height"]) for w in words)
    vertices = [{"x": left, "y": top}, {"x": right, "y": top}, {"x": right, "y": bottom}, {"x": left, "y": bottom}]
    result.append({"text": text, "vertices": vertices})

json.dump(result, sys.stdout, ensure_ascii=False)
'
