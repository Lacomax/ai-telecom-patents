# AI in communication technology at the European Patent Office

A small, complete patent analysis: from the EPO's open data to indicators in SQL
and an interactive dashboard, regenerated with two commands.

**Question.** What does the growth of artificial intelligence mean for the European Patent
Office, and which questions should be checked first? The detail looks at one field: communication technology.

![Dashboard](reports/dashboard.png)

Open [`reports/dashboard.html`](reports/dashboard.html) in a browser for the interactive version.

## Four questions behind the growth

| Finding | Evidence | Question to check |
|---|---|---|
| **Europe depends on two companies** | Ericsson and Nokia hold 95% of what Sweden and Finland file. In AI and communication, Europe without Sweden and Finland fell from 15% (2019) to 10% (2025); China rose from 4% to 19% | Why do other European countries file so little here? |
| **AI grows much faster than other fields** | 2.3 times as many applications as in 2020, other fields +8%; 14,296 pending, but only 2.3% of all pending cases | Will there be enough AI knowledge in the fields where AI arrives? |
| **Forecasts from published data miss part of AI** | 15% of the AI applications in PATSTAT had no AI symbol in the open data of their first publication | Do internal forecasts have the same gap? |
| **Refusals are a software question, not only an AI one** | Outside communication 19.9% of decided AI applications were refused and 15.6% of other software, against 2.0% in all other fields. Inside communication 7.8% and 8.9% (published 2015 to 2019) | Do software and AI succeed more often in communication because they solve a clearly technical problem? |

**Not only an AI problem:** fewer applications are granted within three years in other fields too.

## Detail: AI in communication

- **544 applications were published in 2025, against 28 in 2015.** January to August 2026 is
  27% above the same months of 2025 (467 against 368).
- **Communication lost weight inside AI and won it back:** 13.0% of AI applications in
  2015, 7.8% in 2022, 15.2% in 2026 (to August). PATSTAT confirms the turn with a smaller
  dip, see the cross-check below.
- **AI is used more and more to run the network:** network management and monitoring
  went from 19% of these applications in 2022 to 38% in 2026.
- **Sweden and Finland specialise:** together 15% of AI in communication, but 5% of all
  AI (PATSTAT, from 2022). Germany is the opposite: 3% against 8%.

## How it works

| Step | What it does | Code |
|---|---|---|
| Extract | SPARQL queries on Linked open EP data, cached, two at a time | [`extract.py`](patent_demo/extract.py), [`collect.py`](patent_demo/collect.py) |
| Clean | One name per company; names without a rule become "Other applicants", so no private person is published | [`names.py`](patent_demo/names.py) |
| Model | DuckDB: one row per application, fractional counting of applicants | [`01_model.sql`](sql/01_model.sql) |
| Indicators | One SQL query per indicator | [`02_indicators.sql`](sql/02_indicators.sql) |
| Dashboard | One HTML file, no external libraries | [`dashboard.py`](patent_demo/dashboard.py) |

## Definitions

- **AI:** IPC group G06N without quantum computing (G06N 10). This is the core of AI, not
  every invention that uses it.
- **Communication:** IPC subclasses H04B, H04J, H04L, H04M, H04Q and H04W.
- **Counting:** each EP application once, on the date of its first publication (A1 or A2).

## What to know before using the numbers

- **Missing classification.** The source holds no IPC symbols for publications after
  9 September 2026. Counting on would show a collapse that never happened, so the study
  stops in August 2026.
- **Symbols as published.** The IPC changes over time (H04L 29 was replaced in 2022), and
  the data keeps the symbols of the publication day. Topics are therefore shown from 2022.
- **Publication, not invention.** Applications are published 18 months after the first
  filing at the earliest, and later when they arrive through the international (PCT)
  route. The curve shows what was filed earlier.
- **Grants are still running.** Recent years have low shares because examination takes years.
- **Company groups are my own rules**, not a legal ownership structure.

## Cross-check with PATSTAT

I ran the same questions on PATSTAT Global, the EPO's statistical database
([`patstat/`](patstat)), and compared the results application by application.

| | This study | PATSTAT |
|---|---|---|
| AI applications, January 2015 to August 2026 | 22,983 | 26,933 |
| Share of communication, 2015 | 13.0% | 13.4% |
| Share of communication, 2022 | 7.8% | 11.3% |
| Share of communication, 2025 | 13.4% | 17.1% |

- **The shape is confirmed, the size of the dip is not.** Both sources show the low point
  in 2022 and the recovery, but in PATSTAT the fall is smaller.
- **99.6% of the applications found here are in PATSTAT too.** The other 88 are all from 2026.
- **PATSTAT has 4,038 more.** This study reads the symbols of the first publication; PATSTAT
  also holds later ones. Of the extra applications, 74% have a supplementary European search
  report (A4) and another 16% are granted, two moments when the classification is revised.
  For the remaining 10% I have no explanation.
  Among international applications with an A4, 31% had no AI symbol at first publication.
- **It changes the ranking.** International applications are affected most. Huawei has 64
  applications here and 222 in PATSTAT, among the three largest with Ericsson and Samsung. Vivo, ZTE and
  Oppo are also undercounted here.
- **Which one to use?** First-publication symbols treat every year alike, so they suit
  comparisons with the latest months. PATSTAT is more complete, but its recent years will
  still grow. The 27% rise in 2026 can therefore not be confirmed with PATSTAT yet.

## Run it

```bash
pip install -r requirements.txt
python -m patent_demo.dashboard   # indicators and dashboard from data/
pytest -q
python -m patent_demo.collect     # optional: read the source again (a few minutes)
python -m patent_demo.names
```

## Source and licence

Data: Linked open EP data, European Patent Office, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/),
read on 23 December 2026, filtered and aggregated. Totals per year, status and country: PATSTAT Global
and EP Register, European Patent Office, own queries. This product contains data sourced from
EPO PATSTAT data, © European Patent Organisation, [www.epo.org](https://www.epo.org).
Private project, not a publication of the EPO.
Code: MIT, see [LICENSE](LICENSE).
