#!/usr/bin/env python3
"""
Export layered PLY combinations from a sorted L3GS point cloud.

This script does not modify repository source code. It reads one sorted
point_cloud.ply and exports multiple prefix subsets:
  - base
  - base+enh1
  - base+enh1+enh2
  - ...

Assumption:
  The input PLY is already importance-sorted (highest importance first),
  consistent with L3GS training scripts and render_control_num(index, ...).
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import List

from plyfile import PlyData, PlyElement


def parse_boundaries(raw: str) -> List[int]:
    values = []
    for part in raw.split(","):
        token = part.strip()
        if not token:
            continue
        values.append(int(token))
    if not values:
        raise ValueError("At least one boundary is required.")
    if any(v <= 0 for v in values):
        raise ValueError("All boundaries must be positive integers.")
    if sorted(values) != values:
        raise ValueError("Boundaries must be strictly non-decreasing.")
    if len(set(values)) != len(values):
        raise ValueError("Boundaries contain duplicates.")
    return values


def level_name(level_idx: int) -> str:
    if level_idx == 0:
        return "base"
    return f"enh{level_idx}"


def combo_name(level_idx: int) -> str:
    names = [level_name(i) for i in range(level_idx + 1)]
    return "_plus_".join(names)


def export_prefixes(
    input_ply: Path,
    output_dir: Path,
    boundaries: List[int],
    prefix: str,
) -> None:
    ply = PlyData.read(str(input_ply))
    vertex = ply["vertex"].data
    total = len(vertex)

    max_boundary = boundaries[-1]
    if max_boundary > total:
        raise ValueError(
            f"Max boundary {max_boundary} exceeds total splats {total} in {input_ply}."
        )

    output_dir.mkdir(parents=True, exist_ok=True)

    non_vertex_elements = [e for e in ply.elements if e.name != "vertex"]

    for i, boundary in enumerate(boundaries):
        subset = vertex[:boundary]
        element = PlyElement.describe(subset, "vertex")
        out_name = f"{prefix}_{combo_name(i)}_{boundary}.ply"
        out_path = output_dir / out_name
        PlyData([element, *non_vertex_elements], text=ply.text).write(str(out_path))
        print(f"[OK] {out_path}  (splat_count={boundary})")

    print(f"[DONE] Exported {len(boundaries)} layered combinations from {input_ply}.")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Export base/base+enh1/... layered combinations from sorted L3GS PLY."
    )
    parser.add_argument(
        "--input_ply",
        type=Path,
        required=True,
        help="Path to sorted point_cloud.ply.",
    )
    parser.add_argument(
        "--output_dir",
        type=Path,
        required=True,
        help="Directory for exported combination PLY files.",
    )
    parser.add_argument(
        "--boundaries",
        type=str,
        default="45000,90000,135000,180000",
        help="Comma-separated cumulative splat counts, e.g. 45000,90000,135000,180000",
    )
    parser.add_argument(
        "--prefix",
        type=str,
        default="scene",
        help="Output file prefix.",
    )

    args = parser.parse_args()
    boundaries = parse_boundaries(args.boundaries)
    export_prefixes(args.input_ply, args.output_dir, boundaries, args.prefix)


if __name__ == "__main__":
    main()
