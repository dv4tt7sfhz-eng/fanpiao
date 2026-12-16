#!/usr/bin/env python3
"""把 GPT 用 Blender 渲染的 3D 图接进 App。

用法：python3 -I tool/import_3d.py 解压后的文件夹 [更多文件夹...]

- 3d/*.png        → assets/3d/名字.webp（页面主视觉，缩到 840 像素宽，透明 WebP）
- 3d/icons/*.png  → assets/3d/icons/名字.webp（小图标和成就徽章，缩到 288 像素）
- bg_light/bg_dark → assets/3d/（背景，缩到 1080 宽）
- share_bg        → assets/3d/share_bg.webp
- ios_icon_1024    → iPhone 图标（各种尺寸）+ 安卓旧式图标
- android_fg_1024  → 安卓自适应图标前景 + 安卓 13 单色图标
只读图片，不运行压缩包里的任何东西。
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A3D = os.path.join(ROOT, 'assets', '3d')
ICONS = os.path.join(A3D, 'icons')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
IOS = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')

HERO_W = 840
ICON_W = 288
BG_W = 1080


def webp(src, dst, width, quality=86):
    im = Image.open(src)
    im = im.convert('RGBA') if im.mode in ('RGBA', 'LA', 'P', 'I;16', 'RGBA;16') or 'A' in im.getbands() else im.convert('RGB')
    if im.width > width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im.save(dst, 'WEBP', quality=quality, method=6)
    return im.size


def ios_icons(src):
    im = Image.open(src).convert('RGB')  # 苹果图标不能有透明
    meta = json.load(open(os.path.join(IOS, 'Contents.json')))
    for e in meta['images']:
        f = e.get('filename')
        if not f:
            continue
        pt = float(e['size'].split('x')[0])
        scale = int(e['scale'].replace('x', ''))
        px = round(pt * scale)
        im.resize((px, px), Image.LANCZOS).save(os.path.join(IOS, f), 'PNG')
    # 安卓旧系统（7.1 及以下）用的方形图标
    for d, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        out = os.path.join(RES, f'mipmap-{d}', 'ic_launcher.png')
        sq = im.resize((px, px), Image.LANCZOS)
        # 圆角一点，和系统图标一样
        mask = Image.new('L', (px * 4, px * 4), 0)
        from PIL import ImageDraw
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, px * 4 - 1, px * 4 - 1], radius=px * 4 // 5, fill=255)
        mask = mask.resize((px, px), Image.LANCZOS)
        rgba = sq.convert('RGBA')
        rgba.putalpha(mask)
        rgba.save(out, 'PNG')


def android_adaptive(src):
    """自适应图标：108dp 的画布，中间 72dp 是安全区（会被裁成圆形或方圆形）"""
    fg = Image.open(src).convert('RGBA')
    for d, px in {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}.items():
        folder = os.path.join(RES, f'mipmap-{d}')
        os.makedirs(folder, exist_ok=True)
        fg.resize((px, px), Image.LANCZOS).save(os.path.join(folder, 'ic_launcher_foreground.png'), 'PNG')
        # 安卓 13 的「主题图标」：只用形状（透明度），颜色系统自己上
        a = fg.getchannel('A').resize((px, px), Image.LANCZOS)
        mono = Image.new('RGBA', (px, px), (255, 255, 255, 0))
        mono.putalpha(a.point(lambda v: 255 if v > 90 else int(v * 2.8)))
        mono.save(os.path.join(folder, 'ic_launcher_monochrome.png'), 'PNG')
    os.makedirs(os.path.join(RES, 'mipmap-anydpi-v26'), exist_ok=True)
    xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@drawable/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
        '</adaptive-icon>\n'
    )
    open(os.path.join(RES, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w').write(xml)
    # 背景：暖白渐变（上浅下深一点）
    open(os.path.join(RES, 'drawable', 'ic_launcher_background.xml'), 'w').write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<shape xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <gradient android:angle="270" android:startColor="#FFFFF8F4" android:endColor="#FFFFE9E0"/>\n'
        '</shape>\n')


def main(dirs):
    done = []
    for base in dirs:
        for dp, _, files in os.walk(base):
            for f in sorted(files):
                if not f.lower().endswith('.png'):
                    continue
                src = os.path.join(dp, f)
                name = os.path.splitext(f)[0]
                rel = os.path.relpath(dp, base).replace('\\', '/')
                if name == 'ios_icon_1024':
                    ios_icons(src)
                    done.append('iPhone/安卓旧图标')
                elif name == 'android_fg_1024':
                    android_adaptive(src)
                    done.append('安卓自适应图标')
                elif name in ('bg_light', 'bg_dark'):
                    done.append(f'{name} {webp(src, os.path.join(A3D, name + ".webp"), BG_W, 80)}')
                elif name == 'share_bg':
                    done.append(f'{name} {webp(src, os.path.join(A3D, name + ".webp"), 1080, 86)}')
                elif rel.endswith('icons') or name.startswith(('icon_', 'badge_')):
                    done.append(f'icons/{name} {webp(src, os.path.join(ICONS, name + ".webp"), ICON_W)}')
                elif rel.endswith('3d') or rel == '.' or True:
                    done.append(f'{name} {webp(src, os.path.join(A3D, name + ".webp"), HERO_W)}')
    for d in done:
        print(d)


if __name__ == '__main__':
    main(sys.argv[1:])
