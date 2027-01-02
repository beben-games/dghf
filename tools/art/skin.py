#!/usr/bin/env python3
"""Builds a character's skins from a recipe and the game's own data.

    tools/art/skin.py plan   art/skins/jeanne.json [version ...]   what each version needs; spends nothing
    tools/art/skin.py build  art/skins/jeanne.json [version ...]   generates what is missing, then bakes
    tools/art/skin.py bake   art/skins/jeanne.json [version ...]   sheet.png + skin.json from what exists
    tools/art/skin.py review art/skins/jeanne.json [version ...]   reports/skin_<name>.html, a GIF per animation
    tools/art/skin.py check  art/skins/jeanne.json [version ...]   measures every used frame against docs/art-rules.md

A recipe (docs/design/2026-11-09-jeanne-paladin-and-generated-skins.md) names the character's
versions, each a still in the in-game stance with its weapon, and its animations: the motion in
words (one text, or one per weapon), the frames to ask for and which of them the game uses. The
animation names the game asks for come from the recipe and are checked against the move files
(`animation = &"..."` in data/moves/<folder>/*.tres): `plan` names a move whose animation is missing.

Every animation is one PixMiniMax call from a still (tools/art/gen.py runs it, so the ledger and the
allowance apply). A call's id carries a hash of everything that shapes it (the input frames, the
motion, the frame count), so changing a motion regenerates that animation alone and nothing else.
An entry may start from another animation's frame (`start`: a get-up starts from the knockdown's
last frame), end on the still (`end: "still"`, so a move returns to the stance and a loop closes),
take its frames from another generation (`from`), or ask for `room`: the still is shifted that many
pixels back on the canvas so an attack has empty canvas to reach into, and the bake shifts the
frames forward again on a wider cell.

`check` measures what can be measured of docs/art-rules.md, frame by frame: colours the still does not
have (a hit effect painted into the frame: a red streak, a flash), a frame much larger than the
still (a motion smear, a slash crescent), and on ground animations feet that leave the feet line.
It catches the gross faults; small ones (a bent shaft, an eye, sparkles in the figure's own colours)
still need eyes on the review page.

`specks` names, per version and animation, the largest group of stray pixels to drop from its frames
(a few pixels a generation left beside the figure); anything that touches the figure is kept.

A take's `retouch`, by version, repairs frames the model drew a slash across (`copy` a clean frame of the same pose
over one, `erase` a stroke out of one), and its `trail` marks the blade where the cut starts and where
it lands: the bake draws the slash from those marks, on the blade's own path, as an effect that goes
with the fighter (`Skin.take`, `Skin.trails`, `blade_trail`). Both are keyed by the version whose
generation they were read from. `below_feet` on an air take says its weapon ends under her soles.

An attack whose entry says `hit: "reach"` is retimed against its move file: the bake writes one frame
per tick of the move, so the first frame at full reach is on screen on the first tick the hit box is
out. The game spreads an attack's frames evenly over its move, which no generation is timed for.
`hit_tick` names that tick for a move whose first hit box is not the one the reach belongs to (a
strike behind before the thrust). A move with no hit box that throws something is timed by the tick
its projectile leaves (`projectile_frame`): the frame at full reach is the release. `hit_frame` names
the used frame that goes on that tick, for a pose whose moment is not its furthest reach (a spear
raised to cast).

An animation named like a move's id is that move's own: the game shows it for that move in place
of the animation the move names, and it is timed against that move. That is how two moves that
share an animation today (the running light plays `light`) get one each, and how a skin without it
keeps working.

The same cell is stored once: animations that share frames (two moves cut from one take, a frame
held, the still every attack ends on) point at one cell. `columns` in the recipe sets the sheet's
width in cells (8 without it); the bake says so when a side passes 4,096 pixels, the size older
graphics hardware is safe up to.

The bake lays every used frame on one cell (the canvas plus the largest room) with the feet on the
recipe's feet point, as docs/skins.md asks, and writes the skin.json FighterSkin loads. It writes
under the recipe's `out` (assets/sprites/<name> without one), in a folder named for the version; a
version with an `out` of its own bakes there instead, which is how an approved version goes into the
game's assets while the others stay in the working folder.

A motion, a pose or the recipe's stance is one text for every version, or a table of texts by
version name (or by weapon): a version that carries other gear, a man whose shield has broken, is
described in its own words and generated from its own still. The frames an animation uses (`use`)
can be such a table too, with `default` for the versions it does not name, since another still's
take of the same motion has its moments on other frames. A version's `without` names the
animations it does not have (no block without a shield); it is then baked without them, and only
the takes its own animations use are generated for it. That is how an enemy gets a second sheet
for another state or another loadout at the cost of its animations alone.

A version with a `base` is another version's generations baked differently: it costs nothing to
generate. A version's `effects` (a table, or the name of one in the recipe's `effect_sets`) name a /vfx
strip (by its path without extension) for an animation. The bake
copies the chosen `frames` of the strip into the skin's folder and writes, in skin.json, the frame of
the animation the effect starts on (the first at full reach) and where its left centre goes: on the
weapon's tip, `overlap` pixels back. The game plays it as an effect of its own (systems/combat/
effects.gd), over the enemies and past the edge of the 256 pixel canvas PixelLab animates on, and
neither a cancel nor a hit's freeze cuts it. An effect drawn into the frames could do none of that.

An attack whose entry says `hit: "reach"` is retimed against its move file: the bake writes one frame
per tick of the move, so the first frame at full reach is on screen on the first tick the hit box is
out. The game spreads an attack's frames evenly over its move, which no generation is timed for.

The bake lays every used frame on one cell (the canvas plus the largest room) with the feet on the
recipe's feet point, as docs/skins.md asks, and writes the skin.json FighterSkin loads.
"""

import base64
import hashlib
import html
import io
import json
import math
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import gen  # noqa: E402

ROOT = HERE.parent.parent
RAW = ROOT / "art" / "raw"
WORK = ROOT / "art" / "work"
JOBS = ROOT / "art" / "jobs"
COLUMNS = 8
SAFE_SIDE = 4096  # the texture size older graphics hardware is safe up to
REACHED = 3  # a frame within this many pixels of the furthest reach counts as extended
GROUND = (78, 70, 62, 255)


def text_for(value, weapon: str, version: str = "") -> str:
    """One text, or the one for this version (by its name, else by its weapon)."""
    if isinstance(value, dict):
        value = value[version] if version in value else value[weapon]
    return value.replace("{weapon}", weapon)


def own_name(path: Path, text: str) -> str:
    """The name an animation has to be one move's own: the move's id, which is what the game asks a
    skin for (FighterView.move_animation), or the file's name for a move with no id. The two are the
    same for Jeanne's moves and differ for the two prototypes' (`striker_light_2` in
    data/moves/striker/light_2.tres)."""
    ident = re.search(r'^id = &"([^"]+)"', text, re.M)
    return ident.group(1) if ident else path.stem


def frames_of(call_dir: Path) -> list[Path]:
    return sorted(call_dir.glob("[0-9][0-9].png"))


def pick(frames: list, use: str) -> list:
    """`use` is a Python slice over the returned frames, whose first is the input frame: "1:", "-1:", "2:8",
    or the frames by number with commas, to leave one out: "0,1,2,4".
    Two words pick by what the frames show, since a knock-back leaves the ground on a different frame
    in every take: "air" is the frames from the body leaving its stance until it lies flat, "down" the
    last two lying frames."""
    if "," in use:  # the frames by number, to leave one out: "0,1,2,4"
        return [frames[int(n)] for n in use.split(",")]
    if use in ("air", "down"):
        boxes = [Image.open(p).getbbox() or (0, 0, 0, 0) for p in frames]
        # The body has come to rest from the first frame of the trailing run that sits where the last one does.
        rest = len(frames) - 1
        while rest > 1 and max(abs(a - b) for a, b in zip(boxes[rest - 1], boxes[-1])) <= 8:
            rest -= 1
        if use == "down":
            return frames[max(rest, len(frames) - 2):]
        height = boxes[0][3] - boxes[0][1]
        left = next((i for i, b in enumerate(boxes) if i and b[3] - b[1] < 0.88 * height), max(rest - 1, 1))
        return frames[left:rest] or frames[rest - 1:rest]
    parts = [int(p) if p else None for p in use.split(":")]
    return frames[slice(*parts)] if len(parts) > 1 else [frames[parts[0]]]


def effect_frames(stem: str) -> list[Image.Image]:
    """The frames of a /vfx effect, from its strip and the JSON beside it."""
    strip = Image.open(ROOT / f"{stem}.png").convert("RGBA")
    frames = json.loads((ROOT / f"{stem}.json").read_text())["frames"]
    frames = frames if isinstance(frames, list) else list(frames.values())
    return [strip.crop((f["frame"]["x"], f["frame"]["y"], f["frame"]["x"] + f["frame"]["w"], f["frame"]["y"] + f["frame"]["h"]))
            for f in frames]


def without_specks(frame: Image.Image, largest: int) -> Image.Image:
    """The frame without its specks: groups of at most `largest` touching pixels that stand more than
    3 pixels clear of anything bigger. A generation sometimes leaves a few stray pixels beside the figure."""
    width, height = frame.size
    solid = [a > 40 for a in frame.getchannel("A").tobytes()]
    group = [0] * len(solid)
    groups: list[list[int]] = [[]]
    for start in range(len(solid)):
        if not solid[start] or group[start]:
            continue
        members, stack = [], [start]
        group[start] = len(groups)
        while stack:
            at = stack.pop()
            members.append(at)
            x, y = at % width, at // width
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1), (x + 1, y + 1), (x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1)):
                if 0 <= nx < width and 0 <= ny < height and solid[ny * width + nx] and not group[ny * width + nx]:
                    group[ny * width + nx] = len(groups)
                    stack.append(ny * width + nx)
        groups.append(members)
    out = frame.copy()
    for number, members in enumerate(groups):
        if not members or len(members) > largest:
            continue
        near = any(group[ny * width + nx] and len(groups[group[ny * width + nx]]) > largest
                   for at in members for ny in range(max(at // width - 3, 0), min(at // width + 4, height))
                   for nx in range(max(at % width - 3, 0), min(at % width + 4, width)))
        if not near:
            for at in members:
                out.putpixel((at % width, at // width), (0, 0, 0, 0))
    return out


def pale(pixel: tuple) -> bool:
    """A trail's inks: white, cream and light gold. Armour's steel and its darker gold trim are not."""
    r, g, b = pixel[:3]
    return (r >= 225 and g >= 178 and b <= 225) or min(r, g, b) >= 245


def erased(frame: Image.Image, strokes: list[dict]) -> Image.Image:
    """The frame without what lies along each stroke: every pixel within half its `width` of its `line`
    (points in the frame's own pixels), or with `ink: "pale"` only a trail's inks there, for a line the
    model drew across the figure. A pixel taken out of the figure, one with kept pixels close above and
    below it, takes the nearer one's colour, so a boot the line crossed is whole again."""
    frame = frame.copy()
    px = frame.load()
    width, height = frame.size
    gone: list[tuple[int, int]] = []
    for stroke in strokes:
        points, reach = stroke["line"], float(stroke.get("width", 6)) / 2.0
        only_pale = stroke.get("ink") == "pale"
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            for y in range(max(int(min(y0, y1) - reach), 0), min(int(max(y0, y1) + reach) + 2, height)):
                for x in range(max(int(min(x0, x1) - reach), 0), min(int(max(x0, x1) + reach) + 2, width)):
                    if px[x, y][3] <= 40 or (only_pale and not pale(px[x, y])):
                        continue
                    dx, dy = x1 - x0, y1 - y0
                    along = 0.0 if dx == dy == 0 else max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)))
                    if math.hypot(x - (x0 + along * dx), y - (y0 + along * dy)) <= reach:
                        gone.append((x, y))
                        px[x, y] = (0, 0, 0, 0)
    taken = set(gone)
    for x, y in gone:
        above = next(((x, y - d) for d in range(1, 5) if y - d >= 0 and (x, y - d) not in taken and px[x, y - d][3] > 40), None)
        below = next(((x, y + d) for d in range(1, 5) if y + d < height and (x, y + d) not in taken and px[x, y + d][3] > 40), None)
        if above and below:
            px[x, y] = px[above] if y - above[1] <= below[1] - y else px[below]
    return frame


# A blade trail's frames, as the animation model draws one: it is there whole on the tick the cut
# lands, steel-streaked where the blade has just been, then white, then it thins from its tail to a
# line. `tail` is how far along the cut the trail starts, `depth` its thickness in blade lengths,
# `lead` the streaks behind the blade.
TRAIL_RIM = (227, 181, 100, 255)
TRAIL_FRAMES = [
    {"tail": 0.00, "depth": 1.05, "core": (251, 252, 252, 255), "lead": [(152, 166, 180, 255), (194, 208, 216, 255)]},
    {"tail": 0.06, "depth": 0.95, "core": (251, 252, 252, 255), "lead": [(243, 208, 110, 255), (253, 238, 159, 255)]},
    {"tail": 0.22, "depth": 0.70, "core": (251, 252, 252, 255), "lead": [(252, 242, 189, 255)]},
    {"tail": 0.42, "depth": 0.38, "core": (251, 246, 221, 255), "lead": []},
    {"tail": 0.60, "depth": 0.14, "core": (243, 208, 110, 255), "lead": []},
]
TRAIL_BEHIND_BLADE = 5  # pixels of the cut's end left to the blade itself


def blade_trail(start: tuple, end: tuple, pivot: tuple, turn: str) -> tuple[list[Image.Image], tuple[int, int]]:
    """A slash trail that lies where the blade went: `start` and `end` are the blade as (base, tip) in
    one space, where the cut begins and where it lands, and the blade is turned between them about
    `pivot`, "cw" or "ccw" as seen, its distance from the pivot growing or shrinking evenly. The trail's
    outer edge is the tip's path and its inner edge the base's, closing on the tip's toward the tail.
    Returns the frames, cropped to what they all cover, and where that crop's corner is in the space."""
    def polar(point):
        return math.hypot(point[0] - pivot[0], point[1] - pivot[1]), math.atan2(point[1] - pivot[1], point[0] - pivot[0])

    def sweep(a, b):  # the angle from a to b the way the blade turns; y grows downward, so "cw" is rising angles
        d = (b - a) % math.tau
        return d if turn == "cw" else d - math.tau

    paths = []
    for first, last in ((start[0], end[0]), (start[1], end[1])):
        (r0, a0), (r1, a1) = polar(first), polar(last)
        paths.append((r0, r1, a0, sweep(a0, a1)))

    def at(which: int, s: float) -> tuple[float, float]:
        r0, r1, a0, da = paths[which]
        r, a = r0 + (r1 - r0) * s, a0 + da * s
        return pivot[0] + r * math.cos(a), pivot[1] + r * math.sin(a)

    steps = 64
    length = sum(math.dist(at(1, n / steps), at(1, (n + 1) / steps)) for n in range(steps))
    head = 1.0 - TRAIL_BEHIND_BLADE / max(length, 1.0)
    reach = [c for n in range(steps + 1) for p in (at(0, n / steps), at(1, n / steps)) for c in p]
    pad = 4
    left, top = int(min(reach[0::2])) - pad, int(min(reach[1::2])) - pad
    size = (int(max(reach[0::2])) + pad - left, int(max(reach[1::2])) + pad - top)

    def edge(s: float, tail: float, depth: float, across: float, inset: float = 0.0) -> tuple[float, float]:
        """The point at `s` along the cut and `across` of the way from the tip's path to the inner edge."""
        tip, base = at(1, s), at(0, s)
        blade = math.dist(tip, base) or 1.0
        thick = blade * depth * (max(s - tail, 0.0) / max(head - tail, 1e-6)) ** 0.6
        inward = ((base[0] - tip[0]) / blade, (base[1] - tip[1]) / blade)
        d = min(max(thick * across, inset), max(thick - inset, 0.0)) if inset else thick * across
        return tip[0] + inward[0] * d - left, tip[1] + inward[1] * d - top

    def band(draw, tail, depth, first, outer, inner, ink, inset=0.0, pointed=False):
        """Fills the trail from `first` to the blade between two fractions of its thickness. A `pointed`
        band starts as a point on its middle line and opens to its full width at the blade: a streak."""
        ss = [first + (head - first) * n / steps for n in range(steps + 1)]
        middle = (outer + inner) / 2.0

        def open_at(s: float, side: float) -> float:
            return middle + (side - middle) * (s - first) / max(head - first, 1e-6) if pointed else side

        draw.polygon([edge(s, tail, depth, open_at(s, outer), inset) for s in ss]
                     + [edge(s, tail, depth, open_at(s, inner), inset) for s in reversed(ss)], fill=ink)

    frames = []
    for look in TRAIL_FRAMES:
        frame = Image.new("RGBA", size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(frame)
        tail, depth = look["tail"], look["depth"]
        band(draw, tail, depth, tail, 0.0, 1.0, TRAIL_RIM)
        band(draw, tail, depth, tail + 0.03, 0.0, 1.0, look["core"], inset=2.0)
        streaks = [(0.12, 0.24, 0.50), (0.34, 0.42, 0.34), (0.52, 0.64, 0.58), (0.74, 0.80, 0.30), (0.86, 0.94, 0.42)]
        for n, (outer, inner, long) in enumerate(streaks if look["lead"] else []):
            band(draw, tail, depth, head - long * (head - tail), outer, inner, look["lead"][n % len(look["lead"])], pointed=True)
        frames.append(frame)
    return frames, (left, top)


def tip_of(cell: Image.Image) -> tuple[int, int]:
    """The furthest point drawn in front, on a cell that faces right: its x, and the middle height of
    the last few columns, where a levelled weapon's tip is."""
    solid = cell.getchannel("A").point(lambda a: 255 if a > 40 else 0)
    box = solid.getbbox()
    if not box:
        return 0, 0
    tip = solid.crop((box[2] - 6, 0, box[2], cell.height)).getbbox()
    return box[2], (tip[1] + tip[3]) // 2


class Skin:
    def __init__(self, recipe_path: Path):
        self.recipe = json.loads(recipe_path.read_text())
        self.name = self.recipe["name"]
        self.concept = f"skin_{self.name}"
        self.canvas = int(self.recipe.get("canvas", 256))
        self.animations = self.recipe["animations"]

    def versions(self, wanted: list[str]) -> list[str]:
        unknown = [v for v in wanted if v not in self.recipe["versions"]]
        if unknown:
            raise SystemExit(f"unknown version(s): {', '.join(unknown)}")
        return wanted or list(self.recipe["versions"])

    def spec(self, version: str) -> dict:
        """A version's entry, with what it leaves out taken from its `base`."""
        raw = self.recipe["versions"][version]
        return {**self.recipe["versions"][raw["base"]], **raw} if "base" in raw else raw

    def source(self, version: str) -> str:
        """The version whose generations this one uses: itself, or its `base`."""
        return self.recipe["versions"][version].get("base", version)

    def still(self, version: str) -> Image.Image:
        """A version's still on the canvas. An edit can come back with the figure moved; `shift` in the
        recipe puts its feet back on the feet point, so every version shares one."""
        spec = self.spec(version)
        image = Image.open(ROOT / spec["still"]).convert("RGBA")
        dx, dy = spec.get("shift", [0, 0])
        if dx or dy:
            moved = Image.new("RGBA", image.size, (0, 0, 0, 0))
            moved.paste(image, (dx, dy))
            image = moved
        return image

    def generated(self, version: str = "") -> list[str]:
        """The entries that are generations (not taken from another), dependencies first. For a
        version that leaves animations out (`without`), only the ones its own animations need:
        the takes another version tried and set aside are not generated again for it."""
        names = [n for n, a in self.animations.items() if "from" not in a]
        if version and self.spec(version).get("without"):
            needed: set[str] = set()
            todo = self.names(version)
            while todo:
                name = todo.pop()
                if name in needed:
                    continue
                needed.add(name)
                entry = self.animations[name]
                todo += [entry[key]["anim"] for key in ("from", "start") if key in entry]
            names = [n for n in names if n in needed]
        return sorted(names, key=lambda n: 1 if "start" in self.animations[n] else 0)

    def room(self, anim: str) -> int:
        entry = self.animations[anim]
        if "from" in entry:
            return self.room(entry["from"]["anim"])
        if "start" in entry:
            return self.room(entry["start"]["anim"])
        return int(entry.get("room", 0))

    def call(self, version: str, anim: str) -> dict | None:
        """The gen.py call for one animation of one version, or None while the frame it starts from
        does not exist yet. Prepared input frames are written under art/work."""
        spec, entry = self.spec(version), self.animations[anim]
        version = self.source(version)  # a based version uses its base's generations, under its base's ids
        weapon = spec["weapon"]
        still = self.still(version)
        work = WORK / self.concept / version
        work.mkdir(parents=True, exist_ok=True)
        room = self.room(anim)
        if "start" in entry:
            source = self.call_dir(version, entry["start"]["anim"])
            frames = frames_of(source) if source else []
            if not frames:
                return None
            first = Image.open(frames[entry["start"].get("frame", -1)]).convert("RGBA")
        else:
            first = Image.new("RGBA", still.size, (0, 0, 0, 0))
            first.paste(still, (-room, 0))
        first_path = work / f"{anim}_first.png"
        first.save(first_path)
        body = {
            "first_frame": {"file": str(first_path.relative_to(ROOT)), "kind": "subject"},
            "description": text_for(entry["motion"], weapon, version),
            "frame_count": int(entry["frames"]),
            "no_background": True,
            "direction": self.recipe.get("direction", "east"),
            "view": self.recipe.get("view", "side"),
            "subject_description": spec["subject"],
            "initial_pose": text_for(entry.get("pose", self.recipe["stance"]), weapon, version),
        }
        inputs = [first.tobytes()]
        if entry.get("end") == "still":
            last = Image.new("RGBA", still.size, (0, 0, 0, 0))
            last.paste(still, (-room, 0))
            last_path = work / f"{anim}_last.png"
            last.save(last_path)
            body["last_frame"] = {"file": str(last_path.relative_to(ROOT)), "kind": "subject"}
            inputs.append(last.tobytes())
        for key in ("seed", "drift_threshold"):
            if key in entry:
                body[key] = entry[key]
        reroll = self.recipe.get("rerolls", {}).get(version, {}).get(anim)
        if reroll:  # another take of this one animation: the seed changes its hash, so only it is regenerated
            body["seed"] = int(reroll)
        shape = json.dumps({k: v for k, v in body.items() if k not in ("first_frame", "last_frame")}, sort_keys=True).encode()
        digest = hashlib.sha256(shape + b"".join(inputs)).hexdigest()[:6]
        return {"id": f"{version}__{anim}_{digest}", "endpoint": "/animate-pixminimax",
                "estimate": max(1, int(entry["frames"]) // 6), "body": body}

    def call_dir(self, version: str, anim: str) -> Path | None:
        """Where the current recipe's generation of an animation is, if it was made."""
        call = self.call(version, anim)
        if call is None:
            return None
        folder = RAW / self.concept / call["id"]
        return folder if frames_of(folder) else None

    def pending(self, versions: list[str]) -> tuple[list[dict], list[str]]:
        calls, waiting = [], []
        for version in versions:
            for anim in self.generated(version):
                call = self.call(version, anim)
                if call is None:
                    waiting.append(f"{version}/{anim}")
                elif not frames_of(RAW / self.concept / call["id"]):
                    calls.append(call)
        return calls, waiting

    def used(self, version: str, anim: str) -> list[Image.Image] | None:
        """The frames the game uses for an animation, on the cell, or None if not generated yet."""
        entry = self.animations[anim]
        source = entry["from"]["anim"] if "from" in entry else anim
        use = entry["from"].get("use", "0:") if "from" in entry else entry.get("use", "0:")
        if isinstance(use, dict):  # by version: another take of the same motion has its moments elsewhere
            use = use[self.source(version)] if self.source(version) in use else use["default"]
        folder = self.call_dir(version, source)
        if folder is None:
            return None
        room, width = self.room(anim), self.canvas + max(self.room(a) for a in self.animations)
        cells = []
        paths = frames_of(folder)
        for path in pick(paths, use):
            frame = self.take(version, source, paths, paths.index(path))
            cell = Image.new("RGBA", (width, self.canvas), (0, 0, 0, 0))
            cell.paste(frame, (room, self.lift(version, entry, frame)))
            cells.append(cell)
        return cells

    def take(self, version: str, source: str, paths: list[Path], number: int) -> Image.Image:
        """Frame `number` of a generation as the bake uses it: without its specks, and retouched as the
        take's entry says for the version that generated it. `retouch.copy` shows another frame in its
        place (a clean frame of the same held pose for one the model drew a slash across);
        `retouch.erase` takes strokes out of a frame, and is read for the frame that is shown, so
        strokes for a frame that is itself copied over do nothing."""
        retouch = self.by_version(version, source, "retouch")
        number = int(retouch.get("copy", {}).get(str(number), number))
        frame = Image.open(paths[number]).convert("RGBA")
        strokes = retouch.get("erase", {}).get(str(number))
        if strokes:
            frame = erased(frame, strokes)
        specks = self.recipe.get("specks", {}).get(self.source(version), {}).get(source)
        if specks:
            frame = without_specks(frame, int(specks))
        return frame

    def lift(self, version: str, entry: dict, frame: Image.Image) -> int:
        """How far down the bake moves a frame on its cell. In the air the body keeps its place and the
        legs tuck under it (docs/skins.md): the frame's top edge is held where the still's is, and the
        soles never pass the feet line."""
        if entry.get("align") != "air" or not frame.getbbox():
            return 0
        dy = self.still(version).getbbox()[1] - frame.getbbox()[1]
        # The lowest pixel stands for her soles. On a take that says `below_feet`, a cut that ends with
        # the blade under her, it is the blade: only the cell's edge stops that, or her body would
        # be pushed up by as much as the blade passes the feet line.
        floor = self.canvas if self.taken_from(entry).get("below_feet") else int(self.recipe["feet"][1])
        return min(dy, floor - frame.getbbox()[3])

    def taken_from(self, entry: dict) -> dict:
        """The entry of the generation an animation's frames come from."""
        return self.animations[entry["from"]["anim"]] if "from" in entry else entry

    def by_version(self, version: str, source: str, key: str) -> dict:
        """A take's `retouch` or `trail` for this version. Both are in one generation's own pixels, and
        every version that is not based on another has its own generation of the take, so they are
        keyed by the version that generated it, as `specks` is."""
        return self.animations[source].get(key, {}).get(self.source(version), {})

    def used_numbers(self, version: str, anim: str) -> list[int]:
        """The number in its generation of each frame `used` returns."""
        entry = self.animations[anim]
        source = entry["from"]["anim"] if "from" in entry else anim
        use = entry["from"].get("use", "0:") if "from" in entry else entry.get("use", "0:")
        if isinstance(use, dict):
            use = use[self.source(version)] if self.source(version) in use else use["default"]
        paths = frames_of(self.call_dir(version, source))
        return [paths.index(path) for path in pick(paths, use)]

    def trails(self, version: str, out: Path) -> tuple[dict, dict]:
        """The blade trails of the version's attacks (Ben, 2026-12-31: a slash lies where the spear's
        blade goes). A take's `trail` marks the blade, base and tip, on the frame the cut starts from
        and the frame it lands on, in that frame's own pixels, with the point the weapon turns about
        and the way it turns. The trail is drawn from those marks (`blade_trail`), so it starts where
        the blade started and ends on the blade, and is played as an effect of its own that goes with
        the fighter: past the canvas, over the enemies, and no part of the frames. `on` is the frame
        of the take the trail starts on (the landing frame if not given); it must be the frame the
        animation's `hit_frame` shows. The sheets point right, as every effect's does."""
        sheets, starts = {}, {}
        feet = self.recipe["feet"]
        for anim in self.names(version):
            entry = self.animations[anim]
            source = entry["from"]["anim"] if "from" in entry else anim
            spec = self.by_version(version, source, "trail")
            folder = self.call_dir(version, source)
            if not spec or folder is None or not self.used(version, anim):
                continue
            paths, room = frames_of(folder), self.room(anim)

            def on_cell(mark: dict) -> tuple:
                dy = self.lift(version, entry, self.take(version, source, paths, int(mark["frame"])))
                return tuple((x + room, y + dy) for x, y in (mark["base"], mark["tip"]))

            start, end = on_cell(spec["from"]), on_cell(spec["to"])
            lift = end[1][1] - spec["to"]["tip"][1]
            pivot = (spec["pivot"][0] + room, spec["pivot"][1] + lift)
            frames, corner = blade_trail(start, end, pivot, spec.get("turn", "cw"))
            name = f"trail_{anim}"
            row = Image.new("RGBA", (frames[0].width * len(frames), frames[0].height), (0, 0, 0, 0))
            for n, frame in enumerate(frames):
                row.paste(frame, (n * frame.width, 0))
            row.save(out / f"fx_{name}.png")
            sheets[name] = {"sheet": f"fx_{name}.png", "cell": list(frames[0].size), "frames": len(frames),
                            "ticks": int(spec.get("ticks", 2)), "anchor": [feet[0] - corner[0], feet[1] - corner[1]]}
            numbers = self.used_numbers(version, anim)
            on = int(spec.get("on", spec["to"]["frame"]))
            if on not in numbers:
                raise SystemExit(f"{version}/{anim}: its trail starts on frame {on} of {source}, which the animation does not use")
            landed = numbers.index(on)
            timeline = self.timeline(version, anim)
            if timeline and landed not in timeline:
                raise SystemExit(f"{version}/{anim}: its trail starts on frame {on} of {source}, which the move's timing never shows")
            starts[anim] = {"name": name, "from": timeline.index(landed) if timeline else landed, "at": [0, 0], "follow": True}
        return sheets, starts

    def effects(self, version: str, out: Path) -> tuple[dict, dict]:
        """The version's effects for skin.json: the sheets, written into `out` as one row of the chosen
        frames each, and for each animation the effect it starts, on which frame and where."""
        sheets, starts = {}, {}
        feet = self.recipe["feet"]
        chosen_set = self.spec(version).get("effects", {})
        if isinstance(chosen_set, str):  # a set by name, shared by the versions that carry that kind of weapon
            chosen_set = self.recipe["effect_sets"][chosen_set]
        for anim, spec in chosen_set.items():
            cells = self.used(version, anim)
            if not cells:
                continue
            frames = effect_frames(spec["effect"])
            chosen = [frames[n] for n in spec.get("frames", range(len(frames)))]
            name = Path(spec["effect"]).parent.name + "".join(f"_{n}" for n in spec.get("frames", []))
            if name not in sheets:
                row = Image.new("RGBA", (chosen[0].width * len(chosen), chosen[0].height), (0, 0, 0, 0))
                for n, frame in enumerate(chosen):
                    row.paste(frame, (n * frame.width, 0))
                row.save(out / f"fx_{name}.png")
                sheets[name] = {"sheet": f"fx_{name}.png", "cell": list(chosen[0].size), "frames": len(chosen),
                                "ticks": int(spec.get("ticks", 3)), "anchor": [0, chosen[0].height // 2]}
            tips = [tip_of(cell) for cell in cells]
            reached = next(n for n, t in enumerate(tips) if t[0] >= max(t[0] for t in tips) - REACHED)
            timeline = self.timeline(version, anim)
            starts[anim] = {"name": name, "from": timeline.index(reached) if timeline else reached,
                            "at": [tips[reached][0] - int(spec.get("overlap", 0)) - feet[0],
                                   tips[reached][1] + int(spec.get("dy", 0)) - feet[1]]}
        return sheets, starts

    def timeline(self, version: str, anim: str) -> list[int] | None:
        """For an attack whose entry says `hit: "reach"`: the used frame to show on each tick of its move,
        so the first frame at full reach is the one on screen when the hit box first comes out. Spread
        evenly, as the game does without this, a thrust can still be drawn pulled back when it lands.
        None for the even spread."""
        timing = self.move_timing().get(anim)
        cells = self.used(version, anim)
        entry = self.animations[anim]
        if (entry.get("hit") != "reach" and "hit_frame" not in entry) or not timing or not cells:
            return None
        total, hit = timing
        hit = int(entry.get("hit_tick", hit))  # a move whose first box is not the reach's
        if "hit_frame" in entry:  # a pose whose moment is not its furthest reach
            out = min(int(entry["hit_frame"]), len(cells) - 1)
        else:
            reaches = [tip_of(cell)[0] for cell in cells]
            out = next(n for n, r in enumerate(reaches) if r >= max(reaches) - REACHED)
        if out == 0 or hit <= 0 or hit >= total:
            return None
        before = [t * out // hit for t in range(hit)]
        after = [out + t * (len(cells) - out) // (total - hit) for t in range(total - hit)]
        return before + after

    def names(self, version: str = "") -> list[str]:
        """The animations the game can ask for; for a version, less the ones it is `without`."""
        without = self.spec(version).get("without", []) if version else []
        unknown = [n for n in without if n not in self.animations]
        if unknown:
            raise SystemExit(f"{version}: without names no animation of the recipe: {', '.join(unknown)}")
        return [n for n in self.animations if not n.startswith("_") and n not in without]

    def bake(self, version: str) -> Path | None:
        sheets, entries, missing = [], {}, []
        stored: dict[bytes, int] = {}  # a cell's pixels -> its number on the sheet: the same cell is stored once
        columns = int(self.recipe.get("columns", COLUMNS))
        for anim in self.names(version):
            cells = self.used(version, anim)
            if not cells:
                missing.append(anim)
                continue
            numbers = []
            for cell in cells:
                key = hashlib.sha256(cell.tobytes()).digest()
                if key not in stored:
                    stored[key] = len(sheets)
                    sheets.append(cell)
                numbers.append(stored[key])
            entry = self.animations[anim]
            entries[anim] = {"frames": numbers, "ticks": int(entry.get("ticks", 4)), "loop": bool(entry.get("loop", False))}
            timeline = self.timeline(version, anim)
            if timeline:  # one entry a tick of the move: the game spreads them over the move, so each lands on its tick
                entries[anim].update(frames=[numbers[n] for n in timeline], ticks=1)
        if not sheets:
            print(f"  {version}: nothing generated yet")
            return None
        width, height = sheets[0].size
        rows = (len(sheets) + columns - 1) // columns
        sheet = Image.new("RGBA", (width * columns, height * rows), (0, 0, 0, 0))
        for i, cell in enumerate(sheets):
            sheet.paste(cell, ((i % columns) * width, (i // columns) * height))
        # A version's own `out` wins over the recipe's: an approved version bakes into the game's
        # assets while the others stay in the working folder. A version based on it does not follow.
        own = self.recipe["versions"][version].get("out")
        out = ROOT / (own or self.recipe.get("out", f"assets/sprites/{self.name}")) / version
        out.mkdir(parents=True, exist_ok=True)
        sheet.save(out / "sheet.png")
        for stale in out.glob("fx_*.png"):
            stale.unlink()
        effect_sheets, starts = self.effects(version, out)
        trail_sheets, trail_starts = self.trails(version, out)
        effect_sheets.update(trail_sheets)
        starts.update(trail_starts)  # an attack with a blade trail plays it, and no effect of its weapon's set
        for anim, start in starts.items():
            entries[anim]["effect"] = start
        data = {"sheet": "sheet.png", "cell": [width, height], "feet": self.recipe["feet"], "columns": columns,
                "faces": self.recipe.get("faces", "right"), "animations": entries}
        if effect_sheets:
            data["effects"] = effect_sheets
        (out / "skin.json").write_text(json.dumps(data, indent=2) + "\n")
        note = f", missing: {', '.join(missing)}" if missing else ""
        if max(sheet.size) > SAFE_SIDE:
            note += f"; the sheet is {sheet.width} by {sheet.height}, past {SAFE_SIDE} a side: raise `columns` or drop frames"
        print(f"  {version}: {len(sheets)} frames in {len(entries)} animations, cell {width}x{height}, "
              f"sheet {sheet.width}x{sheet.height}{note}")
        return out

    def move_animations(self) -> dict[str, list[tuple[str, int]]]:
        """animation name -> the moves that play it and their lengths in ticks, from the move files."""
        found: dict[str, list[tuple[str, int]]] = {}
        for folder in self.recipe.get("moves", []):
            for path in sorted((ROOT / folder).glob("*.tres")):
                text = path.read_text()
                anim = re.search(r'^animation = &"([^"]+)"', text, re.M)
                total = re.search(r"^total_frames = (\d+)", text, re.M)
                name = own_name(path, text)
                if name in self.animations:
                    # an animation named like the move's id is that move's own: the move plays it,
                    # not the one it names
                    found.setdefault(name, []).append((path.stem, int(total.group(1)) if total else 0))
                elif anim:
                    found.setdefault(anim.group(1), []).append((path.stem, int(total.group(1)) if total else 0))
        return found

    def move_timing(self) -> dict[str, tuple[int, int]]:
        """animation name -> its move's length and the first tick a hit box is out (for a move with no
        box that throws something, the tick the projectile leaves). When several moves play one
        animation, the move named like the animation counts, else the first in the folder's order; an
        animation named like a move's id is timed against that move, whatever animation the move
        names, and that move no longer counts for the animation it names, which it does not play."""
        found: dict[str, tuple[int, int]] = {}
        own: dict[str, tuple[int, int]] = {}
        for folder in self.recipe.get("moves", []):
            for path in sorted((ROOT / folder).glob("*.tres")):
                text = path.read_text()
                anim = re.search(r'^animation = &"([^"]+)"', text, re.M)
                total = re.search(r"^total_frames = (\d+)", text, re.M)
                boxes = [int(re.search(r"^first_frame = (\d+)", block, re.M).group(1))
                         for block in text.split("[sub_resource")[1:] if "rect = Rect2" in block and "first_frame" in block]
                # A move that throws and has no box of its own is timed by the tick its projectile leaves:
                # the frame at full reach is the release.
                throw = re.search(r"^projectile_frame = (\d+)", text, re.M)
                if not boxes and throw:
                    boxes = [int(throw.group(1))]
                name = own_name(path, text)
                if name in self.animations:
                    if total and boxes:
                        own[name] = (int(total.group(1)), min(boxes))
                elif anim and total and boxes and (anim.group(1) not in found or path.stem == anim.group(1)):
                    found[anim.group(1)] = (int(total.group(1)), min(boxes))
        return {**found, **own}


STATES = ["idle", "walk", "crouch", "jump", "land", "block", "dodge", "hurt", "launched", "knockdown", "getup"]


def plan(skin: Skin, versions: list[str]) -> None:
    moves = skin.move_animations()
    asked = STATES + sorted(moves)
    lacking = [a for a in asked if a not in skin.animations]
    print(f"{skin.name}: the game asks for {len(asked)} animations; the recipe has {len(skin.names())}"
          + (f"; MISSING from the recipe: {', '.join(lacking)}" if lacking else ""))
    for anim, users in sorted(moves.items()):
        print(f"  {anim:<10} played by " + ", ".join(f"{m} ({t} ticks)" for m, t in users))
    calls, waiting = skin.pending(versions)
    print(f"{len(calls)} generation(s) to make, estimate {sum(c['estimate'] for c in calls)}"
          + (f"; {len(waiting)} wait on a frame an earlier one makes" if waiting else ""))


def build(skin: Skin, versions: list[str]) -> int:
    job, code, calls = JOBS / f"{skin.concept}.json", 0, []
    for _ in range(4):  # an animation may start from a frame the pass before made
        calls, waiting = skin.pending(versions)
        if not calls:
            break
        previous = json.loads(job.read_text())["calls"] if job.exists() else []
        known = {c["id"] for c in calls}
        job.write_text(json.dumps({"concept": skin.concept,
                                   "note": f"Written by tools/art/skin.py from art/skins/{skin.name}.json: one call per animation and version; an id carries the hash of its inputs.",
                                   "calls": [c for c in previous if c["id"] not in known] + calls}, indent=4))
        code = gen.main(["run", str(job)])
        if code:  # what failed is posted again on the next build; what exists is still baked
            print("  some calls failed; run build again for those", file=sys.stderr)
            break
    for version in versions:
        skin.bake(version)
    return code if calls else 0


def bucket(pixel: tuple) -> tuple:
    return (pixel[0] >> 4, pixel[1] >> 4, pixel[2] >> 4)


def opaque(image: Image.Image) -> list[tuple]:
    data = image.tobytes()
    return [(data[i], data[i + 1], data[i + 2]) for i in range(0, len(data), 4) if data[i + 3] > 0]


OFF_PALETTE = 0.015  # the share of a frame's pixels in colours the still has nothing near
GROWN = 1.2  # a frame this many times the still's area
FEET_DRIFT = 3  # pixels the lowest row may leave the feet line on a ground animation
GROUNDED = ("idle", "crouch", "block", "hurt", "light", "light_2", "heavy", "fireball")


def check(skin: Skin, versions: list[str]) -> int:
    faults = 0
    for version in versions:
        still = opaque(skin.still(version))
        palette, area = {bucket(p) for p in still}, len(still)
        known: dict[tuple, bool] = {}
        for anim in skin.names(version):
            cells = skin.used(version, anim)
            if not cells:
                print(f"  {version:<14} {anim:<10} NOT GENERATED")
                faults += 1
                continue
            notes = []
            for n, cell in enumerate(cells):
                pixels = opaque(cell)
                off = 0
                for p in pixels:
                    b = bucket(p)
                    if b not in known:
                        known[b] = any((b[0] + x, b[1] + y, b[2] + z) in palette for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1))
                    off += not known[b]
                if pixels and off / len(pixels) >= OFF_PALETTE:
                    notes.append(f"frame {n}: {off / len(pixels):.1%} in colours the still lacks (an effect drawn in?)")
                if len(pixels) >= GROWN * area:
                    notes.append(f"frame {n}: {len(pixels) / area:.2f}x the still's area (a smear or an arc?)")
                if anim in GROUNDED and cell.getbbox() and abs(cell.getbbox()[3] - int(skin.recipe["feet"][1])) > FEET_DRIFT:
                    notes.append(f"frame {n}: lowest row {cell.getbbox()[3]}, the feet line is {skin.recipe['feet'][1]}")
            for note in notes:
                print(f"  {version:<14} {anim:<10} {note}")
            faults += len(notes)
    print(f"{faults} fault(s) measured" if faults else "nothing measured against the rules; the review page is for the rest")
    return 1 if faults else 0


def gif_of(cells: list[Image.Image], ms: int | list[int], feet: list[int]) -> str:
    frames = []
    for cell in cells:
        base = Image.new("RGBA", cell.size, GROUND)
        for x in range(cell.width):  # the feet line, to judge sliding and sinking
            base.putpixel((x, min(feet[1], cell.height - 1)), (120, 110, 98, 255))
        base.alpha_composite(cell)
        frames.append(base.convert("P", palette=Image.Palette.ADAPTIVE, colors=255))
    data = io.BytesIO()
    frames[0].save(data, format="GIF", save_all=True, append_images=frames[1:], duration=[max(m, 20) for m in ms] if isinstance(ms, list) else max(ms, 20), loop=0, disposal=1)
    return "data:image/gif;base64," + base64.b64encode(data.getvalue()).decode()


def review(skin: Skin, versions: list[str]) -> None:
    moves = skin.move_animations()
    rows = []
    for anim in skin.names():
        entry = skin.animations[anim]
        cards = []
        for version in versions:
            if anim not in skin.names(version):
                cards.append("<td class='none'>not in this version</td>")
                continue
            cells = skin.used(version, anim)
            if not cells:
                cards.append("<td class='none'>not generated</td>")
                continue
            timeline = skin.timeline(version, anim)
            if timeline:  # a retimed attack: each run of ticks on one frame, at the game's speed
                runs = [[n, 0] for i, n in enumerate(timeline) if i == 0 or n != timeline[i - 1]]
                for n in timeline:
                    next(r for r in runs if r[0] == n)[1] += 1
                cells, ms = [cells[n] for n, _ in runs], [round(t * 1000 / 60) for _, t in runs]
            elif anim in moves:  # an attack's frames are spread over the move's length
                ms = round(moves[anim][0][1] * 1000 / 60 / len(cells))
            else:
                ms = round(int(entry.get("ticks", 4)) * 1000 / 60)
            cards.append(f"<td><img src='{gif_of(cells, ms, skin.recipe['feet'])}' width='{cells[0].width}' height='{cells[0].height}' "
                         f"alt='{html.escape(version)} {html.escape(anim)}'><div class='meta'>{len(cells)} frames</div></td>")
        source = skin.animations[entry["from"]["anim"]] if "from" in entry else entry
        motion = source["motion"]
        motion = " / ".join(f"{k}: {v}" for k, v in motion.items()) if isinstance(motion, dict) else motion
        rows.append(f"<tr><th>{html.escape(anim)}<details><summary>motion</summary>{html.escape(motion)}</details></th>{''.join(cards)}</tr>")
    head = "".join(f"<th>{html.escape(v)}</th>" for v in versions)
    page = f"""<!doctype html><html><head><meta charset="utf-8"><title>{html.escape(skin.name)} skins</title>
<meta name="claude:search" content="A review page of a game character's generated sprite animations. Each row is one animation (idle, walk, attacks, hit reactions) and each column one version of the character, shown as a looping pixel-art GIF at the game's speed. A contact sheet for picking which animations to keep or regenerate.">
<meta name="viewport" content="width=device-width, initial-scale=1"><style>
body {{ margin: 0; padding: 24px; background: #2a242c; color: #ebe1cd; font: 15px/1.4 system-ui, sans-serif; }}
h1 {{ font-size: 22px; margin: 0 0 4px; }} table {{ border-collapse: collapse; }}
th, td {{ padding: 8px; vertical-align: top; text-align: left; border-bottom: 1px solid #4a424c; }}
th {{ position: sticky; left: 0; background: #2a242c; min-width: 110px; max-width: 220px; }} thead th {{ top: 0; z-index: 2; }}
img {{ display: block; image-rendering: pixelated; }} .meta, details {{ font-size: 12px; color: #c9bfae; font-weight: normal; }}
.none {{ color: #8a8072; font-size: 13px; }} .wrap {{ overflow-x: auto; }}
</style></head><body><h1>{html.escape(skin.name)}: the baked skins</h1>
<div class="meta">Each animation as the game plays it: the used frames on the cell, at the game's speed (an attack over its move's length), on the stage's ground with the feet line. Every one is proposed; the person picks or asks for a reroll by name.</div>
<div class="wrap"><table><thead><tr><th>animation</th>{head}</tr></thead><tbody>{''.join(rows)}</tbody></table></div></body></html>"""
    out = ROOT / "reports" / f"skin_{skin.name}.html"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(page)
    print(f"{out.relative_to(ROOT)}: {len(skin.names())} animations x {len(versions)} version(s), {out.stat().st_size // 1024} KB")


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[0] not in ("plan", "build", "bake", "review", "check"):
        print(__doc__.strip())
        return 2
    skin = Skin(Path(argv[1]))
    versions = skin.versions(argv[2:])
    if argv[0] == "plan":
        plan(skin, versions)
    elif argv[0] == "build":
        return build(skin, versions)
    elif argv[0] == "bake":
        for version in versions:
            skin.bake(version)
    elif argv[0] == "check":
        return check(skin, versions)
    else:
        review(skin, versions)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
