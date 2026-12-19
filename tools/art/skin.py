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

The bake lays every used frame on one cell (the canvas plus the largest room) with the feet on the
recipe's feet point, as docs/skins.md asks, and writes the skin.json FighterSkin loads.
"""

import base64
import hashlib
import html
import io
import json
import re
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import gen  # noqa: E402

ROOT = HERE.parent.parent
RAW = ROOT / "art" / "raw"
WORK = ROOT / "art" / "work"
JOBS = ROOT / "art" / "jobs"
COLUMNS = 8
GROUND = (78, 70, 62, 255)


def text_for(value, weapon: str) -> str:
    return (value[weapon] if isinstance(value, dict) else value).replace("{weapon}", weapon)


def frames_of(call_dir: Path) -> list[Path]:
    return sorted(call_dir.glob("[0-9][0-9].png"))


def pick(frames: list, use: str) -> list:
    """`use` is a Python slice over the returned frames, whose first is the input frame: "1:", "-1:", "2:8".
    Two words pick by what the frames show, since a knock-back leaves the ground on a different frame
    in every take: "air" is the frames from the body leaving its stance until it lies flat, "down" the
    last two lying frames."""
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

    def still(self, version: str) -> Image.Image:
        """A version's still on the canvas. An edit can come back with the figure moved; `shift` in the
        recipe puts its feet back on the feet point, so every version shares one."""
        spec = self.recipe["versions"][version]
        image = Image.open(ROOT / spec["still"]).convert("RGBA")
        dx, dy = spec.get("shift", [0, 0])
        if dx or dy:
            moved = Image.new("RGBA", image.size, (0, 0, 0, 0))
            moved.paste(image, (dx, dy))
            image = moved
        return image

    def generated(self) -> list[str]:
        """The entries that are generations (not taken from another), dependencies first."""
        names = [n for n, a in self.animations.items() if "from" not in a]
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
        spec, entry = self.recipe["versions"][version], self.animations[anim]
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
            "description": text_for(entry["motion"], weapon),
            "frame_count": int(entry["frames"]),
            "no_background": True,
            "direction": self.recipe.get("direction", "east"),
            "view": self.recipe.get("view", "side"),
            "subject_description": spec["subject"],
            "initial_pose": text_for(entry.get("pose", self.recipe["stance"]), weapon),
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
            for anim in self.generated():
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
        folder = self.call_dir(version, source)
        if folder is None:
            return None
        room, width = self.room(anim), self.canvas + max(self.room(a) for a in self.animations)
        feet_y = int(self.recipe["feet"][1])
        cells = []
        for path in pick(frames_of(folder), use):
            frame = Image.open(path).convert("RGBA")
            dy = 0
            if entry.get("align") == "air" and frame.getbbox():
                # In the air the body keeps its place and the legs tuck under it (docs/skins.md): the
                # frame's top edge is held where the still's is, and the soles never pass the feet line.
                dy = self.still(version).getbbox()[1] - frame.getbbox()[1]
                dy = min(dy, feet_y - frame.getbbox()[3])
            cell = Image.new("RGBA", (width, self.canvas), (0, 0, 0, 0))
            cell.paste(frame, (room, dy))
            cells.append(cell)
        return cells

    def names(self) -> list[str]:
        return [n for n in self.animations if not n.startswith("_")]

    def bake(self, version: str) -> Path | None:
        sheets, entries, number, missing = [], {}, 0, []
        for anim in self.names():
            cells = self.used(version, anim)
            if not cells:
                missing.append(anim)
                continue
            entry = self.animations[anim]
            entries[anim] = {"frames": list(range(number, number + len(cells))), "ticks": int(entry.get("ticks", 4)),
                             "loop": bool(entry.get("loop", False))}
            sheets += cells
            number += len(cells)
        if not sheets:
            print(f"  {version}: nothing generated yet")
            return None
        width, height = sheets[0].size
        rows = (len(sheets) + COLUMNS - 1) // COLUMNS
        sheet = Image.new("RGBA", (width * COLUMNS, height * rows), (0, 0, 0, 0))
        for i, cell in enumerate(sheets):
            sheet.paste(cell, ((i % COLUMNS) * width, (i // COLUMNS) * height))
        out = ROOT / self.recipe.get("out", f"assets/sprites/{self.name}") / version
        out.mkdir(parents=True, exist_ok=True)
        sheet.save(out / "sheet.png")
        (out / "skin.json").write_text(json.dumps({
            "sheet": "sheet.png", "cell": [width, height], "feet": self.recipe["feet"], "columns": COLUMNS,
            "faces": self.recipe.get("faces", "right"), "animations": entries}, indent=2) + "\n")
        note = f", missing: {', '.join(missing)}" if missing else ""
        print(f"  {version}: {len(sheets)} frames in {len(entries)} animations, cell {width}x{height}{note}")
        return out

    def move_animations(self) -> dict[str, list[tuple[str, int]]]:
        """animation name -> the moves that play it and their lengths in ticks, from the move files."""
        found: dict[str, list[tuple[str, int]]] = {}
        for folder in self.recipe.get("moves", []):
            for path in sorted((ROOT / folder).glob("*.tres")):
                text = path.read_text()
                anim = re.search(r'^animation = &"([^"]+)"', text, re.M)
                total = re.search(r"^total_frames = (\d+)", text, re.M)
                if anim:
                    found.setdefault(anim.group(1), []).append((path.stem, int(total.group(1)) if total else 0))
        return found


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
        for anim in skin.names():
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


def gif_of(cells: list[Image.Image], ms: int, feet: list[int]) -> str:
    frames = []
    for cell in cells:
        base = Image.new("RGBA", cell.size, GROUND)
        for x in range(cell.width):  # the feet line, to judge sliding and sinking
            base.putpixel((x, min(feet[1], cell.height - 1)), (120, 110, 98, 255))
        base.alpha_composite(cell)
        frames.append(base.convert("P", palette=Image.Palette.ADAPTIVE, colors=255))
    data = io.BytesIO()
    frames[0].save(data, format="GIF", save_all=True, append_images=frames[1:], duration=max(ms, 20), loop=0, disposal=1)
    return "data:image/gif;base64," + base64.b64encode(data.getvalue()).decode()


def review(skin: Skin, versions: list[str]) -> None:
    moves = skin.move_animations()
    rows = []
    for anim in skin.names():
        entry = skin.animations[anim]
        cards = []
        for version in versions:
            cells = skin.used(version, anim)
            if not cells:
                cards.append("<td class='none'>not generated</td>")
                continue
            if anim in moves:  # an attack's frames are spread over the move's length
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
