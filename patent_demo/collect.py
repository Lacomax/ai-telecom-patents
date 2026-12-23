"""Run the extraction and write the compact tables in ``data/``."""
from __future__ import annotations

import csv
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from . import extract

DATA = Path(__file__).resolve().parent.parent / "data"
YEARS = range(2015, 2027)
# Communication classes of the IPC used to delimit "telecom" in this study.
TELECOM = ("H04B", "H04J", "H04L", "H04M", "H04Q", "H04W")


def tail(uri: str) -> str:
    return uri.rsplit("/", 1)[-1]


def write(name: str, header: list[str], rows) -> None:
    DATA.mkdir(exist_ok=True)
    with open(DATA / name, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)


def main() -> None:
    halves = [(y, h) for y in YEARS for h in (1, 2)]
    with ThreadPoolExecutor(2) as pool:  # two requests at a time, answers are cached
        cls = [r for part in pool.map(lambda a: extract.classifications(*a), halves) for r in part]
        app = [r for part in pool.map(lambda a: extract.applicants(*a), halves) for r in part]
        days = [r for part in pool.map(extract.publications_per_day, YEARS) for r in part]

    first: dict[str, tuple[str, str]] = {}  # application -> first publication
    for r in cls:
        cur = first.get(r["app"])
        if cur is None or (r["d"], r["s"]) < cur:
            first[r["app"]] = (r["d"], r["s"])
    by_pub = {pub: a for a, (_, pub) in first.items()}

    write("applications.csv", ["appln_id", "publn_date"],
          sorted((tail(a), d) for a, (d, _) in first.items()))
    write("ipc.csv", ["appln_id", "ipc_symbol"],
          sorted({(tail(r["app"]), tail(r["c"])) for r in cls}))
    write("publications_per_day.csv", ["publn_date", "n"], sorted((r["d"], r["n"]) for r in days))
    # Raw names stay in cache/: they can be private persons. See names.py.
    raw = {(tail(by_pub[r["s"]]), r["v"].rsplit("/", 1)[-1], r["name"], r.get("country") or "")
           for r in app if r["s"] in by_pub}
    extract.CACHE.mkdir(exist_ok=True)
    with open(extract.CACHE / "applicants_raw.csv", "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["appln_id", "vc", "name", "country"])
        w.writerows(sorted(raw))

    telecom = sorted({r["app"] for r in cls if tail(r["c"]).startswith(TELECOM)})
    write("grants.csv", ["appln_id", "grant_date"],
          sorted((tail(r["app"]), r["grant"]) for r in extract.grants(telecom) if r["app"]))
    print(len(first), "applications,", len(telecom), "in telecom,", len(raw), "applicant rows")


if __name__ == "__main__":
    main()
