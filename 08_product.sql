-- =====================================================================
-- P4: Product view for the Looker Studio dashboard
-- Project: fiery-monitor-508317-a8   Processing location: US
-- Input:  srv.cell_class_period_density (05_serve.sql S1), srv.product_meta (D0)
-- Output: srv.v_gap_map (VIEW, no storage) - what the dashboard reads.
--
-- One row = one 0.25-degree square x animal group x period (2,892 rows),
-- so cell_key is unique once ONE animal group and ONE period are selected
-- (the dashboard filters are single-select for that reason),
-- the same grain as Serving, plus the square's shape for the map,
-- plain-English labels, and the data dates. No new numbers are computed:
-- every count and flag comes unchanged from the Serving table.
-- Run one statement at a time.
-- =====================================================================

-- D0. Product metadata: copy the data dates from raw.load_log into srv, so
--     the dashboard depends ONLY on the srv dataset. (D3 showed raw tables
--     expire 2027-01-15, before srv; reading raw.load_log directly would
--     break the dashboard on that date.) Replaces srv.product_meta (1 row).
CREATE OR REPLACE TABLE `fiery-monitor-508317-a8.srv.product_meta` AS
SELECT
  DATE(source_last_modified) AS gbif_snapshot_date,
  DATE(loaded_at)            AS loaded_date,
  CURRENT_DATE()             AS product_built_date
FROM `fiery-monitor-508317-a8.raw.load_log`;


-- D1. Dashboard view. Replaces srv.v_gap_map.
CREATE OR REPLACE VIEW `fiery-monitor-508317-a8.srv.v_gap_map` AS
SELECT
  s.cell_key,
  CASE s.class
    WHEN 'Amphibia' THEN 'Amphibians'
    WHEN 'Aves'     THEN 'Birds'
    WHEN 'Reptilia' THEN 'Reptiles'
  END                                                   AS animal_group,
  s.period,
  s.record_count,
  s.distinct_species,
  ROUND(s.records_per_100km2, 3)                        AS records_per_100km2,
  s.possible_gap,
  IF(s.possible_gap, 1, 0)                              AS gap_square,
  CASE
    WHEN s.record_count = 0 THEN 'Possible gap: no records'
    WHEN s.possible_gap     THEN 'Possible gap: few records'
    ELSE 'Recorded'
  END                                                   AS gap_status,
  CASE
    WHEN s.record_count = 0 THEN 2
    WHEN s.possible_gap     THEN 1
    ELSE 0
  END                                                   AS gap_level,  -- map color: 2 no records, 1 few, 0 recorded
  IF(s.is_edge_cell, 'Border square (partly outside MN)', 'Inside MN') AS border,
  ROUND(s.in_state_area_km2, 1)                         AS area_in_mn_km2,
  ROUND(s.min_lat + 0.125, 3)                           AS center_lat,
  ROUND(s.min_lon + 0.125, 3)                           AS center_lon,
  CONCAT(CAST(ROUND(s.min_lat + 0.125, 3) AS STRING), ',',
         CAST(ROUND(s.min_lon + 0.125, 3) AS STRING))   AS center_latlon,
  ST_GEOGFROMTEXT(FORMAT('POLYGON((%f %f, %f %f, %f %f, %f %f, %f %f))',
    s.min_lon,        s.min_lat,
    s.min_lon + 0.25, s.min_lat,
    s.min_lon + 0.25, s.min_lat + 0.25,
    s.min_lon,        s.min_lat + 0.25,
    s.min_lon,        s.min_lat))                       AS square_shape,
  m.gbif_snapshot_date,
  m.loaded_date,
  m.product_built_date
FROM `fiery-monitor-508317-a8.srv.cell_class_period_density` AS s
CROSS JOIN `fiery-monitor-508317-a8.srv.product_meta` AS m;


-- D2. Check the view (read-only). SAVE this result.
--     Expected: 2,892 rows; Amphibians / 2015 onward = 185 gap squares and
--     15,005 records (the numbers checked in P3); one snapshot date.
SELECT
  animal_group,
  period,
  COUNT(*)                     AS squares,
  SUM(gap_square)              AS gap_squares,
  SUM(record_count)            AS records,
  COUNTIF(square_shape IS NULL) AS missing_shapes,
  MIN(gbif_snapshot_date)      AS gbif_snapshot_date
FROM `fiery-monitor-508317-a8.srv.v_gap_map`
GROUP BY animal_group, period
ORDER BY animal_group, period;


-- D3. Delivery limitation: when do the tables behind the product expire?
--     The BigQuery sandbox deletes tables 60 days after creation, which
--     would break the dashboard. SAVE this result.
--     Region-level INFORMATION_SCHEMA.TABLE_OPTIONS is denied in this
--     project, so each dataset is queried separately.
SELECT 'raw' AS dataset, table_name, option_value AS expiration_timestamp
FROM `fiery-monitor-508317-a8.raw.INFORMATION_SCHEMA.TABLE_OPTIONS`
WHERE option_name = 'expiration_timestamp'
UNION ALL
SELECT 'cur', table_name, option_value
FROM `fiery-monitor-508317-a8.cur.INFORMATION_SCHEMA.TABLE_OPTIONS`
WHERE option_name = 'expiration_timestamp'
UNION ALL
SELECT 'srv', table_name, option_value
FROM `fiery-monitor-508317-a8.srv.INFORMATION_SCHEMA.TABLE_OPTIONS`
WHERE option_name = 'expiration_timestamp'
ORDER BY expiration_timestamp;


-- D4. Treatment: remove the automatic deletion date from everything the
--     dashboard reads. The srv dataset has no default table expiry (its
--     view never showed one in D3), and a table-level expiry can be removed.
--     Observed 2026-12-10: a first attempt that SET a date 60 days ahead
--     worked but only postponed deletion; setting NULL removed it.
ALTER TABLE `fiery-monitor-508317-a8.srv.cell_class_period_density`
SET OPTIONS (expiration_timestamp = NULL);

ALTER TABLE `fiery-monitor-508317-a8.srv.product_meta`
SET OPTIONS (expiration_timestamp = NULL);


-- D5. Validate the treatment: nothing in srv has a deletion date.
--     Expected and observed 2026-12-10: no rows.
SELECT table_name, option_value AS expiration_timestamp
FROM `fiery-monitor-508317-a8.srv.INFORMATION_SCHEMA.TABLE_OPTIONS`
WHERE option_name = 'expiration_timestamp';
