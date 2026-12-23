-- name: yearly
SELECT a.publn_year, any_value(p.n_all) AS all_applications, count(*) AS ai_applications,
       count(*) FILTER (is_telecom) AS ai_telecom,
       round(1000.0 * count(*) / any_value(p.n_all), 1) AS ai_per_1000,
       round(100.0 * count(*) FILTER (is_telecom) / count(*), 1) AS telecom_share_pct
FROM applications a JOIN all_publications p USING (publn_year)
GROUP BY 1 ORDER BY 1;

-- name: patstat_check
-- Same definitions in PATSTAT Global. PATSTAT also holds AI symbols that were
-- added after the first publication, so its counts are higher.
SELECT p.publn_year, count(*) AS open_ai, count(*) FILTER (is_telecom) AS open_telecom,
       any_value(p.ai_applications) AS patstat_ai, any_value(p.ai_telecom) AS patstat_telecom,
       round(100.0 * count(*) FILTER (is_telecom) / count(*), 1) AS open_share_pct,
       round(100.0 * any_value(p.ai_telecom) / any_value(p.ai_applications), 1) AS patstat_share_pct
FROM applications a JOIN read_csv('data/patstat_yearly.csv') p ON p.publn_year = a.publn_year
GROUP BY 1 ORDER BY 1;

-- name: same_period
SELECT publn_year, count(*) AS ai_applications, count(*) FILTER (is_telecom) AS ai_telecom
FROM applications, params
WHERE publn_year >= partial_year - 1 AND month(publn_date) <= month(cutoff)
GROUP BY 1 ORDER BY 1;

-- name: applicants
SELECT applicant_group, round(sum(weight), 1) AS applications,
       round(sum(weight) FILTER (publn_year <= 2023), 1) AS y2022_2023,
       round(sum(weight) FILTER (publn_year >= 2024), 1) AS y2024_2026
FROM applications JOIN applicants USING (appln_id)
WHERE is_telecom AND publn_year >= 2022 AND applicant_group <> 'Other applicants'
GROUP BY 1 ORDER BY 2 DESC LIMIT 12;

-- name: countries
SELECT item AS country,
       round(100.0 * sum(value) FILTER (telecom = 1) / sum(sum(value) FILTER (telecom = 1)) OVER (), 1) AS telecom_ai_pct,
       round(100.0 * sum(value) / sum(sum(value)) OVER (), 1) AS all_ai_pct
FROM patstat_totals WHERE question = 'country' AND publn_year >= 2022
GROUP BY 1 ORDER BY 2 DESC NULLS LAST LIMIT 10;

-- name: topics
-- From 2022 only: IPC 2022.01 moved the old group H04L 29 to new groups.
WITH topic AS (
  SELECT DISTINCT appln_id, CASE
    WHEN subclass = 'H04L' AND main_group IN ('9', '63') OR subclass = 'H04W' AND main_group = '12' THEN 'Security'
    WHEN subclass = 'H04L' AND main_group IN ('41', '43') OR subclass = 'H04W' AND main_group = '24' THEN 'Network management and monitoring'
    WHEN subclass IN ('H04B', 'H04J') OR subclass = 'H04L' AND main_group IN ('1', '5', '25', '27')
      OR subclass = 'H04W' AND main_group IN ('16', '52', '72') THEN 'Radio and signal transmission'
    ELSE 'Other communication' END AS topic
  FROM ipc WHERE subclass IN ('H04B','H04J','H04L','H04M','H04Q','H04W'))
SELECT publn_year, topic, count(*) AS applications,
       round(100.0 * count(*) / any_value(t.n), 1) AS pct_of_telecom_ai
FROM applications JOIN topic USING (appln_id)
JOIN (SELECT publn_year, count(*) AS n FROM applications WHERE is_telecom GROUP BY 1) t USING (publn_year)
WHERE publn_year >= 2022 GROUP BY ALL ORDER BY topic, publn_year;

-- name: grants
SELECT publn_year, count(*) AS applications, count(grant_date) AS granted,
       round(100.0 * count(grant_date) / count(*), 1) AS granted_pct,
       round(median(date_diff('month', publn_date, grant_date)), 0) AS median_months_to_grant
FROM applications LEFT JOIN grants USING (appln_id)
WHERE is_telecom GROUP BY 1 ORDER BY 1;

-- name: outcomes
-- Published 2015 to 2019: at least 95% of each field is decided or closed.
-- Software means G06F, G06K, G06Q, G06T or G06V. It is the fair comparison for AI.
WITH s AS (
  SELECT CASE WHEN ai = 1 AND telecom = 1 THEN 'AI in communication'
              WHEN ai = 1 THEN 'AI elsewhere'
              WHEN software = 1 AND telecom = 1 THEN 'Software in communication'
              WHEN software = 1 THEN 'Software elsewhere'
              ELSE 'All other fields' END AS field,
         CASE WHEN status IN (12, 14, 15, 16) THEN 'pending' WHEN status IN (9, 10) THEN 'withdrawn'
              WHEN status = 11 THEN 'refused' WHEN status BETWEEN 1 AND 8 THEN 'granted' END AS outcome, value AS n
  FROM read_csv('data/patstat_software.csv') WHERE publn_year <= 2019)
SELECT field, sum(n) AS applications,
       round(100.0 * sum(n) FILTER (outcome = 'granted') / sum(n) FILTER (outcome <> 'pending'), 1) AS granted_pct,
       round(100.0 * sum(n) FILTER (outcome = 'refused') / sum(n) FILTER (outcome <> 'pending'), 1) AS refused_pct,
       round(100.0 * sum(n) FILTER (outcome = 'withdrawn') / sum(n) FILTER (outcome <> 'pending'), 1) AS withdrawn_pct,
       round(100.0 * sum(n) FILTER (outcome = 'pending') / sum(n), 1) AS pending_pct
FROM s GROUP BY 1 ORDER BY refused_pct DESC;

-- name: pending
SELECT ai, sum(n) FILTER (outcome = 'pending') AS pending,
       sum(n) FILTER (status IN (15, 16)) AS examination_not_started,
       sum(n) FILTER (publn_year = 2020) AS published_2020,
       sum(n) FILTER (publn_year = 2025) AS published_2025
FROM register_status GROUP BY 1 ORDER BY 1 DESC;

-- name: speed
-- Three full years of observation end with the applications published in 2022.
SELECT g.publn_year, s.field, round(100.0 * any_value(g.value) / sum(s.n), 1) AS granted_36m_pct
FROM patstat_totals g JOIN register_status s USING (publn_year, ai, telecom)
WHERE g.question = 'granted_36m' AND g.publn_year BETWEEN 2017 AND 2022
GROUP BY ALL ORDER BY s.field, g.publn_year;

-- name: regions
-- AI and communication. 2026 is left out: its later symbols are still missing.
SELECT publn_year,
       round(100.0 * sum(value) FILTER (item IN ('SE', 'FI')) / sum(value), 1) AS sweden_finland,
       round(100.0 * sum(value) FILTER (item IN (SELECT country FROM epc) AND item NOT IN ('SE', 'FI')) / sum(value), 1) AS rest_of_europe,
       round(100.0 * sum(value) FILTER (item = 'CN') / sum(value), 1) AS china,
       round(100.0 * sum(value) FILTER (item = 'KR') / sum(value), 1) AS south_korea,
       round(100.0 * sum(value) FILTER (item = 'US') / sum(value), 1) AS united_states
FROM patstat_totals WHERE question = 'country' AND telecom = 1 AND publn_year BETWEEN 2019 AND 2025
GROUP BY 1 ORDER BY 1;

-- name: overlap
-- PATSTAT AI applications whose first publication carried no AI symbol in the open data.
SELECT round(100.0 * (1 - sum(ai_at_first_publication) / sum(patstat_ai)), 1) AS missing_pct,
       round(100.0 * (1 - sum(ai_at_first_publication) FILTER (has_later_search_report = 1)
             / sum(patstat_ai) FILTER (has_later_search_report = 1)), 1) AS missing_with_report_pct
FROM read_csv('data/patstat_overlap.csv');

-- name: two_companies
SELECT round(100.0 * sum(weight) FILTER (applicant_group IN ('Ericsson', 'Nokia')) / sum(weight), 1) AS ericsson_nokia_pct
FROM applications JOIN applicants USING (appln_id)
WHERE is_telecom AND publn_year >= 2022 AND country IN ('SE', 'FI');
