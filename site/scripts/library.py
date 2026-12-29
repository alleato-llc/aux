"""A made-up music library: silence with invented tags and drawn covers, except for one
generated tune."""

import math
import struct
import subprocess
import zlib
from concurrent.futures import ThreadPoolExecutor

# (artist, album, year, genre, extension, encoder, titles). One for each format aux
# lists, so that a format it could not read would be missing from the picture.
LIBRARY = [
    ("Attic Radio", "Paper Moons", 2019, "Folk", "mp3", ["-c:a", "libmp3lame"],
     ["Kite String", "Tin Roof", "Letters Home", "Paper Moons"]),
    ("Cold Harbor", "Breakwater", 2016, "Post-Rock", "m4a", ["-c:a", "alac"],
     ["Signal Fire", "Undertow", "Breakwater"]),
    ("Dial Tone Trio", "Party Line", 1962, "Jazz", "wav", [],
     ["Hold Music", "Long Distance", "Party Line", "Busy Signal"]),
    ("Field Kit", "Topsoil", 2022, "Electronic", "opus", ["-c:a", "libopus"],
     ["Loam", "Silt", "Clay", "Bedrock"]),
    ("Night Bus", "Last Stop, First Light", 2021, "Synthwave", "flac",
     ["-c:a", "flac", "-sample_fmt", "s16"],
     ["Depot", "Sodium Lamps", "Window Seat", "Ring Road", "Request Stop",
      "Last Stop", "First Light"]),
    ("Pocket Orchard", "Windfall", 2018, "Indie", "ogg", ["-c:a", "vorbis", "-strict", "-2", "-ac", "2"],
     ["Bramley", "Russet", "Windfall"]),
    ("Slow Elevator", "Mezzanine Level", 1978, "Easy Listening", "aiff", [],
     ["Doors Closing", "Going Up", "Going Down"]),
    ("Sunday Drivers", "Scenic Route", 1974, "Country", "aac", ["-c:a", "aac"],
     ["Gravel", "Overlook", "Scenic Route"]),
    ("The Understudies", "Matinee", 1967, "Soul", "wv", ["-c:a", "wavpack"],
     ["House Lights", "Second Act", "Curtain Call"]),
]
ALBUM, TRACK = 4, 2  # the one that plays: "Window Seat"


def tune():
    """Drums, a bass, an arpeggio, a pad and a lead over four chords, for ffmpeg."""
    chords = [(110.0, 220.0, 261.63, 329.63), (87.31, 174.61, 220.0, 261.63),
              (130.81, 261.63, 329.63, 392.0), (98.0, 196.0, 246.94, 293.66)]
    parts = []
    for number, (root, *notes) in enumerate(chords):
        on = f"between(mod(t,8),{number * 2},{number * 2 + 1.9999})"
        bass = f"0.3*sin(2*PI*{root / 2}*t)*exp(-4*mod(t,0.5))"
        pad = "+".join(f"0.05*sin(2*PI*{note}*t)" for note in notes)
        steps = [notes[0] * 2, notes[1] * 2, notes[2] * 2, notes[1] * 4]
        arpeggio = "+".join(
            f"between(mod(t,0.5),{step * 0.125},{step * 0.125 + 0.1249})"
            f"*(0.22*sin(2*PI*{note}*t)+0.1*sin(4*PI*{note}*t)+0.05*sin(8*PI*{note}*t))"
            for step, note in enumerate(steps))
        parts.append(f"{on}*({bass}+{pad}+({arpeggio})*exp(-9*mod(t,0.125)))")
    hat = "0.4*(random(0)-0.5)*exp(-40*mod(t+0.25,0.5))"
    kick = "0.5*sin(2*PI*(52*mod(t,0.5)+6*(1-exp(-30*mod(t,0.5)))))*exp(-9*mod(t,0.5))"
    snare = "0.25*(random(1)-0.5)*exp(-14*mod(t+0.5,1))"
    melody = [659.25, 783.99, 880, 783.99, 1046.5, 987.77, 783.99, 659.25]
    harmonics = [(4, 0.6), (6, 0.45), (8, 0.3), (12, 0.2)]
    lead = "+".join(
        f"between(mod(t,4),{step * 0.5},{step * 0.5 + 0.499})"
        f"*0.09*(sin(2*PI*{note}*t+0.9*sin(2*PI*5*t))"
        + "".join(f"+{loud}*sin({n}*PI*{note}*t)" for n, loud in harmonics) + ")"
        for step, note in enumerate(melody))
    return "0.8*(" + "+".join([*parts, hat, kick, snare, lead]) + ")"


def mix(a, b, share):
    share = max(0, min(1, share))
    return tuple(p * (1 - share) + q * share for p, q in zip(a, b))


# The covers: each gives a color for a point, both ways from 0 to 1.

def moons(x, y):
    for cx, cy, r in [(0.3, 0.34, 0.2), (0.64, 0.5, 0.24), (0.36, 0.74, 0.13)]:
        if math.hypot(x - cx, y - cy) < r:
            if math.hypot(x - cx - 0.07, y - cy + 0.04) > r * 0.86:
                return mix((250, 236, 200), (214, 170, 110), (x - cx + r) / (2 * r))
            return 52, 92, 110
    return mix((30, 62, 84), (60, 110, 120), y)


def sea(x, y):
    if y > 0.5 + 0.05 * math.sin(x * 14) + 0.03 * math.sin(x * 31 + 1):
        return mix((20, 120, 150), (6, 30, 60), y * 2 - 1 + 0.1 * math.sin(y * 70 + x * 12))
    if math.hypot(x - 0.75, y - 0.22) < 0.09:
        return 240, 120, 60
    return mix((235, 240, 238), (150, 196, 206), y * 1.6)


def tiles(x, y):
    colors = [(226, 60, 50), (245, 190, 40), (30, 110, 90), (20, 50, 90)]
    return colors[(int(x * 4) + int(y * 4) * 3 + int(x * 4 % 1 > y * 4 % 1)) % 4]


def soil(x, y):
    return mix((90, 150, 60), (60, 34, 20), y * 1.4 + 0.12 * math.sin(x * 18 + y * 6))


def sunset(x, y):
    if math.hypot(x - 0.5, y - 0.52) < 0.27 and not (y > 0.5 and int(y * 34) % 3 == 0):
        return mix((255, 220, 90), (255, 70, 130), (y - 0.25) * 1.9)
    if y > 0.72:
        depth = 1 / (y - 0.7)
        across = (x - 0.5) * depth * 1.2
        on_line = abs(across - round(across)) < 0.0072 * depth or abs(depth - round(depth)) < 0.09
        return (240, 70, 200) if on_line else (18, 8, 40)
    return mix((18, 10, 48), (240, 90, 120), y * 1.5)


def fruit(x, y):
    distance = math.hypot(x - 0.5, (y - 0.55) * 1.05)
    if distance < 0.3:
        return mix((250, 120, 60), (170, 20, 40), distance * 3 + x - 0.4)
    return (90, 60, 30) if abs(x - 0.52) < 0.015 and 0.15 < y < 0.28 else (246, 226, 180)


def shutter(x, y):
    if int(y * 12) % 2:
        return mix((200, 200, 200), (60, 60, 64), abs(x - 0.5) * 2)
    return 120, 120, 124


def road(x, y):
    if y < 0.45:
        return mix((250, 200, 120), (240, 130, 70), y * 2)
    if abs(x - 0.5) < (y - 0.42) * 0.7:
        return (240, 220, 90) if abs(x - 0.5) < 0.012 and int(y * 22) % 2 else (60, 56, 60)
    return 150, 90, 40


def curtain(x, y):
    if y < 0.8 or abs(x - 0.5) > 0.4:
        return mix((180, 16, 30), (70, 4, 14), 0.5 + 0.5 * math.sin(x * 46))
    return 224, 180, 80


COVERS = [moons, sea, tiles, soil, sunset, fruit, shutter, road, curtain]


def png(cover, side=320):
    rows = b"".join(
        b"\0" + bytes(int(max(0, min(255, channel)))
                      for x in range(side) for channel in cover(x / side, y / side))
        for y in range(side))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", side, side, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


def make_library(directory):
    def make(album, track):
        artist, name, year, genre, extension, encoder, titles = LIBRARY[album]
        title = titles[track]
        folder = directory / f"{artist} - {name}"
        folder.mkdir(exist_ok=True)
        target = folder / f"{track + 1:02} {title}.{extension}"
        seconds = 170 + (album * 53 + track * 37) % 140
        playing = (album, track) == (ALBUM, TRACK)
        # Half a minute of it is all that is ever used, and working it out is slow.
        source = f"aevalsrc='{tune()}':s=44100:d=30,apad" if playing else "anullsrc=r=44100:cl=mono"
        rate = ["-ar", "48000"] if extension == "opus" else []
        tags = {"title": title, "artist": artist, "album": name, "date": year,
                "genre": genre, "track": track + 1}
        # Raw AAC has nowhere else to put them, and AIFF needs asking.
        extra = {"aac": ["-write_id3v2", "1"], "aiff": ["-write_id3v2", "1"]}
        subprocess.run(
            ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", source, "-t", str(seconds),
             *encoder, *rate, *extra.get(extension, []),
             *(part for key, value in tags.items()
               for part in ("-metadata", f"{key}={value}")), str(target)], check=True)
        return target

    for (artist, name, *_), cover in zip(LIBRARY, COVERS):
        folder = directory / f"{artist} - {name}"
        folder.mkdir(exist_ok=True)
        (folder / "cover.png").write_bytes(png(cover))

    jobs = [(album, track) for album, entry in enumerate(LIBRARY)
            for track in range(len(entry[-1]))]
    with ThreadPoolExecutor(4) as pool:
        made = list(pool.map(lambda job: make(*job), jobs))
    return made[jobs.index((ALBUM, TRACK))]
