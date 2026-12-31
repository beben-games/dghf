#!/usr/bin/env python3
"""Joins stills of one prop into a sheet, a cell a state, each standing on the same pixel.

    tools/art/prop_sheet.py <out.png> --cell 128 --feet 64,120 <still.png> [<still.png> ...]

Each still's drawn part (every pixel that is not fully transparent) is placed in its cell with its
lowest row just above the feet line and its middle on the feet's column, so the game draws any
state with the same offset and a hit does not move the prop. Pixels under `--alpha` (default 24)
are cleared first: the generator leaves a faint fringe that would count as drawn. Refuses a still
that does not fit its cell. Prints where each one landed.
"""

import argparse
import sys

from PIL import Image


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("out")
    parser.add_argument("stills", nargs="+")
    parser.add_argument("--cell", type=int, default=128)
    parser.add_argument("--feet", default="64,120")
    parser.add_argument("--alpha", type=int, default=24)
    args = parser.parse_args()
    feet_x, feet_y = (int(v) for v in args.feet.split(","))
    sheet = Image.new("RGBA", (args.cell * len(args.stills), args.cell), (0, 0, 0, 0))
    for number, path in enumerate(args.stills):
        still = Image.open(path).convert("RGBA")
        alpha = still.getchannel("A").point(lambda a: 0 if a < args.alpha else a)
        still.putalpha(alpha)
        box = alpha.getbbox()
        if box is None:
            print(f"refused: {path} is empty", file=sys.stderr)
            return 1
        drawn = still.crop(box)
        left = feet_x - (drawn.width + 1) // 2
        top = feet_y - drawn.height
        if left < 0 or top < 0 or left + drawn.width > args.cell:
            print(f"refused: {path} ({drawn.width}x{drawn.height}) does not fit a {args.cell} cell at {args.feet}", file=sys.stderr)
            return 1
        cell = Image.new("RGBA", (args.cell, args.cell), (0, 0, 0, 0))
        cell.paste(drawn, (left, top))
        sheet.paste(cell, (number * args.cell, 0))
        print(f"  cell {number}: {path}, {drawn.width}x{drawn.height} at x {left} to {left + drawn.width}, y {top} to {feet_y}")
    sheet.save(args.out)
    print(f"{args.out}: {len(args.stills)} cells of {args.cell}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
