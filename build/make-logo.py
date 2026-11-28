#!/usr/bin/env python3
"""Regenerates appliance/opt/bpp/share/logo.ansi - the BPP logo on the VM console login screen.

    python3 build/make-logo.py > appliance/opt/bpp/share/logo.ansi
    python3 build/make-logo.py --png 48 > appliance/opt/bpp/share/bpp-48.png    # UPnP icons (bpp-ssdp)
    python3 build/make-logo.py --png 120 > appliance/opt/bpp/share/bpp-120.png

The logo (https://bpp.iplweb.pl/, also bpp-wsl installer/assets/logo.png) is a stack of tilted pages - two
light ones behind an orange front page with white lines and a picture box - next to the words
"Bibliografia / Publikacji / Pracowników". Downscaled automatically to a console-sized icon, the thin tilted
lines turn into noise, so the icon is drawn here by hand as pixel art in the logo's colours, and the words
are printed as text next to it (their lettering would be unreadable at console resolution).

Each character cell holds two square pixels - the upper and lower half (U+2580, U+2584, U+2588 of the
console font Vietnamese-Terminus16, see provision.sh). Colours are the 16 of the Linux VT: foreground SGR
30-37/90-97, background only the 8 dark ones (40-47). The output has no backslashes: agetty treats them as
escapes in /etc/issue.d files.
"""
import struct
import sys
import zlib

ESC = "\x1b"

# Pixel art, 2 pixels per character row (even number of lines). Every line has the same width.
ICON = """
...yyyyyyyyy........
..yyyyyyyyyyy.......
..yyyyyyyyyyyy......
.yyyyoooooooooooooo.
.yyyyoooooooooooooo.
.yyyyowwwwwwwwwwwwo.
.yyyyoooooooooooooo.
.yyyyowwwwwowwwwwwo.
.yyyyooooooowoooowo.
.yyyyowwwwwowoooowo.
.yyyyooooooowoooowo.
.yyyyowwwwwowwwwwwo.
.yyyyoooooooooooooo.
.yyyyowwwwwwwwwwwwo.
..yyyoooooooooooooo.
...yyowwwwwwwwwwwwo.
....yoooooooooooooo.
....................
"""
COLORS = {
    ".": None,  # transparent
    "y": 93,  # the light pages behind (peach / light orange) -> bright yellow
    "o": 33,  # the orange front page -> brown, #aa5500 on the VT
    "w": 97,  # its white lines -> bright white
}
# The same icon as a PNG (UPnP device icon in Windows Explorer): the logo's own colours, not the VT's.
PNG_COLORS = {"y": (0xF6, 0xC0, 0x8D), "o": (0xE5, 0x76, 0x1F), "w": (0xFF, 0xFF, 0xFF)}
# character row -> the text next to the icon, as (text, SGR colour or None for the default) pieces: the words
# of the logo in its brown/orange lettering, and on the last row what this machine is (the status screen has
# 25 rows - one row saved here)
LETTERING = 33
WORDS = {
    2: [("Bibliografia", LETTERING)],
    4: [("Publikacji", LETTERING)],
    6: [("Pracowników", LETTERING)],
    8: [("maszyna wirtualna do ", None), ("TESTÓW", 91)],
}
INDENT = "  "
GAP = "   "  # between the icon and the words


def bg_of(fg):
    """Background SGR for a foreground colour, or None - the VT has only the 8 dark backgrounds."""
    return fg + 10 if fg is not None and 30 <= fg <= 37 else None


def cell(top, bottom):
    """(character, fg, bg) for one cell from its upper and lower pixel (None = transparent)."""
    if top == bottom:
        return ("█", top, None) if top is not None else (" ", None, None)
    if bottom is None:
        return "▀", top, None
    if top is None:
        return "▄", bottom, None
    if bg_of(bottom) is not None:
        return "▀", top, bg_of(bottom)
    if bg_of(top) is not None:
        return "▄", bottom, bg_of(top)
    raise ValueError(f"two bright colours in one cell: {top}, {bottom}")


def render():
    rows = [[COLORS[c] for c in line] for line in ICON.strip("\n").split("\n")]
    assert len(rows) % 2 == 0 and len({len(r) for r in rows}) == 1
    out = []
    for n in range(len(rows) // 2):
        line, state = INDENT, (None, None)
        for top, bottom in zip(rows[2 * n], rows[2 * n + 1]):
            ch, fg, bg = cell(top, bottom)
            if (fg, bg) != state and ch != " " or ch == " " and state[1] is not None:
                line += f"{ESC}[" + ";".join(["0"] + [str(c) for c in (fg, bg) if c is not None]) + "m"
                state = (fg, bg)
            line += ch
        if n in WORDS:  # the icon keeps its full width, so the words line up
            line += f"{ESC}[0m" + GAP + "".join(f"{ESC}[{fg or 0}m{text}" for text, fg in WORDS[n]) + f"{ESC}[0m"
        else:
            line = line.rstrip(" ") + f"{ESC}[0m"
        out.append(line)
    return "\n".join(out) + "\n"


def png(size):
    """The icon as a square RGBA PNG of size x size pixels (nearest-neighbour, transparent margins)."""
    rows = ICON.strip("\n").split("\n")
    side = max(len(rows), len(rows[0]))
    top, left = (side - len(rows)) // 2, (side - len(rows[0])) // 2
    raw = bytearray()
    for y in range(size):
        raw.append(0)  # filter: none
        sy = y * side // size - top
        for x in range(size):
            sx = x * side // size - left
            c = rows[sy][sx] if 0 <= sy < len(rows) and 0 <= sx < len(rows[0]) else "."
            raw += bytes(PNG_COLORS[c] + (255,)) if c in PNG_COLORS else b"\0\0\0\0"

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--png" and sys.argv[2].isdigit():
        sys.stdout.buffer.write(png(int(sys.argv[2])))
        return
    if len(sys.argv) != 1:
        sys.exit(f"Użycie: {sys.argv[0]} [--png ROZMIAR] > plik")
    text = render()
    assert "\\" not in text
    sys.stdout.write(text)


if __name__ == "__main__":
    main()
