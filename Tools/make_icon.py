#!/usr/bin/env python3
"""从 Tools/AppIcon-1024.png 重新生成 AppIcon.appiconset 的全部尺寸。

用法:
    python3 Tools/make_icon.py

母版来自 logo.ai(1024×1024); 本脚本只做缩放与 Contents.json, 不再绘制图标,
避免把旧版仪表盘图标写回去。
"""

import json
import os

from PIL import Image

SIZE = 1024
ROOT = os.path.join(os.path.dirname(__file__), "..")
MASTER = os.path.join(os.path.dirname(__file__), "AppIcon-1024.png")
OUT = os.path.join(ROOT, "MonitorBar", "Resources", "Assets.xcassets", "AppIcon.appiconset")

SIZES = {
    "icon_16x16.png": 16,
    "icon_16x16@2x.png": 32,
    "icon_32x32.png": 32,
    "icon_32x32@2x.png": 64,
    "icon_128x128.png": 128,
    "icon_128x128@2x.png": 256,
    "icon_256x256.png": 256,
    "icon_256x256@2x.png": 512,
    "icon_512x512.png": 512,
    "icon_512x512@2x.png": 1024,
}

CONTENTS = {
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


def main():
    master = Image.open(MASTER).convert("RGBA")
    if master.size != (SIZE, SIZE):
        raise SystemExit(f"AppIcon-1024.png must be {SIZE}x{SIZE}, got {master.size}")

    os.makedirs(OUT, exist_ok=True)
    for name, size in SIZES.items():
        master.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name))

    with open(os.path.join(OUT, "Contents.json"), "w") as handle:
        json.dump(CONTENTS, handle, indent=2)
        handle.write("\n")

    print("wrote", OUT)


if __name__ == "__main__":
    main()
