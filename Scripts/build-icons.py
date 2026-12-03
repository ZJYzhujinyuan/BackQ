#!/usr/bin/env python3
"""从 design/logo-master.svg 生成全分辨率图标资源。

产物：
- BackQ/Assets.xcassets/AppIcon.appiconset  每个尺寸单独按目标像素渲染，避免降采样锯齿
  （资产目录图标，Xcode 生成 CFBundleIconName；不再依赖已弃用的 AppIcon.icns）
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
ICONSET = ROOT / "BackQ" / "Assets.xcassets" / "AppIcon.appiconset"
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
    write_appicon_contents(ICONSET)

    LOGO_SET.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(SVG, LOGO_SET / "LogoMark.svg")
    contents = {
        "images": [{"filename": "LogoMark.svg", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": True},
    }
    (LOGO_SET / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")

    print(f"appiconset: {ICONSET.relative_to(ROOT)}")
    for name, px in SIZES:
        p = ICONSET / name
        print(f"  {name:<22} {px:>4}px  {p.stat().st_size:>7,} B")
    return 0


def write_appicon_contents(iconset: Path) -> None:
    """macOS AppIcon: 16/32/128/256/512 points at 1x and 2x."""
    entries = []
    for base in (16, 32, 128, 256, 512):
        for scale in (1, 2):
            px = base * scale
            entries.append({
                "filename": f"icon_{base}x{base}{'@2x' if scale == 2 else ''}.png",
                "idiom": "mac",
                "scale": f"{scale}x",
                "size": f"{base}x{base}",
            })
    contents = {"images": entries, "info": {"author": "xcode", "version": 1}}
    (iconset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")


if __name__ == "__main__":
    raise SystemExit(main())
