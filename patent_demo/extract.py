"""Extract EP publications in AI (IPC G06N) from the EPO's linked open data.

Source: Linked open EP data, European Patent Office, CC BY 4.0.
The endpoint is meant for occasional use, so every answer is cached in
``cache/`` and at most two requests run at a time, half a year each.
"""
from __future__ import annotations

import csv
import datetime as dt
import hashlib
import io
import time
import urllib.parse
import urllib.request
from pathlib import Path

ENDPOINT = "https://data.epo.org/linked-data/query"
CACHE = Path(__file__).resolve().parent.parent / "cache"
IPC = "http://data.epo.org/linked-data/def/ipc/"
PREFIX = """PREFIX patent: <http://data.epo.org/linked-data/def/patent/>
PREFIX ipc: <http://data.epo.org/linked-data/def/ipc/>
PREFIX st3: <http://data.epo.org/linked-data/id/st3/>
PREFIX vcard: <http://www.w3.org/2006/vcard/ns#>
PREFIX xsd: <http://www.w3.org/2001/XMLSchema#>
"""

# IPC groups of G06N without G06N 10 (quantum computing). Old and new symbols
# are both listed: the data keeps the symbols valid on the publication day.
AI_GROUPS = """3-00 3-002 3-004 3-006 3-008 3-02 3-04 3-0409 3-042 3-043 3-044 3-0442
3-045 3-0455 3-0464 3-047 3-0475 3-048 3-0495 3-0499 3-06 3-063 3-065 3-067 3-08
3-082 3-084 3-086 3-088 3-0895 3-09 3-091 3-092 3-094 3-096 3-098 3-0985 3-10 3-12
3-123 3-126 5-00 5-01 5-02 5-022 5-025 5-04 5-041 5-042 5-043 5-045 5-046 5-047
5-048 7-00 7-01 7-02 7-023 7-04 7-06 7-08 20-00 20-10 20-20 99-00""".split()


def query(sparql: str) -> list[dict[str, str]]:
    CACHE.mkdir(exist_ok=True)
    path = CACHE / (hashlib.sha256(sparql.encode()).hexdigest()[:20] + ".csv")
    if not path.exists():
        req = urllib.request.Request(
            ENDPOINT,
            data=urllib.parse.urlencode({"query": PREFIX + sparql}).encode(),
            headers={"Accept": "text/csv", "User-Agent": "patent-demo"},
        )
        with urllib.request.urlopen(req, timeout=58) as r:
            text = r.read().decode("utf-8")
        path.write_text(text, encoding="utf-8", newline="")
        time.sleep(0.5)
    return list(csv.DictReader(io.StringIO(path.read_text(encoding="utf-8"))))


def _ai_publications(year: int, half: int) -> str:
    codes = " ".join(f"<{IPC}G06N{g}>" for g in AI_GROUPS)
    start, end = (f"{year}-01-01", f"{year}-06-30") if half == 1 else (f"{year}-07-01", f"{year}-12-31")
    return f"""{{ SELECT DISTINCT ?s ?d WHERE {{
      VALUES ?ai {{ {codes} }}
      VALUES ?r {{ patent:classificationIPCInventive patent:classificationIPCAdditional }}
      ?s ?r ?ai ; patent:publicationAuthority st3:EP ;
         patent:publicationKind ?k ; patent:publicationDate ?d .
      FILTER(?k IN (patent:publicationKind_A1, patent:publicationKind_A2))
      FILTER(?d >= "{start}"^^xsd:date && ?d <= "{end}"^^xsd:date) }} }}"""


def classifications(year: int, half: int) -> list[dict[str, str]]:
    return query(f"""SELECT DISTINCT ?s ?d ?app ?c WHERE {{ {_ai_publications(year, half)}
      ?s patent:application ?app ;
         patent:classificationIPCInventive|patent:classificationIPCAdditional ?c }}""")


def applicants(year: int, half: int) -> list[dict[str, str]]:
    return query(f"""SELECT DISTINCT ?s ?v ?name ?country WHERE {{ {_ai_publications(year, half)}
      ?s patent:applicantVC ?v . ?v vcard:fn ?name .
      OPTIONAL {{ ?v vcard:hasAddress/patent:countryCode ?country }} }}""")


def publications_per_day(year: int) -> list[dict[str, str]]:
    """All EP applications published per Wednesday: denominator and gap check."""
    day = dt.date(year, 1, 1)
    days = []
    while day.year == year:
        if day.weekday() == 2:
            days.append(f'"{day}"^^xsd:date')
        day += dt.timedelta(days=1)
    return query(f"""SELECT ?d (COUNT(DISTINCT ?s) AS ?n) WHERE {{ VALUES ?d {{ {' '.join(days)} }}
      VALUES ?k {{ patent:publicationKind_A1 patent:publicationKind_A2 }}
      ?s patent:publicationDate ?d ; patent:publicationAuthority st3:EP ;
         patent:publicationKind ?k }} GROUP BY ?d ORDER BY ?d""")


def grants(applications: list[str], size: int = 150) -> list[dict[str, str]]:
    rows = []
    for i in range(0, len(applications), size):
        values = " ".join(f"<{a}>" for a in applications[i : i + size])
        rows += query(f"""SELECT ?app (MIN(?d) AS ?grant) WHERE {{ VALUES ?app {{ {values} }}
          ?s patent:application ?app ; patent:publicationAuthority st3:EP ;
             patent:publicationKind patent:publicationKind_B1 ; patent:publicationDate ?d }}
          GROUP BY ?app""")
    return rows
