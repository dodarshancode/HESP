#!/usr/bin/env python3

import csv
import sys
from collections import defaultdict


def load_rows(path: str):
    with open(path, newline="") as f:
        reader = csv.DictReader(f)
        return list(reader)


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("Usage: plot_stream.py <results.csv> [out.png]", file=sys.stderr)
        return 2

    in_csv = argv[1]
    out_png = argv[2] if len(argv) >= 3 else "stream_bandwidth.png"

    rows = load_rows(in_csv)
    if not rows:
        print(f"No rows in {in_csv}", file=sys.stderr)
        return 2

    series = defaultdict(list)
    for r in rows:
        try:
            version = r["version"]
            nx = int(r["nx"])
            bw = float(r["bandwidth_GBps"])
        except Exception:
            continue
        series[version].append((nx, bw))

    # sort by nx
    for k in list(series.keys()):
        series[k] = sorted(series[k], key=lambda t: t[0])

    try:
        import matplotlib.pyplot as plt
    except ImportError:
        print("matplotlib not installed. Install with: python3 -m pip install matplotlib", file=sys.stderr)
        return 2

    plt.figure(figsize=(7, 4.5))

    order = ["base", "omp", "cuda"]
    for version in order:
        if version not in series:
            continue
        xs = [x for x, _ in series[version]]
        ys = [y for _, y in series[version]]
        plt.plot(xs, ys, marker="o", label=version)

    plt.xscale("log", base=2)
    plt.xlabel("Buffer size nx (elements)")
    plt.ylabel("Bandwidth (GB/s)")
    plt.title("STREAM bandwidth")
    plt.grid(True, which="both", linestyle="--", linewidth=0.5)
    plt.legend()

    plt.tight_layout()
    plt.savefig(out_png, dpi=200)
    print(f"Wrote {out_png}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
