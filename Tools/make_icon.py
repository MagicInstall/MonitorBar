#!/usr/bin/env python3
"""生成 MonitorBar 的 AppIcon 资源(1024px 起, 缩放到各尺寸)。

用法:
    python3 Tools/make_icon.py

需要 Pillow。图标是一个深色圆角方块 + 青色弧形仪表 + 指针。
"""

import json
import math
import os

from PIL import Image, ImageDraw

SIZE = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "MonitorBar", "Resources",
                   "Assets.xcassets", "AppIcon.appiconset")


def rounded_mask(size, radius):
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    return mask


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def make_master():
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # 背景: 由深蓝到近黑的渐变
    top = (28, 44, 58)
    bottom = (12, 17, 24)
    for y in range(SIZE):
        draw.line([(0, y), (SIZE, y)], fill=lerp(top, bottom, y / SIZE))

    # 圆角裁切
    img.putalpha(rounded_mask(SIZE, 210))
    draw = ImageDraw.Draw(img)

    # 仪表盘弧线
    center = (SIZE // 2, int(SIZE * 0.58))
    radius = int(SIZE * 0.30)
    width = int(SIZE * 0.055)
    start, end = 150, 390
    draw.arc([center[0] - radius, center[1] - radius,
              center[0] + radius, center[1] + radius],
             start=start, end=end, fill=(64, 224, 208), width=width)

    # 刻度
    for angle in range(150, 391, 20):
        rad = math.radians(angle)
        inner = radius - width
        outer = radius + int(SIZE * 0.045)
        x1 = center[0] + inner * math.cos(rad)
        y1 = center[1] + inner * math.sin(rad)
        x2 = center[0] + outer * math.cos(rad)
        y2 = center[1] + outer * math.sin(rad)
        draw.line([(x1, y1), (x2, y2)], fill=(120, 160, 180), width=int(SIZE * 0.012))

    # 指针
    needle_angle = math.radians(300)
    needle_len = int(radius * 0.78)
    tip = (center[0] + needle_len * math.cos(needle_angle),
           center[1] + needle_len * math.sin(needle_angle))
    draw.line([center, tip], fill=(255, 255, 255), width=int(SIZE * 0.022))

    # 中心圆
    r = int(SIZE * 0.045)
    draw.ellipse([center[0] - r, center[1] - r, center[0] + r, center[1] + r],
                 fill=(255, 255, 255))
    r2 = int(SIZE * 0.020)
    draw.ellipse([center[0] - r2, center[1] - r2, center[0] + r2, center[1] + r2],
                 fill=(20, 30, 40))

    # 底部三条“数据条”
    bar_y = int(SIZE * 0.80)
    bar_w = int(SIZE * 0.12)
    for i, color in enumerate([(64, 224, 208), (120, 200, 255), (255, 190, 90)]):
        x = int(SIZE * 0.26 + i * (bar_w + SIZE * 0.03))
        draw.rounded_rectangle([x, bar_y, x + bar_w, bar_y + int(SIZE * 0.035)],
                               radius=int(SIZE * 0.018), fill=color)

    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    master = make_master()
    master.save(os.path.join(OUT, "icon_512x512@2x.png"))

    sizes = {
        "icon_16x16.png": 16,
        "icon_16x16@2x.png": 32,
        "icon_32x32.png": 32,
        "icon_32x32@2x.png": 64,
        "icon_128x128.png": 128,
        "icon_128x128@2x.png": 256,
        "icon_256x256.png": 256,
        "icon_256x256@2x.png": 512,
        "icon_512x512.png": 512,
    }
    for name, size in sizes.items():
        master.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name))

    contents = {
        "images": [
            {"filename": "icon_16x16.png", "idiom": "mac", "scale": "1x", "size": "16x16"},
            {"filename": "icon_16x16@2x.png", "idiom": "mac", "scale": "2x", "size": "16x16"},
            {"filename": "icon_32x32.png", "idiom": "mac", "scale": "1x", "size": "32x32"},
            {"filename": "icon_32x32@2x.png", "idiom": "mac", "scale": "2x", "size": "32x32"},
            {"filename": "icon_128x128.png", "idiom": "mac", "scale": "1x", "size": "128x128"},
            {"filename": "icon_128x128@2x.png", "idiom": "mac", "scale": "2x", "size": "128x128"},
            {"filename": "icon_256x256.png", "idiom": "mac", "scale": "1x", "size": "256x256"},
            {"filename": "icon_256x256@2x.png", "idiom": "mac", "scale": "2x", "size": "256x256"},
            {"filename": "icon_512x512.png", "idiom": "mac", "scale": "1x", "size": "512x512"},
            {"filename": "icon_512x512@2x.png", "idiom": "mac", "scale": "2x", "size": "512x512"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(OUT, "Contents.json"), "w") as handle:
        json.dump(contents, handle, indent=2)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
