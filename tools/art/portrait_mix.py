#!/usr/bin/env python3
"""Sets the head of one generated portrait on the armour of another (issue #175).

    tools/art/portrait_mix.py 5 -17 143 116 142 art/work/portraits/jeanne_e_raised.png

Jeanne's portrait: Ben liked the face of one candidate (jeanne_a_edit) and the armour of the
other (jeanne_b_styled), and the generator edits one picture at a time. This cuts A's head out
and sets it on B's shoulders, pixel for pixel; the result was then given to the generator once
more to repair the neck (art/jobs/portraits.json, jeanne_f_e_neck_repaired), and that is the
portrait in assets/ui/portraits/. Arguments: the head's shift in x and y, the row A's head
ends at, the row above which B is all head, the row down to which B's skin and hair are
removed by colour, and the file to write.
"""
import colorsys, sys
from PIL import Image
A = Image.open("art/raw/portraits/jeanne_a_edit/00.png").convert("RGBA")
B = Image.open("art/raw/portraits/jeanne_b_styled/00.png").convert("RGBA")
DX, DY = int(sys.argv[1]), int(sys.argv[2])
A_NECK = int(sys.argv[3])       # A's rows above this are her head
B_CLEAR = int(sys.argv[4])      # B's rows above this are all head: removed
B_BAND = int(sys.argv[5])       # down to here, B's skin and hair are removed by colour

def warm(p):  # skin or hair: orange hues, not the gold trim's yellow nor steel
    r, g, b, a = p
    if a == 0: return False
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    return (h < 0.085 or h > 0.95) and s > 0.22 and v > 0.2

out = B.copy(); px = out.load()
for y in range(256):
    for x in range(256):
        if y < B_CLEAR or (y < B_BAND and warm(px[x, y])):
            px[x, y] = (0, 0, 0, 0)
# What colour alone leaves of B's head: specks of her hair's outline left of the collar, and a
# brown lock at the right pauldron's inner edge.
for y in range(112, 124):
    for x in range(96, 108 if y < 119 else 103):
        px[x, y] = (0, 0, 0, 0)
for y in range(128, 134):
    for x in range(162, 172):
        r, g, b, a = px[x, y]
        if a and colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)[0] < 0.12 and max(r, g, b) > 90:
            px[x, y] = (0, 0, 0, 0)
head = Image.new("RGBA", (256, 256), (0, 0, 0, 0)); hp = head.load(); ap = A.load()
for y in range(A_NECK):
    for x in range(256):
        if ap[x, y][3] and 0 <= x + DX < 256 and 0 <= y + DY < 256:
            hp[x + DX, y + DY] = ap[x, y]
body = out
# Under both: the neck, in the shadow under her chin, where A's short neck stops above B's collar.
neck = Image.new("RGBA", (256, 256), (0, 0, 0, 0)); np_ = neck.load()
shade = ap[150, 141]
dark = (58, 22, 24, 255)          # her hair's shadow, where it falls behind the collar's left side
for y in range(118, 142):
    for x in range(112, 176):
        np_[x, y] = shade if x >= 128 else dark
final = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
final.alpha_composite(neck)
final.alpha_composite(body)       # the armour,
final.alpha_composite(head)       # and her head over it, hiding what was left of B's jaw line
final.save(sys.argv[6])
print(sys.argv[6])
