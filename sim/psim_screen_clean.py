"""Crop the PSIM GUI screenshot to the circuit and remove the grid dots,
keeping PSIM's own colours."""
import sys
from PIL import Image, ImageOps
src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGB").crop((345, 130, 1415, 785))   # drawing canvas only
px = im.load()
for x in range(im.width):
    for y in range(im.height):
        if px[x, y] == (0, 128, 0):                               # grid dots
            px[x, y] = (255, 255, 255)
im = ImageOps.expand(im, border=20, fill=(255, 255, 255))
bbox = ImageOps.invert(im.convert("L")).point(lambda v: 255 if v > 40 else 0).getbbox()
im = im.crop((bbox[0] - 12, bbox[1] - 12, bbox[2] + 12, bbox[3] + 12))
im = im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
im.save(dst, dpi=(300, 300))
print("saved", im.size)
