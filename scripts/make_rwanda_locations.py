"""Builds the offline Rwanda location list used by the app's location picker.

Source: jnkindi/rwanda-locations-json, `locations.json` (MIT licence), one record per
village with province, district, sector, cell and village names and codes.
Download it first (it is not committed):

  curl -L -o <dir>/locations.json https://raw.githubusercontent.com/jnkindi/rwanda-locations-json/main/locations.json
  curl -L -o <dir>/LICENSE        https://raw.githubusercontent.com/jnkindi/rwanda-locations-json/main/LICENSE

Run:  .venv/Scripts/python.exe -I scripts/make_rwanda_locations.py <dir>

Output: mobile/assets/geo/rwanda_locations.json, a compact nested tree
  {"p": [[province, [[district, [[sector, [[cell, [village, ...]], ...]], ...]], ...]], ...]}
with names sorted alphabetically, plus mobile/assets/geo/LICENSE-rwanda-locations.txt.
"""
import json
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "mobile" / "assets" / "geo"


def title(s: str) -> str:
    """Province names come in capitals (KIGALI); show them like the others (Kigali)."""
    s = s.strip()
    return s.title() if s.isupper() else s


def main(src_dir: str) -> None:
    src = Path(src_dir)
    records = json.loads((src / "locations.json").read_text(encoding="utf-8"))
    tree: dict = defaultdict(lambda: defaultdict(lambda: defaultdict(lambda: defaultdict(set))))
    for r in records:
        tree[title(r["province_name"])][r["district_name"].strip()][r["sector_name"].strip()][r["cell_name"].strip()].add(r["village_name"].strip())

    def build(node, depth):
        if depth == 4:
            return sorted(node)
        return [[k, build(node[k], depth + 1)] for k in sorted(node)]

    data = {"source": "jnkindi/rwanda-locations-json (MIT)", "p": build(tree, 0)}
    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / "rwanda_locations.json"
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    (OUT / "LICENSE-rwanda-locations.txt").write_text((src / "LICENSE").read_text(encoding="utf-8"), encoding="utf-8")

    n = {"provinces": 0, "districts": 0, "sectors": 0, "cells": 0, "villages": 0}
    for _, ds in data["p"]:
        n["provinces"] += 1
        for _, ss in ds:
            n["districts"] += 1
            for _, cs in ss:
                n["sectors"] += 1
                for _, vs in cs:
                    n["cells"] += 1
                    n["villages"] += len(vs)
    print(n, f"{out.stat().st_size / 1024:.0f} KB", f"from {len(records)} records")


if __name__ == "__main__":
    main(sys.argv[1])
