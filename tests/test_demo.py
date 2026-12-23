import csv
from pathlib import Path

import pytest

from patent_demo import indicators, names
from patent_demo.extract import AI_GROUPS

ROOT = Path(__file__).resolve().parent.parent


@pytest.fixture(scope="module")
def con():
    return indicators.connect()


@pytest.fixture(scope="module")
def results(con):
    return indicators.run(con)


def test_applications_are_unique(con):
    assert con.execute("SELECT count(*) - count(DISTINCT appln_id) FROM applications").fetchone()[0] == 0


def test_weights_add_up_to_one_per_application(con):
    bad = con.execute("""SELECT count(*) FROM (SELECT appln_id FROM applicants
                         GROUP BY 1 HAVING abs(sum(weight) - 1) > 1e-9)""").fetchone()[0]
    assert bad == 0


def test_every_application_has_an_ai_symbol(con):
    allowed = "', '".join("G06N" + g for g in AI_GROUPS)
    n = con.execute(f"""SELECT count(*) FROM applications a WHERE NOT EXISTS (SELECT 1 FROM ipc i
                        WHERE i.appln_id = a.appln_id AND i.ipc_symbol IN ('{allowed}'))""").fetchone()[0]
    assert n == 0


def test_no_quantum_only_applications():
    assert not any(g.startswith("10-") for g in AI_GROUPS)


def test_study_stops_before_the_ipc_gap(con):
    assert str(con.execute("SELECT max(publn_date) FROM applications").fetchone()[0]) <= "2026-08-31"


def test_telecom_is_part_of_ai_and_ai_of_all(results):
    for r in results["yearly"]:
        assert 0 < r["ai_telecom"] <= r["ai_applications"] <= r["all_applications"]


def test_no_grant_before_publication(con):
    n = con.execute("""SELECT count(*) FROM applications JOIN grants USING (appln_id)
                       WHERE grant_date < publn_date""").fetchone()[0]
    assert n == 0


@pytest.mark.parametrize("raw, group", [
    ("Telefonaktiebolaget LM Ericsson  (publ)", "Ericsson"),
    ("NOKIA SOLUTIONS AND NETWORKS OY", "Nokia"),
    ("Guangdong Oppo Mobile Telecommunications\nCorp., Ltd.", "Oppo"),
    ("Siemens Healthineers AG", names.OTHER),
    ("Müller, Anna", names.OTHER),
])
def test_harmonise(raw, group):
    assert names.harmonise(raw) == group


def test_published_table_has_only_known_groups():
    allowed = {g for _, g in names.RULES} | {names.OTHER}
    with open(ROOT / "data/applicants.csv", encoding="utf-8", newline="") as f:
        assert {r["applicant_group"] for r in csv.DictReader(f)} <= allowed


def test_reports_match_the_data(results):
    with open(ROOT / "reports/yearly.csv", encoding="utf-8", newline="") as f:
        stored = list(csv.DictReader(f))
    assert [{k: str(v) for k, v in r.items()} for r in results["yearly"]] == stored


def test_patstat_covers_at_least_the_open_data(results):
    rows = results["patstat_check"]
    assert len(rows) == 12
    for r in rows:
        assert r["patstat_ai"] >= r["open_ai"] and r["patstat_telecom"] >= r["open_telecom"]


def test_both_sources_have_the_low_point_in_2022(results):
    for src in ("open", "patstat"):
        low = min(results["patstat_check"], key=lambda r: r[f"{src}_telecom"] / r[f"{src}_ai"])
        assert low["publn_year"] == 2022


def test_every_register_status_has_an_outcome(con):
    assert con.execute("SELECT count(*) FROM register_status WHERE outcome IS NULL AND status IS NOT NULL").fetchone()[0] == 0


def test_register_totals_match_the_yearly_check(con):
    rows = con.execute("""SELECT r.publn_year, sum(r.n), any_value(y.ai_applications)
                          FROM register_status r JOIN read_csv('data/patstat_yearly.csv') y USING (publn_year)
                          WHERE r.ai = 1 GROUP BY 1""").fetchall()
    assert len(rows) == 12 and all(a == b for _, a, b in rows)


def test_outcomes_add_up_to_100(results):
    for r in results["outcomes"]:
        assert abs(r["granted_pct"] + r["refused_pct"] + r["withdrawn_pct"] - 100) < 0.2


def test_overlap_matches_the_yearly_totals(con):
    total, seen = con.execute("SELECT sum(patstat_ai), sum(ai_at_first_publication) FROM read_csv('data/patstat_overlap.csv')").fetchone()
    assert total == con.execute("SELECT sum(ai_applications) FROM read_csv('data/patstat_yearly.csv')").fetchone()[0]
    assert seen <= con.execute("SELECT count(*) FROM applications").fetchone()[0]


def test_europe_has_40_member_states(con):
    assert con.execute("SELECT count(DISTINCT country) FROM epc").fetchone()[0] == 40


def test_software_table_matches_the_register_totals(con):
    a = con.execute("SELECT ai, sum(value) FROM read_csv('data/patstat_software.csv') GROUP BY 1 ORDER BY 1").fetchall()
    b = con.execute("SELECT ai, sum(n) FROM register_status WHERE publn_year <= 2021 AND status IS NOT NULL GROUP BY 1 ORDER BY 1").fetchall()
    assert [(int(x), int(y)) for x, y in a] == [(int(x), int(y)) for x, y in b]
