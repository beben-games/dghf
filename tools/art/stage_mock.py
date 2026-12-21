#!/usr/bin/env python3
"""A 1920 by 1080 mock-up of a stage's art with the fighters standing on it, for the user's review.

    tools/art/stage_mock.py <spec.json> [--out <file>.png]     one screen, as the game frames it, beside the spec
    tools/art/stage_mock.py measure <image> [<image> ...]              the faults that can be measured

A spec: {"title", "sky": ["#top", "#horizon"], "layers": [...], "floor": {...}, "ruts": {...},
"fighters": true}. A layer is {"file", "scale", "bottom", "x", "repeat", "crop": [l, t, r, b]}:
the image, cropped first, drawn at a whole-number scale with nearest-neighbour sampling, its bottom
edge on screen row `bottom`, repeated sideways when `repeat` is true. The floor is {"file", "scale",
"squash", "crop", "tiles": [[...], ...]}: a strip repeated along the stage from the horizon down
(`squash` multiplies its height after scaling, for top-down tiles laid at the low angle), or rows of
tile files laid as a grid. Ruts are {"file", "scale"}: a see-through strip centred on each lane.

The geometry is the stage's own (scenes/levels/poc_stage/poc_stage.gd, all proposed): the front
lane at y 1000, lanes 50 pixels apart, fighters at 0.8, 1.0 and 1.2 of their size from the back
lane to the front, the ground starting 120 pixels above the back lane. Nothing is judged here:
the mock-up shows the art in place, and `measure` reports numbers.
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat

ROOT = Path(__file__).resolve().parents[2]
SCREEN = (1920, 1080)
LANES = (900, 950, 1000)
SCALES = (0.8, 1.0, 1.2)
HORIZON = LANES[0] - 120
LABEL = 44
# The fighters: file, the cell on its sheet, the feet in that cell (docs/skins.md), and which way the art faces.
JEANNE = {"file": "art/refs/jeanne_black_lys.png", "cell": (0, 0, 256, 256), "feet": (128, 245)}
SOLDIER = {"file": "assets/sprites/footsoldier/axe/sheet.png", "cell": (0, 0, 288, 256), "feet": (124, 245)}
# A small crowd: (who, x, lane, faces left). Jeanne in the middle lane, soldiers closing in from both sides.
CROWD = [
    (SOLDIER, 330, 2, False), (JEANNE, 640, 1, False), (SOLDIER, 900, 1, True), (SOLDIER, 1030, 0, True),
    (SOLDIER, 1130, 2, True), (SOLDIER, 1290, 1, True), (SOLDIER, 1400, 0, True), (SOLDIER, 1560, 2, True),
    (SOLDIER, 1700, 0, True), (SOLDIER, 1790, 1, True),
]


def rgb(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def load(spec: dict) -> Image.Image:
    image = Image.open(ROOT / spec["file"]).convert("RGBA")
    if spec.get("crop"):
        image = image.crop(tuple(spec["crop"]))
    scale = spec.get("scale", 1)
    if scale != 1:
        image = image.resize((round(image.width * scale), round(image.height * scale)), Image.NEAREST)
    return image


def paste_row(frame: Image.Image, image: Image.Image, x: int, y: int, repeat: bool) -> None:
    if not repeat:
        frame.alpha_composite(image, (x, y)) if 0 <= x and 0 <= y else frame.paste(image, (x, y), image)
        return
    start = x % image.width - image.width
    for left in range(start, frame.width, image.width):
        frame.paste(image, (left, y), image)


def draw_floor(frame: Image.Image, spec: dict) -> None:
    if spec.get("tiles"):
        # Rows of tile files from the horizon down, each row repeating its list along the stage.
        scale, squash = spec.get("scale", 1), spec.get("squash", 1.0)
        y = HORIZON
        for row in spec["tiles"]:
            tiles = [load({"file": name, "scale": scale}) for name in row]
            tiles = [t.resize((t.width, max(1, round(t.height * squash))), Image.NEAREST) for t in tiles]
            x = 0
            n = 0
            while x < frame.width:
                tile = tiles[n % len(tiles)]
                frame.paste(tile, (x, y), tile)
                x += tile.width
                n += 1
            y += tiles[0].height
            if y >= frame.height:
                break
        return
    image = load(spec)
    if spec.get("squash"):
        image = image.resize((image.width, max(1, round(image.height * spec["squash"]))), Image.NEAREST)
    y = HORIZON
    while y < frame.height:
        paste_row(frame, image, spec.get("x", 0), y, True)
        y += image.height
        if not spec.get("stack"):
            break


def draw_fighters(frame: Image.Image) -> None:
    for lane in range(3):
        for who, x, at, left in CROWD:
            if at != lane:
                continue
            sprite = Image.open(ROOT / who["file"]).convert("RGBA").crop(who["cell"])
            fx, fy = who["feet"]
            if left:
                sprite = sprite.transpose(Image.FLIP_LEFT_RIGHT)
                fx = sprite.width - fx
            s = SCALES[lane]
            sprite = sprite.resize((round(sprite.width * s), round(sprite.height * s)), Image.NEAREST)
            frame.alpha_composite(sprite, (round(x - fx * s), round(LANES[lane] - fy * s)))


def render(spec: dict) -> Image.Image:
    frame = Image.new("RGBA", SCREEN, (0, 0, 0, 255))
    top, low = (rgb(c) for c in spec.get("sky", ["#5c709a", "#8494b3"]))
    draw = ImageDraw.Draw(frame)
    for y in range(HORIZON + 1):
        t = y / HORIZON
        draw.line([(0, y), (SCREEN[0], y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, low)) + (255,))
    for layer in spec.get("layers", []):
        image = load(layer)
        paste_row(frame, image, layer.get("x", 0), layer.get("bottom", HORIZON) - image.height, layer.get("repeat", False))
    if spec.get("floor"):
        draw_floor(frame, spec["floor"])
    else:
        draw.rectangle([0, HORIZON, SCREEN[0], SCREEN[1]], fill=(78, 70, 62, 255))
    if spec.get("ruts"):
        rut = load(spec["ruts"])
        for y in LANES:
            paste_row(frame, rut, 0, y - rut.height // 2, True)
    elif spec.get("lane_lines"):
        for y in LANES:
            draw.line([(0, y), (SCREEN[0], y)], fill=(107, 98, 87, 255), width=3)
    if spec.get("fighters", True):
        draw_fighters(frame)
    out = Image.new("RGBA", (SCREEN[0], SCREEN[1] + LABEL), (24, 22, 28, 255))
    out.paste(frame, (0, LABEL))
    ImageDraw.Draw(out).text((16, 10), spec.get("title", ""), fill=(235, 225, 205, 255), font=ImageFont.load_default(size=22))
    return out


def seam(image: Image.Image, vertical: bool = True) -> tuple[float, float]:
    """How far the two outer edges are from each other, against how far neighbouring columns (or rows)
    are inside the image: a strip that repeats without a visible join scores about 1."""
    rgb_image = image.convert("RGB")
    w, h = rgb_image.size

    def line(i: int) -> Image.Image:
        return rgb_image.crop((i, 0, i + 1, h)) if vertical else rgb_image.crop((0, i, w, i + 1))

    def gap(a: int, b: int) -> float:
        return sum(ImageStat.Stat(ImageChops.difference(line(a), line(b))).mean) / 3.0

    n = w if vertical else h
    inside = sorted(gap(i, i + 1) for i in range(0, n - 1, max(1, n // 64)))
    return gap(n - 1, 0), inside[len(inside) // 2]


def pixel_size(image: Image.Image) -> float:
    """The share of horizontal neighbours that are the same colour, turned into an average run length:
    1-pixel art scores near 1.3 to 2, the same art scaled 3 times scores 3 times that."""
    rgb_image = image.convert("RGB")
    w, h = rgb_image.size
    px = rgb_image.load()
    runs, pixels = 0, 0
    for y in range(0, h, max(1, h // 48)):
        runs += 1 + sum(1 for x in range(1, w) if px[x, y] != px[x - 1, y])
        pixels += w
    return pixels / runs


def tone(image: Image.Image) -> tuple[float, float, float]:
    """Mean lightness, its spread (contrast) and mean saturation, each 0 to 1, over the opaque pixels."""
    rgba = image.convert("RGBA")
    mask = rgba.getchannel("A").point(lambda a: 255 if a > 127 else 0)
    hsv = rgba.convert("RGB").convert("HSV")
    value = ImageStat.Stat(hsv.getchannel("V"), mask)
    saturation = ImageStat.Stat(hsv.getchannel("S"), mask)
    return value.mean[0] / 255, value.stddev[0] / 255, saturation.mean[0] / 255


def measure(paths: list[str]) -> None:
    print(f"{'image':<58} {'size':>9} {'colours':>7} {'run':>5} {'seam x':>12} {'light':>5} {'contr':>5} {'sat':>5} {'clear':>5}")
    for name in paths:
        image = Image.open(name).convert("RGBA")
        colours = len(image.convert("RGB").getcolors(maxcolors=1 << 24) or [])
        edge, inside = seam(image)
        light, contrast, saturation = tone(image)
        clear = 1 - ImageStat.Stat(image.getchannel("A")).mean[0] / 255
        label = "/".join(Path(name).parts[-2:])
        print(f"{label:<58} {image.width:>4}x{image.height:<4} {colours:>7} {pixel_size(image):>5.2f} "
              f"{edge:>5.1f}/{inside:<5.1f} {light:>5.2f} {contrast:>5.2f} {saturation:>5.2f} {clear:>5.2f}")


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__.strip())
        return 2
    if argv[0] == "measure":
        measure(argv[1:])
        return 0
    spec = json.loads(Path(argv[0]).read_text())
    out = Path(argv[argv.index("--out") + 1]) if "--out" in argv else Path(argv[0]).with_suffix(".png")
    out.parent.mkdir(parents=True, exist_ok=True)
    render(spec).convert("RGB").save(out)
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
