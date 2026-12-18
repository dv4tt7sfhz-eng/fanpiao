# 2.9.1 把 Blender 渲染的序列帧做成 App 里循环播放的动图（animated webp，来回播放）
# 封面：python3 anim_post.py cover 帧目录 输出.webp 颜色(hex)
# 透明底模型：python3 anim_post.py obj 帧目录 输出.webp [边长]
# 写实场景：python3 anim_post.py scene 帧目录 输出.webp [宽 高] [--loop]
import sys, glob
from PIL import Image, ImageChops

args = [a for a in sys.argv[1:] if not a.startswith('--')]
LOOP = '--loop' in sys.argv  # 循环动作（沙子往下流、钟摆）直接首尾相接；其它来回播放
mode, src, dst = args[0], args[1], args[2]
files = sorted(glob.glob(src.rstrip('/') + '/*.png'))
frames = [Image.open(f) for f in files]

if mode == 'scene':
    # 写实场景（不透明）：缩小 + 四角压暗一点点（电影暗角），颜色不动
    W, H = (int(args[3]), int(args[4])) if len(args) > 4 else (540, 468)
    g = Image.new('L', (W, H)); px = g.load()
    for y in range(H):
        for x in range(W):
            dx = (x - W * 0.5) / (W * 0.5); dy = (y - H * 0.5) / (H * 0.5)
            px[x, y] = int(255 * max(0.0, 1 - 0.32 * (dx * dx + dy * dy) ** 1.3))
    out = []
    for f in frames:
        im = f.convert('RGB').resize((W, H), Image.LANCZOS)
        out.append(ImageChops.multiply(im, Image.merge('RGB', (g, g, g))))
    kw = dict(quality=68, method=6)
elif mode == 'cover':
    col = tuple(int(args[3].lstrip('#')[i:i + 2], 16) for i in (0, 2, 4))
    W, H = 540, 468
    # 背景：一块很柔的彩色渐变（像苹果官网的彩色背景墙），用「滤色」叠在黑底上，物体本身几乎不变
    g = Image.new('L', (W, H))
    px = g.load()
    for y in range(H):
        for x in range(W):
            dx = (x - W * 0.5) / (W * 0.62); dy = (y - H * 0.42) / (H * 0.55)
            v = max(0.0, 1 - (dx * dx + dy * dy)) ** 1.6
            px[x, y] = int(255 * v)
    tint = Image.new('RGB', (W, H), tuple(int(c * 0.34) for c in col))
    tint = Image.composite(tint, Image.new('RGB', (W, H)), g)
    out = []
    for f in frames:
        im = f.convert('RGB').resize((W, H), Image.LANCZOS)
        out.append(ImageChops.screen(im, tint))
    kw = dict(quality=74, method=6)
else:
    size = int(args[3]) if len(args) > 3 else 360
    box = None
    for f in frames:
        b = f.getchannel('A').point(lambda a: 255 if a > 8 else 0).getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    x0, y0, x1, y1 = box
    side = int(max(x1 - x0, y1 - y0) * 1.1)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    out = []
    for f in frames:
        c = Image.new('RGBA', (side, side))
        c.paste(f, (side // 2 - cx, side // 2 - cy))
        out.append(c.resize((size, size), Image.LANCZOS))
    kw = dict(quality=70, method=6, alpha_quality=70)
# 来回播放：0→14→1，接上就是一个无缝循环
seq = out if LOOP else out + out[-2:0:-1]
seq[0].save(dst, save_all=True, append_images=seq[1:], duration=110, loop=0, minimize_size=True, allow_mixed=False, **kw)
print(dst, len(seq), 'frames')
