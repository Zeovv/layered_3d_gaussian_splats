#!/usr/bin/env python3
"""
Validate COLMAP scene layout expected by layered/scene/dataset_readers.py.

Required:
  <scene>/images/
  <scene>/sparse/0/
    cameras.bin|txt
    images.bin|txt
    points3D.bin|txt|ply
"""

from __future__ import annotations

import argparse
from pathlib import Path


def has_any(path: Path, names: list[str]) -> bool:
    return any((path / n).exists() for n in names)


def main() -> None:
    parser = argparse.ArgumentParser(description="Check COLMAP scene folder layout.")
    parser.add_argument("--scene", required=True, type=Path, help="Scene root path")
    args = parser.parse_args()

    scene = args.scene
    sparse0 = scene / "sparse" / "0"
    images = scene / "images"

    checks = [
        (scene.exists(), f"Scene exists: {scene}"),
        (images.exists(), f"images exists: {images}"),
        (sparse0.exists(), f"sparse/0 exists: {sparse0}"),
        (
            has_any(sparse0, ["cameras.bin", "cameras.txt"]),
            "cameras.bin or cameras.txt exists",
        ),
        (
            has_any(sparse0, ["images.bin", "images.txt"]),
            "images.bin or images.txt exists",
        ),
        (
            has_any(sparse0, ["points3D.bin", "points3D.txt", "points3D.ply"]),
            "points3D.(bin|txt|ply) exists",
        ),
    ]

    total_images = 0
    if images.exists():
        total_images = sum(1 for p in images.iterdir() if p.is_file())

    ok = True
    print("== COLMAP Layout Check ==")
    for passed, message in checks:
        flag = "[OK]" if passed else "[FAIL]"
        print(f"{flag} {message}")
        ok = ok and passed

    print(f"[INFO] image files in images/: {total_images}")
    if total_images == 0:
        ok = False
        print("[FAIL] images/ is empty.")

    if ok:
        print("[DONE] Scene layout looks valid for L3GS training.")
    else:
        print("[DONE] Scene layout has issues. Please fix failed checks first.")
        raise SystemExit(1)


if __name__ == "__main__":
    main()
