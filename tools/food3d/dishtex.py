import numpy as np, os, sys
from PIL import Image, ImageFilter
sys.path.insert(0, '/home/user/work')
SRC, OUT = sys.argv[1], sys.argv[2]; os.makedirs(OUT, exist_ok=True)
def load(n, size=768):
    im = Image.open(os.path.join(SRC, n)).convert('RGB'); w, h = im.size
    return np.asarray(im.crop((8, 8, w - 8, h - 8)).resize((size, size), Image.LANCZOS)).astype(np.float32) / 255
def seamless(a):
    h, w, _ = a.shape; s = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    y = np.abs(np.linspace(-1, 1, h))[:, None]; x = np.abs(np.linspace(-1, 1, w))[None, :]
    wg = (np.clip((1 - np.maximum(x, y)) / 0.35, 0, 1) ** 1.5)[..., None]
    return a * wg + s * (1 - wg)
def normal(a, k=6):
    g = a[..., 0] * .3 + a[..., 1] * .59 + a[..., 2] * .11
    b = np.asarray(Image.fromarray((g * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(20))).astype(np.float32) / 255
    g = g - b * .85
    gx = (np.roll(g, -1, 1) - np.roll(g, 1, 1)) * k; gy = (np.roll(g, -1, 0) - np.roll(g, 1, 0)) * k
    n = np.dstack([-gx, gy, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return n * .5 + .5
names = ['pork', 'tomegg', 'greens', 'kungpao', 'rice', 'ribs']
for n in names:
    a = seamless(load(f'raw_d_{n}.png'))
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f'{OUT}/dtex_{n}.jpg', quality=86)
    nm = Image.fromarray((normal(a) * 255).astype(np.uint8)).resize((384, 384), Image.LANCZOS)
    nm.save(f'{OUT}/dtex_{n}_n.jpg', quality=90)
print('ok')
