"""Run the SQL model in DuckDB and export every indicator as CSV."""
from __future__ import annotations

import re
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent


def connect() -> duckdb.DuckDBPyConnection:
    con = duckdb.connect()
    con.execute(f"SET file_search_path = '{ROOT.as_posix()}'")
    con.execute((ROOT / "sql/01_model.sql").read_text(encoding="utf-8"))
    return con


def queries() -> dict[str, str]:
    text = (ROOT / "sql/02_indicators.sql").read_text(encoding="utf-8")
    parts = re.split(r"^-- name: (\w+)\n", text, flags=re.M)[1:]
    return dict(zip(parts[::2], parts[1::2]))


def run(con=None) -> dict[str, list[dict]]:
    con = con or connect()
    out = {}
    for name, sql in queries().items():
        cur = con.execute(sql)
        cols = [c[0] for c in cur.description]
        out[name] = [dict(zip(cols, row)) for row in cur.fetchall()]
    return out


def export(results: dict[str, list[dict]]) -> None:
    import csv

    folder = ROOT / "reports"
    folder.mkdir(exist_ok=True)
    for name, rows in results.items():
        with open(folder / f"{name}.csv", "w", encoding="utf-8", newline="") as f:
            w = csv.DictWriter(f, rows[0].keys(), lineterminator="\n")
            w.writeheader()
            w.writerows(rows)
