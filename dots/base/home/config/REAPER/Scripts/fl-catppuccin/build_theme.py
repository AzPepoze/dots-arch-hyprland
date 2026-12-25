#!/usr/bin/env python3
"""Build the FL Catppuccin theme from the stock REAPER 7 theme.

Usage: build_theme.py [REAPER config folder]
"""
import io
import logging
import re
import sys
import time
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image

# ============================
# Config
# ============================

THEME_NAME = "FL_Catppuccin"
STOCK_NAME = "Default_7.0"
SWELL_DEFAULTS = Path("/usr/lib/REAPER/libSwell.colortheme")

MIDDLE_SCALE = 1.25
MIDDLE_SCALE_FROM = 1.2
STOCK_MIDDLE_SCALE = 1.5
STOCK_MIDDLE_FROM = 1.34

ACCENT = "#f5c2e7"
ACCENT_DIM = "#c79bbb"
GREEN = "#a6e3a1"
RED = "#f38ba8"
YELLOW = "#f9e2af"
BLUE = "#89b4fa"
MAUVE = "#cba6f7"

BG_DEEP = "#1a1a1a"
BG_PANEL = "#242424"
BG_RAISED = "#303030"
LINE = "#3a3a3a"
TEXT = "#dcdcdc"
TEXT_DIM = "#8c8c8c"

GRAY_CURVE_IN = [0, 38, 51, 69, 137, 200, 255]
GRAY_CURVE_OUT = [0, 24, 30, 38, 110, 195, 245]

HUE_ACCENTS = [
    (15, RED),
    (45, ACCENT),
    (75, YELLOW),
    (120, GREEN),
    (190, ACCENT),
    (240, BLUE),
    (300, MAUVE),
    (361, RED),
]
TEAL_HUES = (120, 190)
GREEN_IMAGES = re.compile(r"meter|play|pause|repeat|monitor|env_read|global_read|_vu")
SATURATION_START = 0.15
SATURATION_FULL = 0.5

DRAW_MODE_KEY = re.compile(r"(mode|dm\d?)$|^col_nodarkmodemiscwnd$")

THEME_COLORS = {
    "col_main_bg": BG_PANEL,
    "col_main_bg2": BG_PANEL,
    "col_main_text": TEXT,
    "col_main_text2": TEXT,
    "col_main_editbk": BG_DEEP,
    "col_main_3dhl": LINE,
    "col_main_3dsh": BG_DEEP,
    "col_transport_editbk": BG_DEEP,
    "col_toolbar_text": TEXT,
    "col_toolbar_text_on": ACCENT,
    "toolbararmed_color": RED,
    "io_text": TEXT,
    "io_3dhl": LINE,
    "io_3dsh": BG_DEEP,
    "genlist_bg": BG_DEEP,
    "genlist_fg": TEXT,
    "genlist_grid": LINE,
    "genlist_selbg": ACCENT,
    "genlist_selfg": BG_DEEP,
    "genlist_seliabg": LINE,
    "genlist_seliafg": TEXT,
    "genlist_hilite": ACCENT,
    "genlist_hilite_sel": BG_DEEP,
    "col_tcp_text": TEXT,
    "col_tcp_textsel": TEXT,
    "col_trans_fg": TEXT,
    "col_tl_fg": TEXT,
    "col_tl_fg2": TEXT_DIM,
    "col_tl_bgsel": ACCENT,
    "col_mi_bg": ACCENT_DIM,
    "col_mi_bg2": ACCENT_DIM,
    "col_tr1_itembgsel": ACCENT,
    "col_tr2_itembgsel": ACCENT,
    "col_mi_label": BG_DEEP,
    "col_mi_label_sel": BG_DEEP,
    "col_mi_label_float": TEXT,
    "col_mi_label_float_sel": ACCENT,
    "col_tr1_peaks": BG_DEEP,
    "col_tr2_peaks": BG_DEEP,
    "col_cursor": ACCENT,
    "col_cursor2": ACCENT,
    "playcursor_color": GREEN,
    "marker": RED,
    "region": MAUVE,
    "col_vuclip": RED,
    "col_vutop": YELLOW,
    "col_vumid": GREEN,
    "col_vubot": GREEN,
    "midi_leftbg": BG_RAISED,
    "midieditorlist_bg": BG_DEEP,
    "midieditorlist_fg": TEXT,
    "midieditorlist_grid": LINE,
    "midieditorlist_selbg": ACCENT,
    "midieditorlist_selfg": BG_DEEP,
    "midieditorlist_bg2": BG_PANEL,
    "midieditorlist_fg2": TEXT,
    "midieditorlist_selbg2": ACCENT,
    "midieditorlist_selfg2": BG_DEEP,
    "docker_bg": BG_DEEP,
    "windowtab_bg": BG_DEEP,
    "docker_selface": ACCENT,
    "docker_unselface": BG_RAISED,
    "docker_text": TEXT_DIM,
    "docker_text_sel": BG_DEEP,
}
UNCHANGED_THEME_KEYS = re.compile(r"^(score_|midi_pkey|group_\d)")

RTCONFIG_REPLACEMENTS = [
    (r"\b38 38 38\b", "26 26 26"),
    (r"\b51 51 51\b", "30 30 30"),
    (r"\b255 80 100\b", "243 139 168"),
    (r"\b25[45] 64 0\b", "243 139 168"),
    (r"\b0 254 149\b", "166 227 161"),
    (r"\b42 168 116\b", "166 227 161"),
]
MIDDLE_PERCENT = round(MIDDLE_SCALE * 100)
MIDDLE_RTCONFIG_REPLACEMENTS = [
    (r"\b150%_", f"{MIDDLE_PERCENT}%_"),
    (r'"150"', f'"{MIDDLE_PERCENT}"'),
    (r"Scale\{0\}==1\.5\b", f"Scale{{0}}=={MIDDLE_SCALE}"),
    (r"(?m)^(draw\w+\s+(?:[ABC]\s+)?)1\.5\b", rf"\g<1>{MIDDLE_SCALE}"),
    (r"misc_dpi_translate 134 150\b", f"misc_dpi_translate {round(MIDDLE_SCALE_FROM * 100)} {MIDDLE_PERCENT}"),
    (rf"(?m)^(layout_dpi_translate.*\s){re.escape(str(STOCK_MIDDLE_FROM))}\b", rf"\g<1>{MIDDLE_SCALE_FROM}"),
]
FONTS_PER_SCALE = 5
VERTICAL_STATES = re.compile(r"fxlist|fxparm|sendlist")

PANEL_DEFAULTS = {
    "tcp": 48,
    "mcp": 48,
    "masterTcp": 36,
    "masterMcp": 36,
    "envcp": 36,
}
TRANSPORT_DEFAULTS = {"transBg": 30, "transStatus": 26}

SWELL_COLORS = {
    "_3dface": BG_PANEL,
    "_3dshadow": BG_DEEP,
    "_3dhilight": LINE,
    "_3ddkshadow": "#101010",
    "button_bg": BG_RAISED,
    "button_text": TEXT,
    "button_text_disabled": "#6a6a6a",
    "button_shadow": BG_DEEP,
    "button_hilight": "#444444",
    "checkbox_text": TEXT,
    "checkbox_text_disabled": "#6a6a6a",
    "checkbox_fg": ACCENT,
    "checkbox_inter": TEXT_DIM,
    "checkbox_bg": BG_DEEP,
    "scrollbar": "#4a4a4a",
    "scrollbar_fg": "#4a4a4a",
    "scrollbar_bg": BG_DEEP,
    "edit_cursor": ACCENT,
    "edit_bg": BG_DEEP,
    "edit_bg_disabled": BG_PANEL,
    "edit_text": TEXT,
    "edit_text_disabled": "#6a6a6a",
    "edit_bg_sel": ACCENT,
    "edit_text_sel": BG_DEEP,
    "info_bk": BG_RAISED,
    "info_text": TEXT,
    "menu_bg": BG_PANEL,
    "menu_text": TEXT,
    "menu_text_disabled": "#6a6a6a",
    "menu_bg_sel": ACCENT,
    "menu_text_sel": BG_DEEP,
    "menu_scroll": LINE,
    "menu_submenu_arrow": TEXT_DIM,
    "menubar_bg": BG_DEEP,
    "menubar_text": TEXT,
    "menubar_text_disabled": "#6a6a6a",
    "trackbar_track": LINE,
    "trackbar_mark": TEXT_DIM,
    "trackbar_knob": ACCENT,
    "progress": ACCENT,
    "combo_bg": BG_RAISED,
    "combo_bg2": BG_RAISED,
    "combo_shadow": BG_DEEP,
    "combo_arrow": TEXT_DIM,
    "listview_bg": BG_DEEP,
    "listview_bg_sel": ACCENT,
    "listview_text": TEXT,
    "listview_text_sel": BG_DEEP,
    "listview_bg_sel_inactive": LINE,
    "listview_text_sel_inactive": TEXT,
    "listview_grid": BG_PANEL,
    "listview_hdr_arrow": TEXT_DIM,
    "treeview_text": TEXT,
    "treeview_bg": BG_DEEP,
    "treeview_bg_sel": ACCENT,
    "treeview_text_sel": BG_DEEP,
    "treeview_bg_sel_inactive": LINE,
    "treeview_text_sel_inactive": TEXT,
    "treeview_arrow": TEXT_DIM,
    "tab_shadow": BG_DEEP,
    "tab_hilight": "#4a4a4a",
    "tab_text": TEXT,
    "focusrect": ACCENT,
    "group_text": TEXT,
    "focus_hilight": ACCENT,
}

log = logging.getLogger("build_theme")

# ============================
# Color mapping
# ============================


def hex_to_rgb(color):
    return tuple(int(color[i : i + 2], 16) for i in (1, 3, 5))


def hue_and_saturation(rgb):
    high = rgb.max(axis=-1)
    low = rgb.min(axis=-1)
    spread = np.maximum(high - low, 1e-6)
    red, green, blue = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(
        high == red,
        (green - blue) / spread % 6,
        np.where(high == green, (blue - red) / spread + 2, (red - green) / spread + 4),
    )
    saturation = (high - low) / np.maximum(high, 1e-6)
    return hue * 60, saturation


def accent_for_hue(hue, teal_color):
    accents = np.zeros(hue.shape + (3,))
    start = 0
    for end, color in HUE_ACCENTS:
        chosen = teal_color if (start, end) == TEAL_HUES else color
        accents[(hue >= start) & (hue < end)] = hex_to_rgb(chosen)
        start = end
    return accents


def recolor(rgb, teal_color=ACCENT):
    rgb = rgb.astype(float)
    hue, saturation = hue_and_saturation(rgb)
    brightness = rgb.max(axis=-1)
    luma = rgb @ np.array([0.299, 0.587, 0.114])
    gray = np.interp(luma, GRAY_CURVE_IN, GRAY_CURVE_OUT)[..., None]
    accent = accent_for_hue(hue, teal_color) * np.minimum(brightness / 220, 1)[..., None]
    amount = (saturation - SATURATION_START) / (SATURATION_FULL - SATURATION_START)
    amount = np.clip(amount, 0, 1)[..., None]
    return np.rint(gray * (1 - amount) + accent * amount).astype(np.uint8)


# ============================
# Theme parts
# ============================


def layout_guides(rgb):
    """REAPER reads magenta and edge yellow pixels as stretch guides."""
    magenta = (rgb == (255, 0, 255)).all(axis=-1)
    yellow = (rgb == (255, 255, 0)).all(axis=-1)
    edge = np.ones(yellow.shape, bool)
    edge[2:-2, 2:-2] = False
    return magenta | (yellow & edge)


def recolor_image(name, data):
    image = Image.open(io.BytesIO(data))
    pixels = np.array(image.convert("RGBA"))
    rgb = pixels[..., :3]
    teal_color = GREEN if GREEN_IMAGES.search(name) else ACCENT
    guides = layout_guides(rgb)
    pixels[..., :3] = np.where(guides[..., None], rgb, recolor(rgb, teal_color))
    result = Image.fromarray(pixels).convert(image.mode)
    output = io.BytesIO()
    result.save(output, "PNG")
    return output.getvalue()


def has_guides(rgb):
    magenta = (rgb == (255, 0, 255)).all(axis=-1)
    yellow = (rgb == (255, 255, 0)).all(axis=-1)
    border = magenta[0].any() or magenta[-1].any() or magenta[:, 0].any() or magenta[:, -1].any()
    return bool(border or yellow[0, 0] or yellow[-1, -1])


def resize_guide_line(line, new_length):
    old_length = len(line)
    ratio = new_length / old_length
    resized = np.zeros((new_length, 4), np.uint8)
    changes = np.flatnonzero((line[1:] != line[:-1]).any(axis=1)) + 1
    runs = zip([0, *changes], [*changes, old_length])
    for start, end in sorted(runs, key=lambda run: line[run[0]][3]):
        new_start = min(round(start * ratio), new_length - 1)
        new_end = max(round(end * ratio), new_start + 1)
        resized[new_start:new_end] = line[start]
    return resized


def count_states(name, width, height):
    """Frames are resized one by one so they stay equal and don't bleed."""
    if "stack" in name and height % width == 0:
        return 1, height // width
    if VERTICAL_STATES.search(name) and height % 3 == 0 and height > 1.5 * width:
        return 1, 3
    if width % 3 == 0 and width > 1.5 * height:
        return 3, 1
    return 1, 1


def resize_frames(name, pixels, ratio):
    height, width = pixels.shape[:2]
    columns, rows = count_states(name, width, height)
    size = (max(1, round(width // columns * ratio)), max(1, round(height // rows * ratio)))
    lines = []
    for row in np.split(pixels, rows, axis=0):
        frames = [
            np.array(Image.fromarray(frame).convert("RGBa").resize(size, Image.Resampling.BOX).convert("RGBA"))
            for frame in np.split(row, columns, axis=1)
        ]
        lines.append(np.concatenate(frames, axis=1))
    return np.concatenate(lines, axis=0)


def resize_image(name, data, ratio):
    image = Image.open(io.BytesIO(data))
    pixels = np.array(image.convert("RGBA"))
    if has_guides(pixels[..., :3]):
        content = resize_frames(name, pixels[1:-1, 1:-1], ratio)
        height, width = content.shape[:2]
        resized = np.zeros((height + 2, width + 2, 4), np.uint8)
        resized[1:-1, 1:-1] = content
        for edge in (0, -1):
            resized[edge, 1:-1] = resize_guide_line(pixels[edge, 1:-1], width)
            resized[1:-1, edge] = resize_guide_line(pixels[1:-1, edge], height)
            for side in (0, -1):
                resized[edge, side] = pixels[edge, side]
    else:
        resized = resize_frames(name, pixels, ratio)
    output = io.BytesIO()
    Image.fromarray(resized).convert(image.mode).save(output, "PNG")
    return output.getvalue()


def middle_scale_image(name, stock_middle, stock_double):
    same_at_every_scale = Image.open(io.BytesIO(stock_middle)).size == Image.open(io.BytesIO(stock_double)).size
    if same_at_every_scale:
        return stock_middle
    return resize_image(name, stock_double, MIDDLE_SCALE / 2)


def font_height(font):
    return int.from_bytes(bytes.fromhex(font[:8]), "little", signed=True)


def with_font_height(font, height):
    """The last byte is a checksum: the sum of all bytes before it."""
    body = height.to_bytes(4, "little", signed=True) + bytes.fromhex(font[8:-2])
    return (body + bytes([sum(body) % 256])).hex().upper()


def resize_middle_fonts(text):
    fonts = dict(re.findall(r"(?m)^user_font(\d+)=(\w+)$", text))
    progress = (MIDDLE_SCALE - 1) / (STOCK_MIDDLE_SCALE - 1)
    for index in range(1, FONTS_PER_SCALE + 1):
        slot = str(index + FONTS_PER_SCALE)
        small = font_height(fonts[str(index)])
        stock = font_height(fonts[slot])
        height = round(small + (stock - small) * progress)
        text = text.replace(f"user_font{slot}={fonts[slot]}", f"user_font{slot}={with_font_height(fonts[slot], height)}")
    return text


def recolor_theme_value(key, value):
    number = int(value) & 0xFFFFFFFF
    if key in THEME_COLORS:
        red, green, blue = hex_to_rgb(THEME_COLORS[key])
        flags = 0
    else:
        source = np.array([number & 255, number >> 8 & 255, number >> 16 & 255])
        red, green, blue = (int(channel) for channel in recolor(source))
        flags = number & 0xFF000000
    packed = flags | blue << 16 | green << 8 | red
    return packed - 0x100000000 if packed & 0x80000000 else packed


def recolor_theme_file(text):
    lines = []
    in_colors = False
    for line in text.splitlines():
        if line.startswith("["):
            in_colors = line == "[color theme]"
        key, _, value = line.partition("=")
        keep = DRAW_MODE_KEY.search(key) or UNCHANGED_THEME_KEYS.search(key)
        if key == "ui_img":
            line = f"ui_img={THEME_NAME}"
        elif in_colors and value and not keep:
            line = f"{key}={recolor_theme_value(key, value)}"
        lines.append(line)
    return "\n".join(lines) + "\n"


def set_parameter_default(text, name, value):
    pattern = rf"(define_parameter {name}\s+'[^']*'\s+)\d+"
    text, count = re.subn(pattern, rf"\g<1>{value}", text)
    if count != 1:
        raise ValueError(f"expected one parameter {name}, found {count}")
    return text


def recolor_rtconfig(text):
    for pattern, replacement in RTCONFIG_REPLACEMENTS + MIDDLE_RTCONFIG_REPLACEMENTS:
        text = re.sub(pattern, replacement, text)
    prefixes = {f"{panel}Bg": gray for panel, gray in PANEL_DEFAULTS.items()}
    for prefix, gray in (prefixes | TRANSPORT_DEFAULTS).items():
        for channel in "RGB":
            text = set_parameter_default(text, f"{prefix}Col{channel}", gray)
    return text


# ============================
# Output files
# ============================


def convert_entry(name, data):
    if name.endswith(".png"):
        return recolor_image(Path(name).name, data)
    if name.endswith("rtconfig.txt"):
        return recolor_rtconfig(data.decode()).encode()
    if name.endswith(".ReaperTheme"):
        return resize_middle_fonts(recolor_theme_file(data.decode())).encode()
    return data


def write_theme(stock_zip, theme_zip):
    with zipfile.ZipFile(stock_zip) as stock:
        with zipfile.ZipFile(theme_zip, "w", zipfile.ZIP_DEFLATED) as theme:
            for entry in stock.infolist():
                if entry.is_dir():
                    continue
                name = entry.filename.replace(f"{STOCK_NAME}_unpacked", THEME_NAME)
                data = stock.read(entry)
                if "/150/" in name:
                    double = stock.read(entry.filename.replace("/150/", "/200/"))
                    data = middle_scale_image(Path(name).name, data, double)
                    name = name.replace("/150/", f"/{MIDDLE_PERCENT}/")
                theme.writestr(name, convert_entry(name, data))


def write_swell_colors(target):
    lines = []
    for line in SWELL_DEFAULTS.read_text().splitlines():
        key = line.lstrip("; ").split(" ")[0]
        color = SWELL_COLORS.get(key)
        lines.append(f"{key} {color}" if color else line)
    target.write_text("\n".join(lines) + "\n")


def main():
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    started = time.monotonic()
    default_config = Path.home() / ".config/REAPER"
    config = Path(sys.argv[1]) if len(sys.argv) > 1 else default_config
    themes = config / "ColorThemes"
    write_theme(themes / f"{STOCK_NAME}.ReaperThemeZip", themes / f"{THEME_NAME}.ReaperThemeZip")
    write_swell_colors(config / "libSwell-user.colortheme")
    log.info("built %s in %.1fs", THEME_NAME, time.monotonic() - started)


if __name__ == "__main__":
    main()
