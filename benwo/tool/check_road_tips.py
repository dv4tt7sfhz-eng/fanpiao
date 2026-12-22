#!/usr/bin/env python3
"""校验 assets/road_tips.json（对照 assets/tips.json）。无第三方依赖。"""
import json
import sys
from pathlib import Path

ASSETS = Path(__file__).resolve().parent.parent / "assets"
ROADS = ["tired", "bored", "avoid"]
STAGES = ["observe", "build", "firm", "hold"]
KINDS = {"why", "do", "both", "none"}
BANNED = {104}
MIN_WHY, MIN_WHY_STRONG, MIN_DO = 5, 3, 8


def main():
    tips = json.loads((ASSETS / "tips.json").read_text(encoding="utf-8"))
    data = json.loads((ASSETS / "road_tips.json").read_text(encoding="utf-8"))
    errors, seen, valid = [], set(), []
    if data.get("v") != 1:
        errors.append("v must be 1")
    for x in data.get("tips", []):
        if set(x) != {"i", "r", "s", "k"}:
            errors.append(f"bad keys: {x}")
            continue
        i, r, s = x["i"], x["r"], x["s"]
        if type(i) is not int or not 0 <= i < len(tips):
            errors.append(f"invalid index: {i}")
            continue
        if i in seen:
            errors.append(f"duplicate index: {i}")
        seen.add(i)
        if i in BANNED:
            errors.append(f"index {i} must be absent")
        if not (1 <= len(r) <= 3 and len(set(r)) == len(r) and set(r) <= set(ROADS)):
            errors.append(f"{i}: bad r {r}")
        if not (1 <= len(s) <= 4 and len(set(s)) == len(s) and set(s) <= set(STAGES)):
            errors.append(f"{i}: bad s {s}")
        if x["k"] not in KINDS:
            errors.append(f"{i}: bad k {x['k']}")
        valid.append(x)
    order = [x["i"] for x in valid]
    if order != sorted(order):
        errors.append("tips not sorted by i")

    print(f"labelled entries: {len(valid)}")
    print("why/both per cell: total (强/中)")
    print("road   " + "".join(f"{s:>12}" for s in STAGES))
    for road in ROADS:
        row = f"{road:<7}"
        for stage in STAGES:
            cell = [x for x in valid if road in x["r"] and stage in x["s"] and x["k"] in ("why", "both")]
            strong = sum(tips[x["i"]]["e"] in ("强", "中") for x in cell)
            row += f"{f'{len(cell)} ({strong})':>12}"
            if len(cell) < MIN_WHY or strong < MIN_WHY_STRONG:
                errors.append(f"coverage short: {road} x {stage}: {len(cell)} ({strong})")
        print(row)
    for road in ROADS:
        n = sum(road in x["r"] and x["k"] in ("do", "both") for x in valid)
        print(f"do/both {road}: {n}")
        if n < MIN_DO:
            errors.append(f"do/both short: {road}: {n}")

    for e in errors:
        print("FAIL:", e)
    if not errors:
        print("OK")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
