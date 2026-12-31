#!/usr/bin/env python3
"""Draws the black bust the character select shows for a fighter who is not there yet (issue #175).

    tools/art/unknown_portrait.py [assets/ui/portraits/unknown_portrait.png]

Made by the team: a plain head and shoulders in near black on a transparent 256 by 256 canvas,
hard-edged like the sprites, with no feature that says who it is. No generation.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 256
BUST = (10, 11, 16, 255)
EDGE = (38, 41, 54, 255)


def draw() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    for colour, grow in ((EDGE, 3), (BUST, 0)):  # a thin lighter rim, then the bust over it
        pen.ellipse((24 - grow, 168 - grow, 232 + grow, 360 + grow), fill=colour)  # shoulders
        pen.rectangle((108 - grow, 132 - grow, 148 + grow, 190), fill=colour)  # neck
        pen.ellipse((80 - grow, 36 - grow, 176 + grow, 160 + grow), fill=colour)  # head
    return image


if __name__ == "__main__":
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/ui/portraits/unknown_portrait.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    draw().save(out)
    print(out)
