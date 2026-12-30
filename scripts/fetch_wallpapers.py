#!/usr/bin/env python3
"""Fetch the optional 100-wallpaper SomeACG set for F6 Agent OS.

The wallpapers are NOT redistributed in this repository. This script downloads
the curated list (scripts/wallpapers.txt) from the public SomeACG image mirror,
crops each image to 960x288 and saves it as acg-NNN-*.jpg in the wallpaper
folder. Only use it for personal, non-commercial use and respect the original
artists' rights. See docs/WALLPAPERS.md.

Requirements: Python 3.9+, `requests`, `Pillow`.
Usage:
    python scripts/fetch_wallpapers.py
    python scripts/fetch_wallpapers.py --out f6app/wallpapers --limit 10
"""
from __future__ import annotations

import argparse
import io
import re
import sys
import time
from pathlib import Path

try:
    import requests
    from PIL import Image
except ImportError as exc:  # pragma: no cover
    sys.exit("请先安装依赖: pip install requests Pillow  (%s)" % exc)

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_LIST = ROOT / "scripts" / "wallpapers.txt"
DEFAULT_OUT = ROOT / "f6app" / "wallpapers"
SOURCES = [
    "https://pic.elvish.me/images/pc/{name}",
    "https://raw.githubusercontent.com/Elvish064/edgeone-pic-api/main/images/pc/{name}",
]
UA = "Mozilla/5.0 (Linux; F6) wallpaper-fetch/1.0"
WIDTH, HEIGHT = 960, 288


def safe_name(name: str) -> str:
    base = name.rsplit(".", 1)[0]
    base = re.sub(r"[^0-9A-Za-z_-]+", "-", base).strip("-")
    return base[:24] or "wall"


def fetch(url: str, timeout: int = 35) -> bytes | None:
    try:
        r = requests.get(url, headers={"User-Agent": UA}, timeout=timeout)
        if r.status_code != 200 or len(r.content) < 1000:
            print(f"  ! HTTP {r.status_code} ({len(r.content)} bytes)", file=sys.stderr)
            return None
        return r.content
    except Exception as exc:  # network errors are expected occasionally
        print(f"  ! {type(exc).__name__}: {exc}", file=sys.stderr)
        return None


def crop_to_wallpaper(data: bytes, out_path: Path) -> bool:
    try:
        im = Image.open(io.BytesIO(data)).convert("RGB")
    except Exception as exc:
        print(f"  ! not an image: {exc}", file=sys.stderr)
        return False
    w, h = im.size
    # Cover 960x288, with a slight top bias so faces/heads are usually kept.
    scale = max(WIDTH / w, HEIGHT / h)
    nw, nh = int(round(w * scale)), int(round(h * scale))
    im = im.resize((nw, nh), Image.LANCZOS)
    x = (nw - WIDTH) // 2
    y = max(0, min(nh - HEIGHT, int((nh - HEIGHT) * 0.12)))
    im = im.crop((x, y, x + WIDTH, y + HEIGHT))
    im.save(out_path, "JPEG", quality=86, optimize=True)
    return True


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--list", type=Path, default=DEFAULT_LIST, help="wallpaper filename list")
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT, help="output wallpaper folder")
    ap.add_argument("--limit", type=int, default=0, help="only fetch the first N (0 = all)")
    ap.add_argument("--force", action="store_true", help="re-download existing files")
    args = ap.parse_args()

    if not args.list.exists():
        sys.exit(f"找不到壁纸列表: {args.list}")
    names = [ln.strip() for ln in args.list.read_text(encoding="utf-8").splitlines() if ln.strip() and not ln.startswith("#")]
    if args.limit > 0:
        names = names[: args.limit]
    args.out.mkdir(parents=True, exist_ok=True)
    print(f"输出目录: {args.out}")
    print(f"待抓取: {len(names)} 张（图片不随仓库分发；仅个人使用，版权归原作者）")
    ok = skipped = failed = 0
    for i, name in enumerate(names, start=1):
        dst = args.out / f"acg-{i:03d}-{safe_name(name)}.jpg"
        if dst.exists() and dst.stat().st_size > 5000 and not args.force:
            skipped += 1
            continue
        print(f"[{i:03d}/{len(names)}] {name}")
        data = None
        for src in SOURCES:
            data = fetch(src.format(name=name))
            if data:
                break
            time.sleep(1.0)
        if not data or not crop_to_wallpaper(data, dst):
            failed += 1
            print(f"  x 跳过 {name}", file=sys.stderr)
            continue
        ok += 1
        if i < len(names):
            time.sleep(0.4)  # be gentle to the public mirror
    print(f"完成: 下载 {ok}，已存在 {skipped}，失败 {failed}")
    print("提示: 重新打开 工具箱 → 背景 → 进入图库 即可看到新壁纸；版权见 docs/WALLPAPERS.md。")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
