#!/usr/bin/env python3
"""analyze_metrics.py - Basic Python analysis for system-monitoring metrics.

Reads logs/metrics.csv and prints summary statistics (min/avg/max) for key
metrics like CPU, memory, disk, and load. This is an optional advanced
processing component for the project.
"""

from __future__ import annotations

import csv
import statistics
from dataclasses import dataclass
from pathlib import Path
from typing import List, Dict

BASE_DIR = Path(__file__).resolve().parents[1]
LOG_DIR = BASE_DIR / "logs"
METRICS_LOG = LOG_DIR / "metrics.csv"


@dataclass
class MetricSeries:
    name: str
    values: List[float]

    def summary(self) -> str:
        if not self.values:
            return f"{self.name}: no data"
        return (
            f"{self.name}: min={min(self.values):.2f}, "
            f"avg={statistics.fmean(self.values):.2f}, "
            f"max={max(self.values):.2f}"
        )


def parse_float_safe(value: str) -> float | None:
    value = (value or "").strip()
    if not value or value.upper() == "NA":
        return None
    try:
        return float(value)
    except ValueError:
        return None


def load_metrics(path: Path) -> List[Dict[str, str]]:
    if not path.exists():
        raise SystemExit(f"Metrics log not found: {path}")
    with path.open() as f:
        reader = csv.DictReader(f)
        return list(reader)


def build_series(rows: List[Dict[str, str]]) -> List[MetricSeries]:
    cpu_vals: List[float] = []
    mem_vals: List[float] = []
    disk_vals: List[float] = []
    load_vals: List[float] = []

    for row in rows:
        for key, dest in [
            ("cpu_usage_percent", cpu_vals),
            ("mem_usage_percent", mem_vals),
            ("disk_root_usage_percent", disk_vals),
            ("load1", load_vals),
        ]:
            val = parse_float_safe(row.get(key, ""))
            if val is not None:
                dest.append(val)

    return [
        MetricSeries("CPU usage %", cpu_vals),
        MetricSeries("Memory usage %", mem_vals),
        MetricSeries("Root disk usage %", disk_vals),
        MetricSeries("Load (1m)", load_vals),
    ]


def main() -> None:
    rows = load_metrics(METRICS_LOG)
    series_list = build_series(rows)

    print("Python Metrics Analysis")
    print("=" * 26)
    print(f"Total samples: {len(rows)}")
    print()
    for series in series_list:
        print(series.summary())


if __name__ == "__main__":  # pragma: no cover
    main()
