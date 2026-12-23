-- PATSTAT Global, applicants in AI and communication, fractional counting on
-- the standardised name (psn_name). Run on 23 December 2026. Compare with
-- reports/applicants.csv, where the names are harmonised by own rules.
WITH scope AS (
  SELECT p.appln_id, MIN(p.publn_date) AS publn_date
  FROM tls211_pat_publn p
  WHERE p.publn_auth = 'EP' AND p.publn_kind IN ('A1', 'A2')
    AND EXISTS (SELECT 1 FROM tls209_appln_ipc i WHERE i.appln_id = p.appln_id
                AND i.ipc_class_symbol LIKE 'G06N%'
                AND REPLACE(i.ipc_class_symbol, ' ', '') NOT LIKE 'G06N10/%')
    AND EXISTS (SELECT 1 FROM tls209_appln_ipc i WHERE i.appln_id = p.appln_id
                AND SUBSTRING(i.ipc_class_symbol, 1, 4) IN ('H04B', 'H04J', 'H04L', 'H04M', 'H04Q', 'H04W'))
  GROUP BY p.appln_id
),
weights AS (
  SELECT s.appln_id, n.psn_name,
         1.0 / COUNT(*) OVER (PARTITION BY s.appln_id) AS weight
  FROM scope s
  JOIN tls207_pers_appln a ON a.appln_id = s.appln_id AND a.applt_seq_nr > 0
  JOIN tls206_person n ON n.person_id = a.person_id
  WHERE s.publn_date BETWEEN '2022-01-01' AND '2026-08-31'
)
SELECT psn_name, ROUND(SUM(weight), 1) AS applications
FROM weights
GROUP BY psn_name
ORDER BY applications DESC
LIMIT 25;
