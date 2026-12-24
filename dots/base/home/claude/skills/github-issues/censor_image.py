#!/usr/bin/env python3
"""Find and cover private text in an image before it is published.

censor_image.py scan  <input>
censor_image.py cover <input> <output.png> [--box X,Y,W,H]...
"""

import argparse
import csv
import getpass
import io
import logging
import re
import socket
import subprocess
import time
from pathlib import Path

from PIL import Image, ImageDraw

# ============================
# Config
# ============================

OCR_SCALE = 3
OCR_TIMEOUT_SECONDS = 120
COVER_COLOR = "black"
COVER_MARGIN = 4
MIN_NAME_LENGTH = 3
PRIVATE_PATTERNS = {
    "email": r"\S+@\S+\.\w+",
    "home path": r"/home/\w+|/Users/\w+|C:\\Users\\\w+",
    "ip address": r"\b\d{1,3}(?:\.\d{1,3}){3}\b",
    "token": r"\b(?:gh[pousr]_|github_pat_|sk-|xox[a-z]-|AKIA|eyJ)\S+|\b(?=\S*\d)(?=\S*[A-Za-z])[\w-]{24,}",
}

log = logging.getLogger("censor-image")

# ============================
# Helpers
# ============================


def git_setting(key):
    result = subprocess.run(["git", "config", "--global", key], capture_output=True, text=True)
    return result.stdout.strip()


def own_names():
    names = [getpass.getuser(), socket.gethostname(), git_setting("user.email")]
    names += git_setting("user.name").split()
    return {name.lower() for name in names if len(name) >= MIN_NAME_LENGTH}


def private_reason(text, names):
    for reason, pattern in PRIVATE_PATTERNS.items():
        if re.search(pattern, text):
            return reason
    if any(name in text.lower() for name in names):
        return "own name"
    return None


def parse_box(value):
    parts = value.split(",")
    if len(parts) != 4 or not all(part.strip().isdigit() for part in parts):
        raise argparse.ArgumentTypeError(f"expected X,Y,W,H in pixels, got {value!r}")
    x, y, width, height = map(int, parts)
    if width == 0 or height == 0:
        raise argparse.ArgumentTypeError(f"box has no area: {value!r}")
    return x, y, width, height


# ============================
# Scan
# ============================


def read_words(image):
    enlarged = image.convert("L").resize((image.width * OCR_SCALE, image.height * OCR_SCALE))
    png = io.BytesIO()
    enlarged.save(png, "PNG")
    command = ["tesseract", "stdin", "stdout", "--psm", "11", "tsv"]
    result = subprocess.run(
        command, input=png.getvalue(), capture_output=True, check=True, timeout=OCR_TIMEOUT_SECONDS
    )
    lines = result.stdout.decode().splitlines()
    rows = csv.DictReader(lines, delimiter="\t", quoting=csv.QUOTE_NONE)
    return [row for row in rows if (row["text"] or "").strip()]


def scan(input_path):
    names = own_names()
    with Image.open(input_path) as image:
        words = read_words(image)
        log.info("%s: %dx%d, %d words read", input_path, image.width, image.height, len(words))
    for word in words:
        box = ",".join(str(int(word[key]) // OCR_SCALE) for key in ("left", "top", "width", "height"))
        reason = private_reason(word["text"], names)
        mark = f"PRIVATE ({reason})" if reason else "-"
        print(f"{box}\t{mark}\t{word['text']}")


# ============================
# Cover
# ============================


def cover(input_path, output_path, boxes):
    if output_path.suffix.lower() != ".png":
        raise SystemExit("output must be a .png file")
    if output_path.resolve() == input_path.resolve():
        raise SystemExit("output must not replace the input")
    with Image.open(input_path) as image:
        pixels = image.convert("RGB")
    draw = ImageDraw.Draw(pixels)
    for x, y, width, height in boxes:
        if x + width > pixels.width or y + height > pixels.height:
            raise SystemExit(f"box {x},{y},{width},{height} is outside {pixels.width}x{pixels.height}")
        top_left = (x - COVER_MARGIN, y - COVER_MARGIN)
        bottom_right = (x + width - 1 + COVER_MARGIN, y + height - 1 + COVER_MARGIN)
        draw.rectangle((top_left, bottom_right), fill=COVER_COLOR)
    clean = Image.new("RGB", pixels.size)
    clean.paste(pixels)
    clean.save(output_path, "PNG")
    log.info("%s: %d boxes covered, metadata dropped", output_path, len(boxes))


# ============================
# Entry point
# ============================


def parse_args():
    parser = argparse.ArgumentParser(description="Find and cover private text in an image.")
    commands = parser.add_subparsers(dest="command", required=True)
    scan_parser = commands.add_parser("scan", help="list the text with its box, marking private text")
    scan_parser.add_argument("input", type=Path)
    cover_parser = commands.add_parser("cover", help="write a PNG with solid blocks and no metadata")
    cover_parser.add_argument("input", type=Path)
    cover_parser.add_argument("output", type=Path)
    cover_parser.add_argument("--box", type=parse_box, action="append", default=[], metavar="X,Y,W,H")
    return parser.parse_args()


def main():
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    started = time.monotonic()
    args = parse_args()
    if args.command == "scan":
        scan(args.input)
    else:
        cover(args.input, args.output, args.box)
    log.info("done in %.2fs", time.monotonic() - started)


if __name__ == "__main__":
    main()
