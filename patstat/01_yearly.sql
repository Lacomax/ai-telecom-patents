-- PATSTAT Global, yearly count of EP applications in AI and communication.
-- NOT RUN YET. Written from the PATSTAT data catalog, to be run on the EPO's
-- Technology Intelligence Platform and compared with reports/yearly.csv.
WITH first_publication AS (
  SELECT p.appln_id, MIN(p.publn_date) AS publn_date
  FROM tls211_pat_publn p
  WHERE p.publn_auth = 'EP' AND p.publn_kind IN ('A1', 'A2')
  GROUP BY p.appln_id
),
ai AS (
  SELECT DISTINCT appln_id FROM tls209_appln_ipc
  WHERE ipc_class_symbol LIKE 'G06N%'
    AND REPLACE(ipc_class_symbol, ' ', '') NOT LIKE 'G06N10/%'
),
telecom AS (
  SELECT DISTINCT appln_id FROM tls209_appln_ipc
  WHERE SUBSTRING(ipc_class_symbol, 1, 4) IN ('H04B', 'H04J', 'H04L', 'H04M', 'H04Q', 'H04W')
)
SELECT EXTRACT(YEAR FROM f.publn_date) AS publn_year,
       COUNT(*) AS ai_applications,
       COUNT(t.appln_id) AS ai_telecom
FROM first_publication f
JOIN ai ON ai.appln_id = f.appln_id
LEFT JOIN telecom t ON t.appln_id = f.appln_id
WHERE f.publn_date BETWEEN '2015-01-01' AND '2026-08-31'
GROUP BY EXTRACT(YEAR FROM f.publn_date)
ORDER BY publn_year;
