"""Summarize held-out engineering-ranking stability from the archived split audit.

This reads only the published reference CSVs. Repeated test splits overlap, so
the spread is descriptive and must not be interpreted as a confidence interval.
"""

import argparse
import csv
import statistics
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_INPUT = ROOT / "reference_results" / "reviewer_ranking_critical_point_by_family_split.csv"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    by_response = {}
    with args.input.open(newline="", encoding="utf-8-sig") as source:
        for row in csv.DictReader(source):
            response = int(row["response"])
            by_response.setdefault(response, []).append(row)

    if set(by_response) != set(range(1, 8)):
        raise ValueError("Expected all seven response families")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    fields = ["response", "splits", "rank_mean", "rank_sd", "rank_min",
              "rank_max", "point_mean", "point_sd", "point_min", "point_max"]
    with args.output.open("w", newline="", encoding="utf-8") as target:
        writer = csv.DictWriter(target, fieldnames=fields)
        writer.writeheader()
        for response in sorted(by_response):
            rows = by_response[response]
            if len(rows) != 10 or len({int(r["repeat"]) for r in rows}) != 10:
                raise ValueError("Expected ten distinct outer splits per response")
            rank = [float(r["motion_spearman"]) for r in rows]
            point = [float(r["critical_point_accuracy"]) for r in rows]
            writer.writerow(dict(response=response, splits=len(rows),
                                 rank_mean=statistics.mean(rank),
                                 rank_sd=statistics.stdev(rank), rank_min=min(rank),
                                 rank_max=max(rank), point_mean=statistics.mean(point),
                                 point_sd=statistics.stdev(point), point_min=min(point),
                                 point_max=max(point)))


if __name__ == "__main__":
    main()
