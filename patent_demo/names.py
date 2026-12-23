"""Harmonise applicant names and drop private persons.

The same company appears under several spellings and legal entities. Rules map
the raw name to one group; anything without a rule becomes "Other applicants".
That way the published table never contains the name of an individual.
"""
from __future__ import annotations

import csv
import re

from .collect import DATA, write
from .extract import CACHE

OTHER = "Other applicants"
RULES = [
    (r"ERICSSON", "Ericsson"),
    (r"^SAMSUNG", "Samsung"),
    (r"^QUALCOMM", "Qualcomm"),
    (r"^(NOKIA|ALCATEL)", "Nokia"),
    (r"^MICROSOFT", "Microsoft"),
    (r"^LG ELECTRONICS", "LG Electronics"),
    (r"^(GOOGLE|DEEPMIND)", "Google"),
    (r"^(HUAWEI|HONOR DEVICE$)", "Huawei"),
    (r"^INTEL (CORP|IP)", "Intel"),
    (r"^BRITISH TELECOMM", "BT"),
    (r"^CISCO", "Cisco"),
    (r"^INTERDIGITAL", "InterDigital"),
    (r"^SIEMENS (AKTIENGESELLSCHAFT|AG|MOBILITY|ENERGY)", "Siemens"),
    (r"^JIO PLATFORMS", "Jio Platforms"),
    (r"^(ROBERT BOSCH|BOSCH GLOBAL)", "Bosch"),
    (r"^APPLE INC", "Apple"),
    (r"^JUNIPER", "Juniper"),
    (r"^DEUTSCHE TELEKOM", "Deutsche Telekom"),
    (r"^RAKUTEN", "Rakuten"),
    (r"^SONY", "Sony"),
    (r"^FUJITSU", "Fujitsu"),
    (r"^ORANGE$", "Orange"),
    (r"^THALES", "Thales"),
    (r"^ZTE", "ZTE"),
    (r"OPPO MOBILE", "Oppo"),
    (r"^VIVO MOBILE", "Vivo"),
    (r"XIAOMI", "Xiaomi"),
    (r"^(TELEFONICA|TELEFÓNICA)", "Telefónica"),
    (r"^VODAFONE", "Vodafone"),
    (r"^NEC (CORP|LAB)", "NEC"),
    (r"^(INTERNATIONAL BUSINESS MACHINES|IBM)", "IBM"),
]
RULES = [(re.compile(p), g) for p, g in RULES]


def harmonise(name: str) -> str:
    clean = re.sub(r"\s+", " ", name).strip().upper()
    for pattern, group in RULES:
        if pattern.search(clean):
            return group
    return OTHER


def main() -> None:
    with open(CACHE / "applicants_raw.csv", encoding="utf-8", newline="") as f:
        raw = list(csv.DictReader(f))
    # Two spellings of one company on the same application count once.
    seen, out = set(), []
    for r in raw:
        group = harmonise(r["name"])
        key = (r["appln_id"], group if group != OTHER else re.sub(r"\W+", "", r["name"].upper()))
        if key not in seen:
            seen.add(key)
            out.append((r["appln_id"], group, r["country"]))
    write("applicants.csv", ["appln_id", "applicant_group", "country"], sorted(out))


if __name__ == "__main__":
    main()
