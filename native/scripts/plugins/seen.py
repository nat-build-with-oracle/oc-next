# How things stand in a picture of `desk plugin try … --shot`, read out of its colours (dark, two dots for a point): for plugins/parts.sh. Needs Pillow; without it, it says so.
import sys
try: from PIL import Image
except ImportError: print("no Pillow"); sys.exit()

folder = sys.argv[1]
teal, red, white = (0x5C, 0xC3, 0xCE), (0xFF, 0x56, 0x67), (0xF5, 0xF5, 0xF5)
def near(p, q): return all(abs(a - b) < 14 for a, b in zip(p[:3], q))
def picture(name):
    i = Image.open(f"{folder}/{name}.png").convert("RGB")
    return i.load(), i.size
def where(name, colour):
    "left, top, right, bottom of everything in that colour, in points; and how high the picture is"
    p, (w, h) = picture(name)
    all = [(x, y) for y in range(h) for x in range(w) if near(p[x, y], colour)]
    return min(x for x, _ in all) / 2, min(y for _, y in all) / 2, (max(x for x, _ in all) + 1) / 2, (max(y for _, y in all) + 1) / 2, h / 2

for c in "one", "thirty", "spike", "zeros":
    _, top, _, foot, _ = where("chart-" + c, teal)
    print("chart", c, round(foot - top))
strokes, rows = where("strokes", teal), where("strokes", red)
print("strokes", round(strokes[3] - strokes[1]), "in line" if abs(strokes[0] - rows[0]) < 4 and strokes[3] < rows[1] else f"{strokes} {rows}")
print("foot", "free" if rows[4] - 20 - rows[3] > 28 else rows)
p, (w, h) = picture("halves")
button = next(y for y in range(h) if sum(near(p[x, y], white) for x in range(60, 260)) > 150)
print("button", "under its row" if button < h / 2 else "at the foot")
