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
SELECT country, round(100.0 * sum(weight) FILTER (is_telecom) / sum(sum(weight) FILTER (is_telecom)) OVER (), 1) AS telecom_ai_pct,
       round(100.0 * sum(weight) / sum(sum(weight)) OVER (), 1) AS all_ai_pct
FROM applications JOIN applicants USING (appln_id)
WHERE publn_year >= 2022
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
