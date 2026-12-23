-- One row per EP application in AI, with a flag for communication technology.
-- The IPC symbols are missing for publications after 9 September 2026, so the
-- study stops at the last complete month.
CREATE OR REPLACE TABLE params AS SELECT DATE '2026-08-31' AS cutoff, 2026 AS partial_year;

CREATE OR REPLACE TABLE ipc AS
SELECT appln_id, ipc_symbol, left(ipc_symbol, 4) AS subclass,
       split_part(substr(ipc_symbol, 5), '-', 1) AS main_group
FROM read_csv('data/ipc.csv', all_varchar = true);

CREATE OR REPLACE TABLE applications AS
SELECT a.appln_id, CAST(a.publn_date AS DATE) AS publn_date,
       year(CAST(a.publn_date AS DATE)) AS publn_year,
       EXISTS (SELECT 1 FROM ipc i WHERE i.appln_id = a.appln_id
               AND i.subclass IN ('H04B','H04J','H04L','H04M','H04Q','H04W')) AS is_telecom
FROM read_csv('data/applications.csv', all_varchar = true) a, params p
WHERE CAST(a.publn_date AS DATE) <= p.cutoff;

CREATE OR REPLACE TABLE all_publications AS
SELECT year(CAST(publn_date AS DATE)) AS publn_year, sum(CAST(n AS INTEGER)) AS n_all
FROM read_csv('data/publications_per_day.csv', all_varchar = true), params
WHERE CAST(publn_date AS DATE) <= cutoff
GROUP BY 1;

-- Fractional counting: an application with three applicants gives 1/3 to each.
CREATE OR REPLACE TABLE applicants AS
SELECT appln_id, applicant_group, coalesce(country, '??') AS country,
       1.0 / count(*) OVER (PARTITION BY appln_id) AS weight
FROM read_csv('data/applicants.csv', all_varchar = true);

CREATE OR REPLACE TABLE grants AS
SELECT appln_id, CAST(grant_date AS DATE) AS grant_date
FROM read_csv('data/grants.csv', all_varchar = true);

-- Totals from PATSTAT Global and the EP Register (patstat/patstat_manager.ipynb),
-- for all EP applications published January 2015 to August 2026.
CREATE OR REPLACE TABLE patstat_totals AS SELECT * FROM read_csv('data/patstat_manager.csv');

CREATE OR REPLACE TABLE register_status AS
SELECT publn_year, ai, telecom, CAST(value AS INTEGER) AS n, CAST(item AS INTEGER) AS status,
       CASE WHEN ai = 1 AND telecom = 1 THEN 'AI and communication'
            WHEN ai = 1 THEN 'Other AI'
            WHEN telecom = 1 THEN 'Communication without AI'
            ELSE 'All other fields' END AS field,
       CASE WHEN CAST(item AS INTEGER) IN (12, 14, 15, 16) THEN 'pending'
            WHEN CAST(item AS INTEGER) IN (9, 10) THEN 'withdrawn'
            WHEN CAST(item AS INTEGER) = 11 THEN 'refused'
            WHEN CAST(item AS INTEGER) BETWEEN 1 AND 8 THEN 'granted' END AS outcome
FROM patstat_totals WHERE question = 'status';

-- Member states of the European Patent Convention.
CREATE OR REPLACE TABLE epc AS SELECT unnest(['AL','AT','BE','BG','CH','CY','CZ','DE','DK','EE','ES',
  'FI','FR','GB','GR','HR','HU','IE','IS','IT','LI','LT','LU','LV','MC','MD','ME','MK','MT','NL','NO',
  'PL','PT','RO','RS','SE','SI','SK','SM','TR']) AS country;
