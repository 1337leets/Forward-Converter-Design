"""Crop the SIMVIEW screenshots (one curve each), give every curve its own
colour and stack them into one figure. The trace colour SIMVIEW uses is
detected as the most common saturated colour inside the plot area."""
from collections import Counter
from PIL import Image
COLORS = [(31, 95, 168), (217, 84, 26), (42, 157, 75), (128, 60, 160), (200, 30, 60)]
strips = []
for i in range(1, 6):
    im = Image.open(f"simview_{i}.png").convert("RGB").crop((20, 122, 882, 368))
    px = im.load()
    sat = Counter(p for p in im.getdata() if max(p) - min(p) > 60)
    trace = sat.most_common(1)[0][0]
    for x in range(im.width):
        for y in range(im.height):
            p = px[x, y]
            if max(abs(p[k] - trace[k]) for k in range(3)) < 40:
                px[x, y] = COLORS[i - 1]
    strips.append(im)
    print(i, "trace colour", trace)
W, H = strips[0].width, sum(s.height for s in strips)
out = Image.new("RGB", (W, H), "white")
y = 0
for s in strips:
    out.paste(s, (0, y)); y += s.height
out = out.resize((W * 2, H * 2), Image.LANCZOS)
out.save("simview_waveforms.png", dpi=(200, 200))
print("saved", out.size)
