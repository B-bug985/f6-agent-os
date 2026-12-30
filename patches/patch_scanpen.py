#!/usr/bin/env python3
"""Reproduce the optional F6 stock-scanpen performance patches on YOUR OWN dump.

This repository does NOT ship BBK firmware or patched stock binaries. To use
this script, export /oem/scanpen from your own device, e.g.:

    adb shell 'cat /oem/scanpen' > scanpen.stock
    python patches/patch_scanpen.py scanpen.stock --out-dir patches/out

Then copy patches/out/scanpen_patched to /userdata/f6app/scanpen_patched and
reboot. The boot hook bind-mounts it over /oem/scanpen. Remove the file to
revert. Patch only if you have the right to modify your own device; see
docs/PERFORMANCE.md and THIRD_PARTY_NOTICES.md.

Two same-length in-place edits:
  1. stop the 1-second "ps | grep -w monkey" pipeline in stock scanpen;
  2. stop 10 hidden infinite QML animations (Animation.Infinite -> "1 ...").
Same-length edits keep resource offsets intact.
"""
from __future__ import annotations

import argparse
from pathlib import Path

MONKEY_OLD = b"ps | grep -w monkey | grep -v grep"
MONKEY_PATCH = b"exit 1\x00"
ANIM_OLD = b"Animation.Infinite"
ANIM_NEW = b"1" + b" " * (len(ANIM_OLD) - 1)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input", type=Path, help="your own /oem/scanpen dump")
    ap.add_argument("--out-dir", type=Path, default=Path("patches/out"), help="output directory")
    args = ap.parse_args()

    data = bytearray(args.input.read_bytes())
    monkey_count = data.count(MONKEY_OLD)
    anim_count = data.count(ANIM_OLD)
    print(f"input: {args.input} ({len(data)} bytes)")
    print(f"monkey command occurrences: {monkey_count} (expected 1)")
    print(f"Animation.Infinite occurrences: {anim_count} (expected 10)")
    if monkey_count != 1:
        raise SystemExit("unexpected monkey command count; this scanpen version is not the tested D22NK130 build")
    if anim_count != 10:
        raise SystemExit("unexpected Animation.Infinite count; this scanpen version is not the tested D22NK130 build")

    out = args.out_dir
    out.mkdir(parents=True, exist_ok=True)
    monkey_only = bytes(data)
    off = monkey_only.find(MONKEY_OLD)
    monkey_only = monkey_only[:off] + MONKEY_PATCH + monkey_only[off + len(MONKEY_PATCH):]
    (out / "scanpen_patched_monkeyonly").write_bytes(monkey_only)

    final = bytes(monkey_only).replace(ANIM_OLD, ANIM_NEW)
    (out / "scanpen_patched_final").write_bytes(final)
    print(f"wrote {out / 'scanpen_patched_monkeyonly'}")
    print(f"wrote {out / 'scanpen_patched_final'}")
    print("Next: adb push patches/out/scanpen_patched_final /userdata/f6app/scanpen_patched")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
