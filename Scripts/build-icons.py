#!/usr/bin/env python3
"""从 design/logo-master.svg 生成全分辨率图标资源。

产物：
- BackQ/Resources/AppIcon.icns      每个尺寸单独按目标像素渲染，避免降采样锯齿
- BackQ/Assets.xcassets/LogoMark.imageset/LogoMark.svg  界面用矢量 Logo

依赖 cairosvg（cairo 动态库；Homebrew 安装的 cairo 需设置
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib）。

用法：SYSTEM_PY=/tmp/svgvenv/bin/python python3 Scripts/build-icons.py
"""

import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SVG = ROOT / "design" / "logo-master.svg"
ICONSET = ROOT / "build" / "AppIcon.iconset"
ICNS = ROOT / "BackQ" / "Resources" / "AppIcon.icns"
LOGO_SET = ROOT / "BackQ" / "Assets.xcassets" / "LogoMark.imageset"

# (文件名, 像素边长)
SIZES = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]


def main() -> int:
    try:
        import cairosvg
    except ImportError:
        print("缺少 cairosvg，请先安装", file=sys.stderr)
        return 1

    ICONSET.mkdir(parents=True, exist_ok=True)
    for name, px in SIZES:
        cairosvg.svg2png(
            url=str(SVG),
            write_to=str(ICONSET / name),
            output_width=px,
            output_height=px,
        )
    subprocess.run(["iconutil", "-c", "icns", str(ICONSET), "-o", str(ICNS)], check=True)

    LOGO_SET.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(SVG, LOGO_SET / "LogoMark.svg")
    contents = {
        "images": [{"filename": "LogoMark.svg", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": True},
    }
    (LOGO_SET / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")

    print(f"icns: {ICNS.stat().st_size:,} B")
    for name, px in SIZES:
        p = ICONSET / name
        print(f"  {name:<22} {px:>4}px  {p.stat().st_size:>7,} B")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
