#!/usr/bin/env python3
"""Joins strips of ground or scenery end to end into one strip that repeats without a visible join.

    tools/art/strip.py loop <out.png> <strip.png> [<strip.png> ...] [--overlap 64] [--crop l,t,r,b] [--parts <prefix>]
    tools/art/strip.py match <out.png> <reference.png> <strip.png> [--crop l,t,r,b]
    tools/art/strip.py panel <out.png> <cutout.png> [--height 300]
    tools/art/strip.py rut <out.png> [--width 792] [--strength 0.65]

Each strip is cropped first (the same box for all), then laid so it overlaps the next by `overlap`
pixels, the last overlapping the first, so the result loops. Inside each overlap no pixel is blended
(a cross-fade would invent colours and blur the pixel art): a cut is found from the top row to the
bottom, moving at most one pixel sideways a row, along the path where the two strips differ least,
and each side keeps its own pixels (the minimum-error boundary cut of image quilting). The overlap
is searched over opaque pixels; where both strips are transparent the cut costs nothing, so a cut
through scenery prefers the gaps.

The result is as wide as the strips together less one overlap each. `--parts` also saves it cut
back into as many equal pieces as there were strips, `<prefix>1.png` on, for a game that lays them
side by side. The join's own measure is printed: how far the columns either side of each cut are
from each other, against the same inside the strips (1 means no worse than the art's own grain).
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageStat

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import stage_mock  # noqa: E402


def cut_path(left: Image.Image, right: Image.Image) -> list[int]:
    """For two images of the same size (the overlap seen from each strip): per row, the first column
    that is taken from `right`. Dynamic programming over the squared colour difference."""
    w, h = left.size
    a, b = left.convert("RGBA").load(), right.convert("RGBA").load()

    def cost(x: int, y: int) -> float:
        p, q = a[x, y], b[x, y]
        if p[3] < 128 and q[3] < 128:
            return 0.0
        if p[3] < 128 or q[3] < 128:
            return 3.0 * 96 * 96  # one side has art where the other has air: a poor place to cut
        return float((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2)

    total = [[cost(x, 0) for x in range(w)]]
    for y in range(1, h):
        above = total[-1]
        total.append([cost(x, y) + min(above[max(0, x - 1):min(w, x + 2)]) for x in range(w)])
    x = min(range(w), key=lambda i: total[-1][i])
    path = [x]
    for y in range(h - 1, 0, -1):
        x = min(range(max(0, x - 1), min(w, x + 2)), key=lambda i: total[y - 1][i])
        path.append(x)
    return path[::-1]


def loop(strips: list[Image.Image], overlap: int) -> tuple[Image.Image, list[int]]:
    h = strips[0].height
    step = [s.width - overlap for s in strips]
    width = sum(step)
    out = Image.new("RGBA", (width, h), (0, 0, 0, 0))
    starts, x = [], 0
    for s, d in zip(strips, step):
        starts.append(x)
        x += d
    # Lay every strip whole, then redo each overlap with its cut.
    for s, x0 in zip(strips, starts):
        out.paste(s.crop((overlap, 0, s.width, h)), ((x0 + overlap) % width, 0))
    cuts = []
    for n, s in enumerate(strips):
        nxt = strips[(n + 1) % len(strips)]
        left = s.crop((s.width - overlap, 0, s.width, h))  # this strip's tail
        right = nxt.crop((0, 0, overlap, h))  # the next strip's head, on the same pixels
        path = cut_path(left, right)
        patch = Image.new("RGBA", (overlap, h), (0, 0, 0, 0))
        lp, rp, pp = left.load(), right.load(), patch.load()
        for y in range(h):
            for i in range(overlap):
                pp[i, y] = lp[i, y] if i < path[y] else rp[i, y]
        at = (starts[n] + s.width - overlap) % width
        out.paste(patch, (at, 0))
        cuts.append((at + sum(path) // len(path)) % width)
    return out, cuts


def join_measure(image: Image.Image, at: int) -> tuple[float, float]:
    """The columns either side of `at` against each other, and the median of the same inside the image."""
    rolled = Image.new("RGBA", image.size)
    w = image.width
    rolled.paste(image.crop((at, 0, w, image.height)), (0, 0))
    rolled.paste(image.crop((0, 0, at, image.height)), (w - at, 0))
    return stage_mock.seam(rolled)


def match(reference: Image.Image, strip: Image.Image, band: int = 24) -> Image.Image:
    ref, src = reference.convert("RGB"), strip.convert("RGB")
    h = min(ref.height, src.height)

    def row_means(image: Image.Image) -> list[tuple[float, float, float]]:
        w = image.width
        rows = [ImageStat.Stat(image.crop((0, y, w, y + 1))).mean for y in range(h)]
        out = []
        for y in range(h):
            part = rows[max(0, y - band // 2):min(h, y + band // 2 + 1)]
            out.append(tuple(sum(r[c] for r in part) / len(part) for c in range(3)))
        return out

    want, have = row_means(ref), row_means(src)
    # Sideways too: a strip lit brighter at one end than the other steps where it meets the next, so
    # each column's mean (over a window of 160 columns) is brought to the strip's own overall mean.
    w = src.width
    columns = [ImageStat.Stat(src.crop((x, 0, x + 1, h))).mean for x in range(w)]
    overall = tuple(sum(c[i] for c in columns) / w for i in range(3))
    side = []
    for x in range(w):
        part = [columns[(x + k) % w] for k in range(-80, 81)]
        side.append(tuple(overall[i] - sum(c[i] for c in part) / len(part) for i in range(3)))
    palette = [c for _, c in ref.getcolors(maxcolors=1 << 24)]
    nearest: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    out = Image.new("RGB", (w, h))
    sp, op = src.load(), out.load()
    for y in range(h):
        shift = tuple(want[y][c] - have[y][c] for c in range(3))
        for x in range(w):
            p = sp[x, y]
            q = tuple(round(p[c] + shift[c] + side[x][c]) for c in range(3))
            if q not in nearest:
                nearest[q] = min(palette, key=lambda c: (c[0] - q[0]) ** 2 + (c[1] - q[1]) ** 2 + (c[2] - q[2]) ** 2)
            op[x, y] = nearest[q]
    return out.convert("RGBA")


def panel(cutout: Image.Image, height: int) -> tuple[Image.Image, tuple[int, int, int]]:
    """The panel on its canvas, and what was trimmed: columns at the left, at the right, rows at the bottom."""
    image = cutout.convert("RGBA")
    px = image.load()
    w, h = image.size

    def dark(x: int, y: int) -> bool:
        p = px[x, y]
        return p[3] > 127 and sum(p[:3]) < 90

    bottom = h
    while bottom > h - 16 and (
        sum(dark(x, bottom - 1) for x in range(w)) > w * 0.5 or not any(px[x, bottom - 1][3] > 127 for x in range(w))
    ):
        bottom -= 1
    left = 0
    while left < 12 and sum(dark(left, y) for y in range(h)) > 60:
        left += 1
    right = w
    while right > w - 12 and sum(dark(right - 1, y) for y in range(h)) > 60:
        right -= 1
    out = Image.new("RGBA", (right - left, height), (0, 0, 0, 0))
    part = image.crop((left, max(0, bottom - height), right, bottom))
    out.paste(part, (0, height - part.height))
    return out, (left, w - right, h - bottom)


def rut(width: int, strength: float) -> Image.Image:
    height = 16
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    px = image.load()
    for x in range(width):
        t = 2 * math.pi * x / width  # whole turns only, so the strip repeats
        mid = 7 + 1.5 * math.sin(3 * t) + 0.8 * math.sin(7 * t + 1)
        half = 3.2 + 1.0 * math.sin(5 * t + 2) + 0.6 * math.sin(11 * t)
        for y in range(height):
            d = y - mid
            if abs(d) <= half:
                px[x, y] = (38, 26, 18, round((84 if abs(d) < half - 1.2 else 48) * strength))
            elif 0 < d - half <= 1.3 and (x * 7 + y * 3) % 11 != 0:
                px[x, y] = (255, 232, 190, round(46 * strength))
    return image


def main(argv: list[str]) -> int:
    if len(argv) >= 2 and argv[0] == "rut":
        width = int(argv[argv.index("--width") + 1]) if "--width" in argv else 792
        strength = float(argv[argv.index("--strength") + 1]) if "--strength" in argv else 0.65
        out = Path(argv[1])
        out.parent.mkdir(parents=True, exist_ok=True)
        rut(width, strength).save(out)
        print(f"{out}: {width}x16, strength {strength}")
        return 0
    if len(argv) >= 3 and argv[0] == "panel":
        height = int(argv[argv.index("--height") + 1]) if "--height" in argv else 300
        out = Path(argv[1])
        out.parent.mkdir(parents=True, exist_ok=True)
        image, trimmed = panel(Image.open(argv[2]), height)
        image.save(out)
        print(f"{out}: {image.width}x{image.height}, trimmed {trimmed[0]} left, {trimmed[1]} right, {trimmed[2]} bottom")
        return 0
    if len(argv) >= 4 and argv[0] == "match":
        crop = tuple(int(v) for v in argv[argv.index("--crop") + 1].split(",")) if "--crop" in argv else None
        reference, strip = Image.open(argv[2]).convert("RGBA"), Image.open(argv[3]).convert("RGBA")
        if crop:
            reference, strip = reference.crop(crop), strip.crop(crop)
        out = Path(argv[1])
        out.parent.mkdir(parents=True, exist_ok=True)
        match(reference, strip).save(out)
        print(f"{out}: matched to {argv[2]}")
        return 0
    if len(argv) < 3 or argv[0] != "loop":
        print(__doc__.strip())
        return 2
    args, overlap, crop, parts = [], 64, None, None
    i = 1
    while i < len(argv):
        if argv[i] == "--overlap":
            overlap = int(argv[i + 1]); i += 2
        elif argv[i] == "--crop":
            crop = tuple(int(v) for v in argv[i + 1].split(",")); i += 2
        elif argv[i] == "--parts":
            parts = argv[i + 1]; i += 2
        else:
            args.append(argv[i]); i += 1
    out, names = Path(args[0]), args[1:]
    strips = [Image.open(n).convert("RGBA") for n in names]
    if crop:
        strips = [s.crop(crop) for s in strips]
    image, cuts = loop(strips, overlap)
    out.parent.mkdir(parents=True, exist_ok=True)
    image.save(out)
    print(f"{out}: {image.width}x{image.height} from {len(strips)} strip(s), overlap {overlap}")
    for n, at in enumerate(cuts):
        edge, inside = join_measure(image, at)
        print(f"  join {n + 1} near x {at}: {edge:.1f} against {inside:.1f} inside ({edge / max(inside, 0.01):.1f} times)")
    if parts:
        piece = image.width // len(strips)
        for n in range(len(strips)):
            right = image.width if n == len(strips) - 1 else (n + 1) * piece
            image.crop((n * piece, 0, right, image.height)).save(f"{parts}{n + 1}.png")
        print(f"  parts: {parts}1.png to {parts}{len(strips)}.png, {piece} wide")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
