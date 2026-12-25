#!/usr/bin/env python3
"""Several pictures on one sheet, each with its name: scripts/sheet.py out.png COLUMNS WIDTH a.png b.png …
WIDTH = the width of one picture on the sheet (900 keeps text readable with 2 columns)."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

out, cols, width, files = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:]
font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 18)
cells = []
for f in files:
    i = Image.open(f).convert("RGB")
    cells.append((Path(f).stem, i.resize((width, round(i.height * width / i.width)), Image.LANCZOS)))
rows = [cells[i:i + cols] for i in range(0, len(cells), cols)]
gap, head = 14, 26
sheet = Image.new("RGB", (cols * (width + gap) + gap, sum(max(i.height for _, i in r) + head + gap for r in rows) + gap), "#8899AA")
d, y = ImageDraw.Draw(sheet), gap
for r in rows:
    for n, (name, i) in enumerate(r):
        x = gap + n * (width + gap)
        d.text((x, y), name, "black", font)
        sheet.paste(i, (x, y + head))
    y += max(i.height for _, i in r) + head + gap
sheet.save(out)
print(out, sheet.size)
