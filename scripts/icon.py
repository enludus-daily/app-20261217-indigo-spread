"""アイコン：生成りの布に、左上から藍の染みが 3 段の濃さで広がり、絞りの白い点が 1 つ残る。
python3 scripts/icon.py"""
from PIL import Image, ImageDraw, ImageFilter
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
S = 1024
img = Image.new("RGB", (S, S), (245, 238, 226))
d = ImageDraw.Draw(img)
# 竿
d.rounded_rectangle((60, 118, 964, 150), radius=16, fill=(184, 148, 104))
# 布
x0, y0, x1, y1 = 150, 150, 874, 930
d.rectangle((x0, y0, x1, y1), fill=(247, 242, 231))
cols, rows = 7, 8
cw, ch = (x1 - x0) / cols, (y1 - y0) / rows
pale = [(196, 211, 234), (240, 201, 192), (243, 225, 168)]
depth = [(90, 125, 179), (47, 80, 137), (21, 43, 85)]
for r in range(rows):
    for c in range(cols):
        dist = r + c
        rx, ry = x0 + c * cw, y0 + r * ch
        if dist <= 2: col = depth[2]
        elif dist <= 5: col = depth[1]
        elif dist <= 8: col = depth[0]
        else:
            col = pale[(r * 3 + c) % 3]
            d.rounded_rectangle((rx + 10, ry + 10, rx + cw - 10, ry + ch - 10), radius=30, fill=col)
            continue
        d.rectangle((rx - 1, ry - 1, rx + cw + 1, ry + ch + 1), fill=col)
# 絞り
cx, cy = x0 + 3.5 * cw, y0 + 2.5 * ch
d.ellipse((cx - 40, cy - 40, cx + 40, cy + 40), fill=(255, 253, 248))
for k in (-14, 0, 14):
    d.line((cx - 30, cy + k + 10, cx + 30, cy + k - 10), fill=(168, 65, 58), width=6)
# 布目
for x in range(int(x0), int(x1), 12):
    d.line((x, y0, x, y1), fill=(255, 255, 255), width=1)
d.rectangle((x0, y0, x1, y1), outline=(214, 201, 177), width=6)
# 洗濯ばさみ
for px in (230, 512, 794):
    d.rounded_rectangle((px - 14, 104, px + 14, 180), radius=6, fill=(140, 106, 69))
img.save(root / "App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
print("ok")
