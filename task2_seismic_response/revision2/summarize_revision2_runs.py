"""Summarize the Revision 2 resampling checks.

These checks reuse the historical 300 simulations. Do not label them an
external validation cohort or pool correlated response cases as independent
replications in a significance test.
"""

from __future__ import annotations

import csv
import statistics
from collections import defaultdict
from pathlib import Path


DATA = Path(r"E:\University\My Thesis\Flac model\Data\Task2_Revision2_20261205")


def read(name: str) -> list[dict[str, str]]:
    path = DATA / name
    if not path.exists():
        return []
    with path.open(newline="", encoding="utf-8-sig") as stream:
        return list(csv.DictReader(stream))


def write(name: str, rows: list[dict[str, object]]) -> None:
    if not rows:
        return
    with (DATA / name).open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def key(row: dict[str, str]) -> tuple[int, int, int]:
    return int(row["seed"]), int(row["point"]), int(row["response"])


def main() -> None:
    elm = read("elm_nested_repeated_metrics.csv")
    by_seed: dict[int, list[dict[str, str]]] = defaultdict(list)
    for row in elm:
        by_seed[int(row["seed"])].append(row)
    seed_rows = []
    for seed, rows in sorted(by_seed.items()):
        seed_rows.append({
            "seed": seed,
            "cases": len(rows),
            "mean_R2": statistics.mean(float(r["R2"]) for r in rows),
            "median_R2": statistics.median(float(r["R2"]) for r in rows),
            "mean_nRMSE": statistics.mean(float(r["nRMSE"]) for r in rows),
            "cases_R2_ge_0p8": sum(float(r["R2"]) >= 0.8 for r in rows),
        })
    write("elm_nested_seed_summary.csv", seed_rows)

    sizes = read("elm_sample_size_metrics.csv")
    by_size: dict[int, list[dict[str, str]]] = defaultdict(list)
    for row in sizes:
        by_size[int(row["development_count"])].append(row)
    size_rows = []
    for size, rows in sorted(by_size.items()):
        size_rows.append({
            "development_count": size,
            "completed_case_splits": len(rows),
            "mean_R2": statistics.mean(float(r["R2"]) for r in rows),
            "median_R2": statistics.median(float(r["R2"]) for r in rows),
            "mean_nRMSE": statistics.mean(float(r["nRMSE"]) for r in rows),
        })
    write("elm_sample_size_summary.csv", size_rows)

    baseline = {key(r): r for r in elm}
    paired_rows = []
    for method in ("elmigwo", "elmabc", "elmacor"):
        for row in read(f"{method}_repeated_metrics.csv"):
            match = baseline.get(key(row))
            if match is None:
                continue
            paired_rows.append({
                "method": method.upper(),
                "seed": row["seed"],
                "point": row["point"],
                "response": row["response"],
                "R2": row["R2"],
                "ELM_R2": match["R2"],
                "delta_R2": float(row["R2"]) - float(match["R2"]),
                "nRMSE": row["nRMSE"],
                "ELM_nRMSE": match["nRMSE"],
                "train_s": row["train_s"],
            })
    write("paired_optimizer_checks.csv", paired_rows)

    by_method: dict[str, list[dict[str, object]]] = defaultdict(list)
    for row in paired_rows:
        by_method[str(row["method"])].append(row)
    method_rows = []
    for method, rows in sorted(by_method.items()):
        method_rows.append({
            "method": method,
            "matched_case_splits": len(rows),
            "mean_R2": statistics.mean(float(r["R2"]) for r in rows),
            "mean_nRMSE": statistics.mean(float(r["nRMSE"]) for r in rows),
            "wins_vs_ELM": sum(float(r["delta_R2"]) > 0 for r in rows),
            "mean_delta_R2_vs_ELM": statistics.mean(float(r["delta_R2"]) for r in rows),
        })
    write("optimizer_panel_summary.csv", method_rows)


if __name__ == "__main__":
    main()
