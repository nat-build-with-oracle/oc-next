# /// script
# dependencies=["pillow","numpy","opencv-python-headless"]
# ///
"""The frames of the kitten that walks (docs/plan-mascot.md): its picture is taken apart into legs, arm, tail and body, and each is turned on its joint, picture by picture.
   uv run native/icons/art/kitten-frames.py FOLDER-WITH-walk.png-AND-walk-scarf.png OUT"""
import math, sys, os
import cv2, numpy as np
from PIL import Image
K, O = sys.argv[1], sys.argv[2]
Z = 2                                # worked on at twice the size
W, H = 320, 410
def read(n):
    i = Image.open(f'{K}/{n}.png').convert('RGBA'); c = Image.new('RGBA', (W, H)); c.alpha_composite(i, ((W - i.width) // 2, H - i.height - 2))
    a = np.asarray(c.resize((W * Z, H * Z), Image.LANCZOS)).astype(np.float32) / 255
    r, g, b = a[..., 0], a[..., 1], a[..., 2]          # the rest of the key colour
    if 'scarf' not in n:
        m = (b - g > .03) & (r - g > .047); l = r * .3 + g * .59 + b * .11
        a[m, 0], a[m, 1], a[m, 2] = l[m] * .98, l[m], l[m] * 1.08
    a[..., :3] *= a[..., 3:]; return a
base, scarf = read('walk'), read('walk-scarf')
dx, dy = (W - 294) // 2 * 2, (H - 397 - 2) * 2         # where the picture lies on the sheet
P = lambda *p: np.array([(x + dx, y + dy) for x, y in p], np.int32)
def mask(poly, soft):
    m = np.zeros((H * Z, W * Z), np.uint8); cv2.fillPoly(m, [poly], 255); return cv2.GaussianBlur(m, (0, 0), soft).astype(np.float32) / 255
def cut(m): return base * m[..., None]
# (in points of the picture at twice its size)
near = mask(P((135, 560), (235, 545), (268, 640), (246, 696), (160, 735), (165, 800), (40, 800), (30, 690), (90, 610)), 10)
far = mask(P((262, 640), (388, 615), (415, 690), (480, 690), (480, 800), (330, 800), (245, 700)), 4)
arm = mask(P((300, 505), (360, 478), (440, 545), (560, 575), (560, 690), (440, 690), (330, 615), (296, 560)), 9)
tail = mask(P((-26, 250), (200, 250), (190, 470), (152, 528), (122, 600), (100, 600), (30, 540)), 2)
# the body: without them, and filled where they were
b = base.copy(); a = b[..., 3].copy()
gone = np.clip(np.maximum.reduce([near, far, arm]), 0, 1)
body = np.zeros((H * Z, W * Z), np.uint8)
cv2.fillPoly(body, [P((300, 400), (470, 440), (462, 540), (425, 600), (396, 640), (340, 672), (270, 690), (205, 690), (146, 672), (106, 616), (118, 545), (150, 510), (215, 472))], 255)
body = cv2.GaussianBlur(body, (0, 0), 6).astype(np.float32) / 255; body = np.clip((body - .35) / .3, 0, 1)
rgb = np.where(a[..., None] > .02, b[..., :3] / np.maximum(a[..., None], .02), 0)
hole = ((gone > .04) | (a < .9)).astype(np.uint8) * 255
fill = cv2.inpaint((np.clip(rgb, 0, 1) * 255).astype(np.uint8), hole, 9, cv2.INPAINT_TELEA).astype(np.float32) / 255
fill = cv2.GaussianBlur(fill, (0, 0), 7)
# a little darker below, as the picture has it, and with the grain of its fur
yy = np.mgrid[0:H * Z, 0:W * Z][0].astype(np.float32)
fur = np.array([.90, .73, .53], np.float32) * (1.0 - .30 * np.clip((yy - dy - 560) / 140, 0, 1))[..., None]
rng = np.random.default_rng(3); grain = cv2.GaussianBlur(rng.normal(0, 1, (H * Z, W * Z)).astype(np.float32), (0, 0), 1.6)
fill = (fill * .35 + fur * .65) * (1 + .10 * grain[..., None])
only = np.clip(1 - np.maximum.reduce([near, far, arm, tail]), 0, 1)
# (what is left of an arm or a leg beside the body is dust)
only[(np.maximum.reduce([near, far, arm]) > .02) & (body < .5)] = 0
kept = base * only[..., None]
def over(d, s): return s + d * (1 - s[..., 3:])
under = np.dstack([fill * body[..., None], body])
trunk = over(under, kept)
def turn(i, pivot, deg, move=(0, 0), size=1.0):
    px, py = pivot[0] + dx, pivot[1] + dy
    m = cv2.getRotationMatrix2D((px, py), -deg, size)
    m[1, 2] += move[1]; m[0, 2] += move[0]
    return cv2.warpAffine(i, m, (W * Z, H * Z), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT)
parts = {n: cut(m) for n, m in dict(near=near, far=far, arm=arm, tail=tail).items()}
def save(i, n):
    al = i[..., 3:]; o = np.dstack([np.where(al > .004, i[..., :3] / np.maximum(al, .004), 0), al]); im = Image.fromarray((np.clip(o, 0, 1) * 255).astype(np.uint8)); im.resize((188, 240), Image.LANCZOS).save(f'{O}/{n}.png', optimize=True)
N = 8
for f in range(N):
    t = 2 * math.pi * f / N
    s = math.cos(t)                  # 1: as in the picture, near leg behind; -1: the other way round
    # how far each leg has come round, and the lift of the one that comes forward
    w = (1 - s) / 2; u = math.sin(t)
    small = 1 - .13 * math.sin(math.pi * w)           # a leg that stands straight is no longer than one that reaches out
    c = np.zeros((H * Z, W * Z, 4), np.float32)
    c = over(c, turn(parts['tail'], (128, 575), 4 * math.sin(t + .8)))
    farleg = turn(parts['far'], (300, 625), 74 * w, (-26 * w, -24 * max(0, -u)), small); farleg[..., :3] *= .86
    c = over(c, farleg)
    c = over(c, trunk)
    c = over(c, turn(parts['near'], (205, 615), -84 * w, (70 * w, -24 * max(0, u)), small))
    c = over(c, turn(parts['arm'], (345, 530), 84 * w, (-14 * w, 0)))
    # the foot that is lowest stands on the ground: so the body goes up and down by itself
    low = np.nonzero(c[int(H * Z * .7):, :, 3].max(1) > .5)[0].max() + int(H * Z * .7)
    def stand(i): return cv2.warpAffine(i, np.float32([[.95, 0, W * Z * .025], [0, .95, (H * Z - 5) - .95 * low]]), (W * Z, H * Z), flags=cv2.INTER_AREA)
    c, sc = stand(c), stand(scarf)
    save(c, f'walk-{f + 1}'); save(sc, f'walk-{f + 1}-scarf')

# ── it waves: the raised arm turns in the shoulder ──
def sheet(n):
    global dx, dy
    w, h = Image.open(f'{K}/{n}.png').size; dx, dy = (W - w) // 2 * 2, (H - h - 2) * 2
    return read(n), read(n + '-scarf')
i, sc = sheet('wave')
m = mask(P((408, 500), (412, 440), (426, 402), (443, 368), (453, 326), (459, 288), (474, 262), (500, 250), (590, 225), (590, 480), (500, 530), (440, 540)), 1.6)
up, rest = i * m[..., None], i * (1 - m)[..., None]
for f in range(8):
    save(over(turn(up, (424, 486), 8.5 * (1 - math.cos(2 * math.pi * f / 8))), rest), f'calls-{f + 1}'); save(sc, f'calls-{f + 1}-scarf')
# ── it works: behind a small computer, a little to the left and to the right as one does who types ──
i, sc = sheet('front')
def computer(glow):
    c = Image.new('RGBA', (W * Z, H * Z)); from PIL import ImageDraw
    d = ImageDraw.Draw(c); x0, y0, x1, y1 = 130, 560, 510, 790
    for k in range(y1 - y0):                            # its lid, lighter above
        v = 214 - int(46 * k / (y1 - y0)); d.line((x0, y0 + k, x1, y0 + k), fill=(v, v + 3, v + 8, 255))
    a = Image.new('L', c.size); ImageDraw.Draw(a).rounded_rectangle((x0, y0, x1, y1), 26, fill=255); c.putalpha(a); d = ImageDraw.Draw(c)
    d.rounded_rectangle((x0 + 1, y0 + 1, x1 - 1, y1 - 1), 26, outline=(238, 241, 245, 255), width=4)
    d.rounded_rectangle((100, 782, 540, 812), 14, fill=(150, 154, 162, 255)); d.rounded_rectangle((100, 782, 540, 792), 6, fill=(205, 209, 216, 255))
    for ox, oy, q in [(320, 690, 22), (290, 655, 10), (308, 642, 11), (332, 642, 11), (350, 655, 10)]: d.ellipse((ox - q, oy - q * .85, ox + q, oy + q * .85), fill=(glow, glow, glow + 5, 255))
    o = np.asarray(c).astype(np.float32) / 255; o[..., :3] *= o[..., 3:]; return o
pc = computer(245)
shade = cv2.GaussianBlur(pc[..., 3], (0, 0), 12) * .28
def sits(x, k): return turn(x, (290, 700), 1.6 * math.sin(k), (3 * math.sin(k), 4 * abs(math.sin(k))))
for f in range(6):
    k = 2 * math.pi * f / 6; c = sits(i, k); c[..., :3] *= (1 - shade)[..., None]
    save(over(c, pc), f'works-{f + 1}'); z = sits(sc, k); save(z * (1 - pc[..., 3:]), f'works-{f + 1}-scarf')
# a pose that stands still is the first picture of its movement
for n in ('calls', 'works'):
    for x in ('', '-scarf'): Image.open(f'{O}/{n}-1{x}.png').save(f'{O}/{n}{x}.png', optimize=True)
# ── it is carried by the scruff of its neck: it hangs from there and swings, legs and paws loose ──
i, sc = sheet('side')
NAPE, PEAK = (226, 408), (134, 330)     # the back of its neck, and where the fingers have the skin, in the picture at twice its size
def fur():                              # the skin that is pulled up
    a = Image.new('L', (W * Z, H * Z))
    from PIL import ImageDraw
    ImageDraw.Draw(a).polygon([(x + dx, y + dy) for x, y in [(252, 372), (196, 352), (150, 318), (128, 312), (116, 328), (128, 350), (158, 392), (180, 450), (182, 520), (240, 480)]], fill=255)
    m = np.clip((cv2.GaussianBlur(np.asarray(a).astype(np.float32) / 255, (0, 0), 6) - .3) / .4, 0, 1)
    g = np.array([.93, .78, .59], np.float32) * (1 + .12 * grain[..., None])
    # folds that run to the fingers
    xx = np.mgrid[0:H * Z, 0:W * Z][1].astype(np.float32); ang = np.arctan2(yy - dy - PEAK[1], xx - dx - PEAK[0]); g = g * (1 - .05 * (1 + np.sin(ang * 15)) / 2 - .16 * (1 - m))[..., None]
    return np.dstack([cv2.GaussianBlur(g, (0, 0), 1.2) * m[..., None], m])
legs_l = mask(P((120, 690), (303, 690), (303, 830), (120, 830)), 9)
legs_r = mask(P((303, 690), (480, 690), (480, 830), (303, 830)), 9)
tl = mask(P((-26, 335), (112, 335), (168, 384), (186, 460), (172, 560), (176, 700), (100, 700), (20, 560)), 2)
rest = np.clip(1 - np.maximum.reduce([legs_l, legs_r, tl]), 0, 1)
skin = fur()
# the hand that has it, a soft white glove: rods with round ends, each a height over the page, lit from the upper left
def hand():
    Y, X = np.mgrid[0:H * Z, 0:W * Z].astype(np.float32); top = np.full((H * Z, W * Z), -1e3, np.float32); ink = np.zeros((H * Z, W * Z, 3), np.float32); glove = (1, 1, 1)
    def rod(pts, r0, r1, z, col, first=False):
        nonlocal top, ink
        n = len(pts) - 1
        for k in range(n):
            (ax, ay), (bx, by) = pts[k], pts[k + 1]
            t = np.clip(((X - ax) * (bx - ax) + (Y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1); r = r0 + (r1 - r0) * (k + t) / n
            d2 = (X - ax - t * (bx - ax)) ** 2 + (Y - ay - t * (by - ay)) ** 2
            h = np.where(d2 < r * r, np.sqrt(np.maximum(r * r - d2, 0)) + z, -1e3)
            ink = np.where((h > top)[..., None], np.array(col, np.float32), ink); top = np.maximum(top, h)
    # (it ends in a cuff, whole in the picture)
    rod([(92, 84), (34, 152)], 25, 25, 22, glove)
    rod([(84, 138), (112, 190)], 48, 50, 0, glove)
    for q in ([(120, 158), (184, 184), (206, 226), (180, 250)], [(112, 196), (172, 222), (186, 258), (160, 272)]): rod(q, 24, 20, -8, glove)
    rod([(130, 150), (200, 190), (240, 244), (268, 304)], 26, 18, 14, glove)
    rod([(92, 222), (140, 290), (196, 322), (256, 324)], 27, 18, 18, glove)
    on = (top > -900).astype(np.float32); a = cv2.GaussianBlur(on, (0, 0), 1.1)
    z = cv2.GaussianBlur(np.where(on > 0, top, -12).astype(np.float32), (0, 0), 2.2); gx, gy = cv2.Sobel(z, cv2.CV_32F, 1, 0) / 8, cv2.Sobel(z, cv2.CV_32F, 0, 1) / 8
    n = 1 / np.sqrt(1 + gx * gx + gy * gy); lit = np.clip((gx * .42 + gy * .55 + .84) * n, 0, 1)
    c = cv2.GaussianBlur(ink, (0, 0), .8) * (np.array([.66, .68, .78], np.float32) * (1 - lit[..., None]) + np.array([1.04, 1.03, 1.02], np.float32) * lit[..., None])
    return np.dstack([np.clip(c, 0, 1) * a[..., None], a])
glove = hand()
NF = 6
for f in range(NF):
    k = math.sin(2 * math.pi * f / NF); late = math.sin(2 * math.pi * f / NF - .9)
    c = np.zeros((H * Z, W * Z, 4), np.float32)
    c = over(c, turn(i * tl[..., None], (160, 660), -14 + 7 * late, (6, 0)))
    c = over(c, turn(i * legs_r[..., None], (370, 690), 7 * late, (-10, -8)))
    c = over(c, turn(i * legs_l[..., None], (240, 690), 7 * late, (6, -8)))
    c = over(c, i * rest[..., None])
    c = over(c, skin)
    # all of it turns under the fingers, drawn out a little by its own weight
    def hang(x):
        t = math.radians(-(13 + 6 * k)); sx, sy = .78, .86; px, py = PEAK[0] + dx, PEAK[1] + dy
        m = np.float32([[math.cos(t) * sx, -math.sin(t) * sy, 0], [math.sin(t) * sx, math.cos(t) * sy, 0]])
        m[0, 2] = 272 - m[0, 0] * px - m[0, 1] * py; m[1, 2] = 318 - m[1, 0] * px - m[1, 1] * py
        return cv2.warpAffine(x, m, (W * Z, H * Z), flags=cv2.INTER_AREA)
    # (the hand is still, and the kitten swings in it)
    save(over(hang(c), glove), f'held-{f + 1}'); save(hang(sc * (1 - skin[..., 3:])) * (1 - glove[..., 3:]), f'held-{f + 1}-scarf')
# ── it thinks: still, its head to one side, three dots over it ──
i, sc = sheet('front')
def small(x): m = cv2.getRotationMatrix2D((320, 800), 3.5, .84); m[0, 2] -= 26; return cv2.warpAffine(x, m, (W * Z, H * Z), flags=cv2.INTER_AREA)
from PIL import ImageDraw
q = Image.new('RGBA', (W * Z, H * Z)); d = ImageDraw.Draw(q)
for (x0, y0, x1, y1) in [(396, 26, 620, 138), (430, 148, 466, 180), (414, 190, 434, 208)]: d.rounded_rectangle((x0, y0, x1, y1), (y1 - y0) // 2, fill=(255, 255, 255, 255), outline=(150, 154, 162, 255), width=4)
for x in (452, 508, 564): d.ellipse((x - 13, 69, x + 13, 95), fill=(90, 94, 102, 255))
q = np.asarray(q).astype(np.float32) / 255; q[..., :3] *= q[..., 3:]
save(over(small(i), q), 'thinks'); save(small(sc), 'thinks-scarf')
for x in ('', '-scarf'): Image.open(f'{O}/held-1{x}.png').save(f'{O}/held{x}.png', optimize=True)
# ── it writes its answer: the same kitten, and lines that grow in the bubble ──
body = small(i)
for f in range(4):
    q = Image.new('RGBA', (W * Z, H * Z)); d = ImageDraw.Draw(q)
    for (x0, y0, x1, y1) in [(396, 14, 620, 142), (430, 152, 466, 184), (414, 192, 434, 210)]: d.rounded_rectangle((x0, y0, x1, y1), min(44, (y1 - y0) // 2), fill=(255, 255, 255, 255), outline=(150, 154, 162, 255), width=4)
    for k, long in enumerate([150, 150, 92]):
        n = [0, .5, 1][max(0, min(2, f + 1 - k))] if f < 3 else 1
        if n: d.rounded_rectangle((434, 40 + 30 * k, 434 + int(long * n), 54 + 30 * k), 7, fill=(90, 94, 102, 255))
    q = np.asarray(q).astype(np.float32) / 255; q[..., :3] *= q[..., 3:]
    save(over(body, q), f'writes-{f + 1}'); save(small(sc), f'writes-{f + 1}-scarf')
for x in ('', '-scarf'): Image.open(f'{O}/writes-4{x}.png').save(f'{O}/writes{x}.png', optimize=True)
