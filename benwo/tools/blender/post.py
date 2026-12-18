# 渲染图后期：按透明边界裁成正方形、留边、缩到 640，存 webp
import sys
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
pad = float(sys.argv[3]) if len(sys.argv) > 3 else 0.07
size = int(sys.argv[4]) if len(sys.argv) > 4 else 640
im = Image.open(src).convert('RGBA')
a = im.split()[3].point(lambda v: 255 if v > 6 else 0)
x0, y0, x1, y1 = a.getbbox()
cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
side = max(x1 - x0, y1 - y0) * (1 + 2 * pad)
box = (int(cx - side / 2), int(cy - side / 2), int(cx + side / 2), int(cy + side / 2))
out = Image.new('RGBA', (box[2] - box[0], box[3] - box[1]), (0, 0, 0, 0))
out.paste(im.crop((max(0, box[0]), max(0, box[1]), min(im.width, box[2]), min(im.height, box[3]))), (max(0, -box[0]), max(0, -box[1])))
out = out.resize((size, size), Image.LANCZOS)
if dst.endswith('.webp'):
    out.save(dst, 'WEBP', quality=88, method=6)
else:
    out.save(dst)
