#!/usr/bin/env python3
"""Makes the landing page's pictures of aux, with a made-up library.

    site/scripts/captures.py            # needs ffmpeg
    site/scripts/captures.py --file     # what file mode prints. Also needs tmux,
                                        # `swift build`, and your Mac muted

Tests/auxTests/SiteCaptures.swift draws the pictures with aux's own code, without a
terminal. The visualizers are handed the tune directly, so nothing is heard. File mode
has no such way in, and is really played.

Writes src/captures/<name>.json, each a screen and, if it moves, what changed in every
frame after it, and file.html.
"""

import html
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from library import make_library

SITE = Path(__file__).resolve().parents[1]
CAPTURES = SITE / "src/captures"
AUX = SITE.parent / ".build/debug/aux"


def style_after(codes, style):
    """Applies one escape sequence's numbers to (color, background, bold, dim)."""
    color, background, bold, dim = style
    codes = [int(code or 0) for code in codes.split(";")]
    while codes:
        code = codes.pop(0)
        if code == 0:
            color = background = None
            bold = dim = False
        elif code == 1:
            bold = True
        elif code == 2:
            dim = True
        elif code == 22:
            bold = dim = False
        elif code in (38, 48) and codes[0] == 2:
            value, codes = "#%02x%02x%02x" % tuple(codes[1:4]), codes[4:]
            color, background = (value, background) if code == 38 else (color, value)
        elif code == 39:
            color = None
        elif code == 49:
            background = None
        elif code == 37 or code == 97:
            color = "#fff"
        elif code == 90:
            color = "#6b6478"
        else:
            sys.exit(f"no idea what escape code {code} looks like")
    return color, background, bold, dim


def to_cells(text):
    """Escaped, with what a browser may take from another font held to its column:
    <i> is one column wide, and <s> is a line that is never bold."""
    text = html.escape(text, quote=False)
    text = re.sub(r"[^\x00-\xff\u2500-\u259f]", r"<i>\g<0></i>", text)
    return re.sub(r"[\u2500-\u257f]+", r"<s>\g<0></s>", text)


def to_lines(screen):
    """One piece of HTML for each line. Styles can carry over from line to line."""
    style, lines = (None, None, False, False), []
    for line in screen.rstrip("\n").split("\n"):
        parts = []
        for codes, text in re.findall(r"\x1b\[([\d;]*)m|([^\x1b]+)", line):
            if not text:
                style = style_after(codes, style)
                continue
            color, background, bold, dim = style
            rules = [color and f"color:{color}", background and f"background:{background}",
                     bold and "font-weight:700", dim and "opacity:.65"]
            css = ";".join(rule for rule in rules if rule)
            text = to_cells(text)
            parts.append(f'<span style="{css}">{text}</span>' if css else text)
        lines.append("".join(parts))
    return lines


def pictures(directory, library, song):
    """Has aux draw each scene, and turns the frames into HTML."""
    subprocess.run(["ffmpeg", "-v", "error", "-i", str(song), "-t", "30", "-ac", "1", "-ar", "44100",
                    "-f", "f32le", str(directory / "tune.f32")], check=True)
    drawn = subprocess.run(
        ["swift", "test", "--filter", "SiteCaptures"], cwd=SITE.parent, capture_output=True, text=True,
        env=os.environ | {"AUX_CAPTURES": str(directory), "AUX_CAPTURES_LIBRARY": str(library)})
    if drawn.returncode:
        lines = (drawn.stdout + drawn.stderr).splitlines()
        sys.exit("\n".join(line for line in lines if "error" in line or "✘" in line))
    scenes = sorted(directory.glob("*.scene.json"))
    if not scenes:
        sys.exit("SiteCaptures drew nothing")
    for scene in scenes:
        name = scene.name.split(".")[0]
        recorded = json.loads(scene.read_text())
        screens = [to_lines(frame) for frame in recorded["frames"]]
        changes = [{number: line for number, line in enumerate(now) if line != before[number]}
                   for before, now in zip(screens[-1:] + screens, screens)] if len(screens) > 1 else []
        target = CAPTURES / f"{name}.json"
        target.write_text(json.dumps(
            {"columns": recorded["columns"], "every": recorded["every"],
             "screen": screens[0], "changes": changes},
            ensure_ascii=False, separators=(",", ":")))
        print(f"{target.name}  {target.stat().st_size // 1024} kB")


def require_mute():
    muted = subprocess.run(
        ["osascript", "-e", "output muted of (get volume settings)"],
        capture_output=True, text=True, check=True).stdout.strip()
    if muted != "true":
        sys.exit("Mute your Mac first: this plays a tune for a few seconds.")


def file_mode(song):
    if not AUX.exists():
        sys.exit(f"{AUX} is not built")
    require_mute()

    def tmux(*arguments):
        return subprocess.run(["tmux", "-f", "/dev/null", "-L", f"aux-captures-{os.getpid()}", *arguments],
                              capture_output=True, text=True, check=True).stdout

    tmux("new-session", "-d", "-s", "file", "-x", "80", "-y", "20", str(AUX), "--volume", "0.7", str(song))
    try:
        for _ in range(100):
            screen = tmux("capture-pane", "-e", "-p", "-t", "file")
            if "0:03 /" in screen:
                break
            time.sleep(0.1)
        else:
            sys.exit("aux never got to 0:03")
    finally:
        tmux("kill-server")
    (CAPTURES / "file.html").write_text("\n".join(to_lines(screen)).strip() + "\n")


def main():
    with tempfile.TemporaryDirectory() as directory:
        library = Path(directory) / "Music"
        library.mkdir()
        song = make_library(library)
        if sys.argv[1:] == ["--file"]:
            file_mode(song)
        else:
            pictures(Path(directory), library, song)


if __name__ == "__main__":
    main()
