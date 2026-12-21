#!/usr/bin/env python3
"""An interactive review page of a stage's candidates: every piece switchable on the 1080p stage.

    tools/art/stage_review.py <spec.json> [--out reports/<name>.html]

The page draws one screen as the game frames it (the geometry of tools/art/stage_mock.py) and lets
the user pick one option per group, slide the camera along the stage with each layer at its own
speed, and hide the fighters. It stands alone: every image is embedded.

A spec: {"title", "stage_width", "groups": [{"name", "kind", "options": [...]}, ...], "defaults": {...}}.
Kinds and their options (every option has "label" and may have "note", the measured faults):
  far     {"file", "scale", "horizon_row", "horizon_y", "speed", "smoke_at": [[x, y], ...]}   drawn once, never repeated;
          the image's row `horizon_row` sits on screen row `horizon_y`, and its last row is stretched down to the floor
  smoke   {"sheet", "cell": [w, h], "frames", "fps", "columns", "scale"}   played at each of the far option's smoke_at
          points (image pixels of the far image, the column's bottom centre)
  layer   {"file", "scale", "bottom", "speed", "gap"}   repeated sideways, `gap` pixels between copies
  floor   {"file"}   repeated from the horizon down
  ruts    {"file"}   repeated, centred on each lane
An option {"label": "none"} with no file draws nothing. Nothing is judged here.
"""

import base64
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import stage_mock  # noqa: E402

ROOT = HERE.parent.parent

PAGE = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>__TITLE__</title>
<style>
  body { margin: 0; background: #1b191f; color: #e9dfc8; font: 14px/1.4 system-ui, sans-serif; }
  header { padding: 10px 14px 4px; }
  h1 { font-size: 17px; margin: 0 0 2px; }
  p.sub { margin: 0; color: #a79f8f; }
  canvas { display: block; width: 100%; height: auto; image-rendering: pixelated; background: #000; }
  .groups { display: grid; grid-template-columns: repeat(auto-fit, minmax(330px, 1fr)); gap: 8px 18px; padding: 10px 14px; }
  .group h2 { font-size: 13px; margin: 0 0 4px; color: #cfc3a6; text-transform: uppercase; letter-spacing: .04em; }
  button { font: inherit; color: #e9dfc8; background: #2e2a35; border: 1px solid #4a4454; border-radius: 4px; padding: 3px 9px; margin: 0 4px 4px 0; cursor: pointer; }
  button.on { background: #c9a14a; border-color: #c9a14a; color: #1b191f; font-weight: 600; }
  .note { color: #a79f8f; font-size: 12.5px; min-height: 2.6em; }
  .bar { display: flex; gap: 16px; align-items: center; padding: 6px 14px; flex-wrap: wrap; }
  input[type=range] { flex: 1; min-width: 240px; }
  .pick { padding: 4px 14px 14px; color: #cfc3a6; font-family: ui-monospace, monospace; font-size: 12.5px; }
</style></head><body>
<header><h1>__TITLE__</h1><p class="sub">__SUB__</p></header>
<canvas id="c" width="1920" height="1080"></canvas>
<div class="bar"><label>Camera along the stage</label><input id="cam" type="range" min="0" max="__CAMMAX__" value="0">
  <label><input id="fighters" type="checkbox" checked> fighters</label>
  <label><input id="lines" type="checkbox"> lane lines</label>
  <label><input id="true" type="checkbox"> true size (scroll the page)</label></div>
<div class="groups" id="groups"></div>
<div class="pick" id="pick"></div>
<script>
const SPEC = __SPEC__;
const IMG = __IMAGES__;
const LANES = [900, 950, 1000], SCALES = [0.8, 1.0, 1.2], HORIZON = 780;
const CROWD = __CROWD__;
const ctx = document.getElementById('c').getContext('2d');
ctx.imageSmoothingEnabled = false;
const images = {};
const chosen = Object.assign({}, SPEC.defaults || {});
let loaded = 0;
const names = Object.keys(IMG);
names.forEach(n => { const i = new Image(); i.onload = () => { if (++loaded === names.length) start(); }; i.src = IMG[n]; images[n] = i; });
function option(kind) { const g = SPEC.groups.find(g => g.kind === kind || g.name === kind); return g ? g.options[chosen[g.name] || 0] : null; }
function tile(img, x0, y, w, h) { let x = ((x0 % w) + w) % w - w; for (; x < 1920; x += w) ctx.drawImage(img, x, y, w, h); }
function draw(t) {
  const cam = +document.getElementById('cam').value;
  ctx.fillStyle = '#8a93a6'; ctx.fillRect(0, 0, 1920, 1080);
  for (const g of SPEC.groups) {
    const o = g.options[chosen[g.name] || 0];
    if (!o || !o.file && !o.sheet) continue;
    if (g.kind === 'far') {
      const im = images[o.file], s = o.scale || 1, x = Math.round(-cam * (o.speed || 0)), top = o.horizon_y - o.horizon_row * s;
      ctx.drawImage(im, x, top, im.width * s, im.height * s);
      const bottom = top + im.height * s;
      if (bottom < HORIZON) ctx.drawImage(im, 0, im.height - 1, im.width, 1, x, bottom, im.width * s, HORIZON - bottom);
      const sm = option('smoke');
      if (sm && sm.sheet && o.smoke_at) {
        const sheet = images[sm.sheet], f = Math.floor(t / 1000 * sm.fps) % sm.frames, cw = sm.cell[0], ch = sm.cell[1], ss = sm.scale || s;
        o.smoke_at.forEach((p, k) => {
          const ff = (f + k * 5) % sm.frames;
          ctx.drawImage(sheet, (ff % sm.columns) * cw, Math.floor(ff / sm.columns) * ch, cw, ch,
            Math.round(x + p[0] * s - cw * ss / 2), Math.round(top + p[1] * s - ch * ss), cw * ss, ch * ss);
        });
      }
    } else if (g.kind === 'layer') {
      const im = images[o.file], s = o.scale || 1, w = im.width * s + (o.gap || 0);
      let x = ((Math.round(-cam * (o.speed || 0)) % w) + w) % w - w;
      for (; x < 1920; x += w) ctx.drawImage(im, x, o.bottom - im.height * s, im.width * s, im.height * s);
    } else if (g.kind === 'floor') {
      const im = images[o.file]; tile(im, -cam, HORIZON, im.width, im.height);
    } else if (g.kind === 'ruts') {
      const im = images[o.file]; LANES.forEach(y => tile(im, -cam, y - Math.round(im.height / 2), im.width, im.height));
    }
  }
  if (document.getElementById('lines').checked) { ctx.fillStyle = 'rgba(255,255,255,.55)'; LANES.forEach(y => ctx.fillRect(0, y - 1, 1920, 2)); }
  if (document.getElementById('fighters').checked) {
    for (let lane = 0; lane < 3; lane++) for (const c of CROWD) {
      if (c.lane !== lane) continue;
      const im = images[c.file], s = SCALES[lane], w = c.cell[2] * s, h = c.cell[3] * s;
      ctx.save();
      if (c.left) { ctx.translate(Math.round(c.x + c.feet[0] * s), Math.round(LANES[lane] - c.feet[1] * s)); ctx.scale(-1, 1); }
      else ctx.translate(Math.round(c.x - c.feet[0] * s), Math.round(LANES[lane] - c.feet[1] * s));
      ctx.drawImage(im, c.cell[0], c.cell[1], c.cell[2], c.cell[3], 0, 0, w, h);
      ctx.restore();
    }
  }
  requestAnimationFrame(draw);
}
function start() {
  const box = document.getElementById('groups');
  SPEC.groups.forEach(g => {
    const d = document.createElement('div'); d.className = 'group';
    d.innerHTML = '<h2>' + g.name + '</h2>';
    const note = document.createElement('div'); note.className = 'note';
    g.options.forEach((o, k) => {
      const b = document.createElement('button'); b.textContent = o.label;
      b.onclick = () => { chosen[g.name] = k; refresh(); };
      d.appendChild(b); o._b = b;
    });
    d.appendChild(note); g._note = note; box.appendChild(d);
  });
  document.getElementById('true').onchange = e => { document.getElementById('c').style.width = e.target.checked ? '1920px' : '100%'; };
  refresh(); requestAnimationFrame(draw);
}
function refresh() {
  SPEC.groups.forEach(g => { g.options.forEach((o, k) => o._b.classList.toggle('on', k === (chosen[g.name] || 0))); g._note.textContent = g.options[chosen[g.name] || 0].note || ''; });
  document.getElementById('pick').textContent = 'Showing: ' + SPEC.groups.map(g => g.name + ' = ' + g.options[chosen[g.name] || 0].label).join('  |  ');
}
</script></body></html>
"""


def data_uri(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__.strip())
        return 2
    spec_path = Path(argv[0])
    spec = json.loads(spec_path.read_text())
    out = Path(argv[argv.index("--out") + 1]) if "--out" in argv else spec_path.with_suffix(".html")
    files = {}
    for group in spec["groups"]:
        for option in group["options"]:
            for key in ("file", "sheet"):
                if option.get(key):
                    files[option[key]] = data_uri(ROOT / option[key])
    crowd = []
    for who, x, lane, left in stage_mock.CROWD:
        files[who["file"]] = data_uri(ROOT / who["file"])
        cell = who["cell"]
        crowd.append({"file": who["file"], "cell": [cell[0], cell[1], cell[2] - cell[0], cell[3] - cell[1]],
                      "feet": list(who["feet"]), "x": x, "lane": lane, "left": left})
    page = (PAGE.replace("__TITLE__", spec.get("title", "Stage review"))
            .replace("__SUB__", spec.get("subtitle", ""))
            .replace("__CAMMAX__", str(spec.get("stage_width", 5760) - 1920))
            .replace("__SPEC__", json.dumps(spec))
            .replace("__IMAGES__", json.dumps(files))
            .replace("__CROWD__", json.dumps(crowd)))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(page)
    print(f"{out} ({len(page) // 1024} KB, {len(files)} images)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
