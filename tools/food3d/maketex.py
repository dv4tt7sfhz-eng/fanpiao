# Prepare food textures: color tweak, make tileable, normal maps; procedural bowl/bone/stem
import numpy as np
from PIL import Image, ImageFilter
import sys, os
SRC = sys.argv[1]; OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def load(name, size=1024):
    im = Image.open(os.path.join(SRC, name)).convert('RGB')
    w, h = im.size
    m = 6  # trim screenshot borders
    im = im.crop((m, m, w - m, h - m)).resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0

def seamless(a):
    h, w, _ = a.shape
    s = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    y = np.abs(np.linspace(-1, 1, h))[:, None]
    x = np.abs(np.linspace(-1, 1, w))[None, :]
    d = np.maximum(x, y)
    wgt = np.clip((1 - d) / 0.35, 0, 1) ** 1.5   # 1 in middle, 0 at edges
    wgt = wgt[..., None]
    return a * wgt + s * (1 - wgt)

def save(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)

def lum(a):
    return a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11

def blur(a, r):
    im = Image.fromarray((np.clip(a, 0, 1) * 65535).astype(np.uint16) if a.ndim == 2 else (a * 255).astype(np.uint8))
    if a.ndim == 2:
        im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255.0

def normal_from(a, strength, hp=24):
    hgt = lum(a)
    hgt = hgt - blur(hgt, hp) * 0.85          # keep fine detail
    gx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * strength
    gy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5

def grade(a, mul=(1, 1, 1), sat=1.0, gamma=1.0, lift=0.0):
    a = a * np.array(mul, np.float32)
    g = lum(a)[..., None]
    a = g + (a - g) * sat
    a = np.clip(a, 0, 1) ** gamma
    return a * (1 - lift) + lift

# --- photo based
egg = grade(load('raw_egg.png'), mul=(1.0, 0.93, 0.86), sat=0.62, gamma=0.92, lift=0.04)
egg = seamless(egg); save(egg, 'ftex_egg.png'); save(normal_from(egg, 5), 'ftex_egg_n.png')

bun = grade(load('raw_bun.png'), mul=(0.98, 0.95, 0.87), sat=0.8, gamma=1.08)
bun = seamless(bun); save(bun, 'ftex_bun.png'); save(normal_from(bun, 7, 30), 'ftex_bun_n.png')

ch = grade(load('raw_chicken.png'), mul=(0.95, 0.86, 0.72), sat=0.78, gamma=1.05)
ch = seamless(ch); save(ch, 'ftex_chicken.png'); save(normal_from(ch, 6), 'ftex_chicken_n.png')

br = grade(load('raw_broccoli.png'), mul=(0.95, 0.97, 0.95), sat=0.85, gamma=1.0)
br = seamless(br); save(br, 'ftex_broc.png'); save(normal_from(br, 9, 16), 'ftex_broc_n.png')

milk = Image.open(os.path.join(SRC, 'raw_milk.png')).convert('RGB')
w, h = milk.size
milk = milk.crop((8, 8, w - 8, h - 8)).resize((1024, 1536), Image.LANCZOS)
milk.save(os.path.join(OUT, 'ftex_milk.png'), optimize=True)

# --- periodic noise helper (tiles in both axes)
def pnoise(h, w, scale, seed):
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((h, w)))
    fy = np.fft.fftfreq(h)[:, None]; fx = np.fft.fftfreq(w)[None, :]
    k = np.sqrt(fx ** 2 + fy ** 2)
    f *= np.exp(-(k * scale) ** 2)
    n = np.real(np.fft.ifft2(f))
    return (n - n.mean()) / (n.std() + 1e-9)

# --- bowl: u = around (x), v = along profile (y, 0 = foot center bottom, 1 = inside center)
# profile regions (fractions of arc length) written by build script into bowl_regions.txt
reg = dict(l.split('=') for l in open(os.path.join(OUT, 'bowl_regions.txt')).read().split())
reg = {k: float(v) for k, v in reg.items()}
H, W = 1024, 2048
v = (np.arange(H)[:, None] + 0.5) / H
glaze = np.array([0.955, 0.95, 0.925], np.float32)
col = np.ones((H, W, 3), np.float32) * glaze
n1 = pnoise(H, W, 60, 1); n2 = pnoise(H, W, 8, 2)
col *= (1 + 0.012 * n1[..., None] + 0.006 * n2[..., None])
# faint iron speckles
sp = rng.random((H, W)) < 0.0009
spots = blur(sp.astype(np.float32), 1.2) * 6
col -= np.clip(spots, 0, 0.5)[..., None] * np.array([0.25, 0.3, 0.38])
blue = np.array([0.10, 0.22, 0.58], np.float32)
wob = pnoise(1, W, 160, 3)[0] * 0.0012
def band(c, half, soft, amp=1.0):
    d = np.abs(v - (c + wob[None, :])) - half
    a = np.clip(1 - d / soft, 0, 1) * amp
    return a
a = np.zeros((H, W), np.float32)
a = np.maximum(a, band(reg['rim'], reg['rimw'], 0.004))              # blue lip
a = np.maximum(a, band(reg['out_line'], 0.0035, 0.0025, 0.9))        # thin line below rim outside
a = np.maximum(a, band(reg['in_line'], 0.0030, 0.0025, 0.85))        # thin line inside
a = np.maximum(a, band(reg['foot_line'], 0.0030, 0.0025, 0.8))       # line above foot
a *= (0.88 + 0.12 * np.clip(pnoise(H, W, 6, 4), -2, 2)[...] / 2)     # brush unevenness
col = col * (1 - a[..., None]) + blue * a[..., None]
# unglazed foot ring (v < foot)
foot = (v < reg['foot']).astype(np.float32)
biscuit = np.array([0.80, 0.74, 0.64], np.float32) * (1 + 0.04 * n2[..., None])
fm = blur(np.repeat(foot, W, 1), 1.5)[..., None]
col = col * (1 - fm) + biscuit * fm
save(np.flipud(col), 'ftex_bowl.png')
rough = 0.12 + 0.55 * fm[..., 0]
Image.fromarray((np.flipud(rough) * 255).astype(np.uint8)).save(os.path.join(OUT, 'ftex_bowl_r.png'))

# --- bone: cream with faint streaks (u around, v along)
H, W = 512, 512
n = pnoise(H, W, 3, 5); s = pnoise(H, W, 40, 6)
streak = np.tile(pnoise(1, W, 2, 7), (H, 1))
bone = np.array([0.93, 0.87, 0.76]) * (1 + 0.03 * n[..., None] + 0.04 * streak[..., None] + 0.02 * s[..., None])
save(seamless(bone.astype(np.float32)), 'ftex_bone.png')

# --- broccoli stem: pale green with vertical fibres (u around, v along)
H, W = 512, 512
fib = np.tile(pnoise(1, W, 1.5, 8), (H, 1)) * 0.06 + np.tile(pnoise(1, W, 12, 9), (H, 1)) * 0.05
stem = np.array([0.56, 0.70, 0.36]) * (1 + fib[..., None] + 0.03 * pnoise(H, W, 20, 10)[..., None])
stem = stem * (1 - 0.15 * (np.linspace(0, 1, H)[:, None, None]))   # darker toward crown
save(seamless(stem.astype(np.float32)), 'ftex_stem.png')
print('textures done')
