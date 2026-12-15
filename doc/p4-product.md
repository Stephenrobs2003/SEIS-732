# P4 Product — Minnesota Wildlife Survey Gap Finder (dashboard)

**Dashboard:** [Minnesota Wildlife Survey Gap Finder (Looker Studio)](https://lookerstudio.google.com/reporting/fcaeab9d-96cf-41e2-95ea-6ebd7a5f7ea7). Shared with john.chandler@gmail.com.
**Code and build history:** this repository. Dashboard build steps: [`docs/p4-dashboard-guide.md`](p4-dashboard-guide.md). Product SQL: [`sql/08_product.sql`](../sql/08_product.sql).

## Who it is for and what it answers

**For:** survey coordinators in a state nongame wildlife program (for example, Minnesota DNR) who decide where to send small field-survey teams each season.

**Question:** *For a chosen animal group and period, which parts of Minnesota have few or no wildlife records?* Those places are candidates for new surveys.

**What it does not answer:** how many animals live in a place. The data are records of where people observed animals, so a "gap" can mean few observers rather than few animals. The coordinator decides whether a gap is worth a survey.

## How to read the dashboard

| Element | Meaning |
|---|---|
| **Animal group** filter | Amphibians, Birds or Reptiles. **Choose exactly one.** |
| **Period** filter | `before 2015` or `2015 onward`, by the year the animal was recorded. **Choose exactly one.** |
| **Map squares** | Minnesota divided into 482 squares of 0.25° × 0.25° (about 28 km × 19 km). Every square that overlaps Minnesota is shown, including squares with no records. |
| Red square | **Possible gap: no records** for the selected group and period |
| Orange square | **Possible gap: few records**: at or below the 25th percentile of records per 100 km² of Minnesota land, among squares that have records |
| Grey square | **Recorded**: above that threshold |
| **Possible-gap squares** card | Number of red + orange squares |
| **Records** card | Total GBIF occurrence records for the selection |
| **Squares in Minnesota** card | Always 482 |
| **Gap squares table** | Each gap square: ID, center (lat, lon), status, border flag, records, records per 100 km², sorted from least recorded |
| **Border square** | The square is partly outside Minnesota. Its gap status uses only its in-state area, but border squares are still over-represented among gaps, so read them with care. |
| **GBIF data snapshot** date | Date of the GBIF data version used (see Freshness) |

**Important: choose one animal group and one period before reading the numbers.** Each square appears once per group and period. The dashboard currently opens with **no** value selected (see *Known open issue* below), and in that state the cards add up all six group/period combinations: **1,365** "possible gap squares" and **19,807,240** records, which answer no real question. Choosing, for example, Amphibians and 2015 onward gives the checked values **482 / 185 / 15,005**.

## Where the numbers come from (lineage)

The dashboard reads one BigQuery view, `fiery-monitor-508317-a8.srv.v_gap_map`. That view adds map shapes and labels but computes no new numbers.

**Tracing one result: "185 possible-gap squares" for Amphibians, 2015 onward.**

| Step | Object | Code | What happens |
|---|---|---|---|
| 1. Source | `bigquery-public-data.gbif.occurrences` (GBIF snapshot 2026-11-02) | — | Public occurrence records |
| 2. Raw | `raw.gbif_mn_occurrences` (22,425,432 rows) | [`02_ingest.sql`](../sql/02_ingest.sql) R2–R3 | US records inside a box around Minnesota, clipped to the state boundary; values unchanged |
| 3. Curated | `cur.fct_occurrence` + `cur.dim_taxon`, `cur.dim_month`, `cur.dim_grid_cell` | [`03_curate.sql`](../sql/03_curate.sql) C1–C5 | One row per record (22,301,511 after removing records with location uncertainty > 10 km); each record gets a square (`cell_key`), class and period |
| 4. Serving | `srv.cell_class_period_density` (2,892 rows) | [`05_serve.sql`](../sql/05_serve.sql) S1 | Counts per square × class × period; density per 100 km² of in-state area; `possible_gap` = no records, or density ≤ 25th percentile |
| 5. Product view | `srv.v_gap_map` | [`08_product.sql`](../sql/08_product.sql) D1 | Adds the square shape, labels and data dates; `gap_square` = 1 if `possible_gap` |
| 6. Dashboard | "Possible-gap squares" card | [guide](p4-dashboard-guide.md) §4 | `SUM(gap_square)` for the selected group and period = **185** |

**Checks on this number:**
- P3 [`06_serving_check.sql`](../sql/06_serving_check.sql) recomputed it from Raw by a different method: **185 = 185**, with records **15,005 = 15,005**.
- [`08_product.sql`](../sql/08_product.sql) D2 confirmed the product view gives the same values for all six group/period combinations (e.g. 185 gap squares and 15,005 records for Amphibians, 2015 onward), with no missing square shapes.
- The dashboard's "Possible gap squares" card shows **185** (with 482 squares and 15,005 records) for Amphibians, 2015 onward (observed 2026-12-10).

The full build and its checks are in [`docs/p2-build.md`](p2-build.md) (P2 and P3).

## Freshness and refresh

| Item | Value |
|---|---|
| Data version | GBIF snapshot last modified **2026-11-02** (shown on the dashboard) |
| Loaded into this project | 2026-11-16 |
| Product view built | 2026-12-11 (UTC; `product_built_date` in `srv.product_meta`) |
| How often the source changes | GBIF refreshes the BigQuery public table about monthly; older versions are not kept |
| Dashboard cache | Looker Studio caches BigQuery results for up to 12 hours by default; **View → Refresh data** forces a reload |

**To refresh to a newer GBIF snapshot**, follow the run order in [`docs/p2-build.md`](p2-build.md) section 4, then:
1. [`02_ingest.sql`](../sql/02_ingest.sql) R0b–R5: rescans the GBIF table (about 450 GB of the 1 TB monthly free query allowance; run once).
2. [`03_curate.sql`](../sql/03_curate.sql) C00–C6.
3. [`05_serve.sql`](../sql/05_serve.sql) S1–S2.
4. [`08_product.sql`](../sql/08_product.sql) D0–D2.

The dashboard needs no change: it reads the view, which picks up the rebuilt tables. Compare the new D2 result with the old one before relying on it.

## What to watch out for

- **Records, not animals.** Birds have over 17 million records (mostly from eBird birdwatchers) against about 15,000 for amphibians since 2015. Gaps for amphibians and reptiles are far more common partly because fewer people record them.
- **Border squares** remain over-represented among gaps even after area adjustment (P2 check A2: 34% of amphibian gaps are border squares, against 26% of all squares).
- **Older period.** Before 2015, few records exist for amphibians and reptiles, so most squares are gaps (329 and 361 of 482). That says more about past recording than about the animals.
- **Choose one group and one period** before reading any number. The dashboard opens with no selection and shows mixed totals until you do (see *Known open issue*).
- **Table expiry (sandbox).** This project runs in the free BigQuery sandbox. The `raw` and `cur` tables are deleted automatically on 2027-01-15 and 2027-01-24; the dashboard's own tables were made permanent (see below), so the dashboard keeps working, but a refresh after those dates starts from a full rebuild.

## Delivery limitation found and handled

**Evidence.** A metadata check ([`08_product.sql`](../sql/08_product.sql) D3, run 2026-12-03) showed the project's tables will be deleted automatically: `raw` tables on **2027-01-15** and `cur` tables on **2027-01-24**. The first version of the product view read the data date from `raw.load_log`, so the **dashboard would have broken on 2027-01-15** even though its main table lasts longer.

**Changes.**
1. The data dates were copied into a one-row table in the Serving dataset (`srv.product_meta`, D0), and the view (D1) was changed to read **only `srv` objects**, so the `raw` expiry can no longer break the dashboard.
2. Extending the expiry was tested first: setting the Serving table's expiry 60 days ahead worked (D3 then showed `srv.cell_class_period_density` expiring 2027-02-02), but it only postpones deletion. D3 also showed that the `srv` dataset applies **no default expiry** (the view `srv.v_gap_map` never had one), unlike `raw` and `cur`.
3. So the expiry was **removed** from both `srv` tables (D4: `ALTER TABLE … SET OPTIONS (expiration_timestamp = NULL)`).

**Validation (2026-12-10).**
- D5 lists expiry dates in `srv`: **no rows**. The Serving table, `product_meta` and the dashboard view have no deletion date.
- `srv.product_meta` holds the expected dates: GBIF snapshot 2026-11-02, loaded 2026-11-16, product built 2026-12-11 (UTC).
- D2 returned the same values as the checked Serving numbers (185 gap squares and 15,005 records for Amphibians, 2015 onward).
- With Amphibians and 2015 onward selected, the dashboard shows **482 / 185 / 15,005** (squares / possible-gap squares / records).

**What remains.** `raw` and `cur` are still deleted on 2027-01-15 and 2027-01-24. The dashboard keeps working after that, but **refreshing** the data then requires rebuilding from step 1 of the refresh steps, which rescans the GBIF source (~450 GB).

## A second delivery check: the filters

While building the dashboard, the first version used plain tables of animal groups and periods instead of drop-down filters, so nothing was filtered. The cards showed **1,365** possible-gap squares and **19,807,240** records, and the map's color scale ran **0–12**. Those are the six group/period results added together (185 + 329 + 136 + 140 + 214 + 361 = 1,365), and each square's level (0–2) added over six rows. Replacing the tables with drop-down filters and coloring the map by the **maximum** level gave the checked values (482 / 185 / 15,005) and a 0–2 scale **once one group and one period are selected**.

### Known open issue: no default selection

**What happens.** In the shared report, the drop-downs open **empty**. Selections made in Edit mode, and a default value, did not persist for viewers in my attempts. So a viewer who opens the link sees the mixed totals above (1,365 / 19,807,240) until they pick one animal group and one period.

**Why it matters.** Those opening numbers are not meaningful for any coordinator decision, and a viewer who does not notice the filters could misread them.

**Current workaround.** The dashboard text and this guide tell the viewer to choose one group and one period first.

**What would fix it (next step).** Remove the dependence on drop-down defaults by giving each group/period combination its own report page with the filter fixed at page level (six pages shown as tabs, opening on "Amphibians · 2015 onward"). Alternatively, add a combined `animal_group · period` field and set it as a required single selection, or share a report link with URL parameters that preset the filters. I did not complete this before submission.

## Access

Step 1 of P4 (setting up three access levels) was not required: my A07 C6 rating is Advanced, so the P4 C6 criterion is N/A.

| Who | What they get |
|---|---|
| john.chandler@gmail.com | **Viewer** of the Looker Studio dashboard (shared by invitation) |
| Dashboard viewers | See the dashboard through the owner's data credentials; they do not need BigQuery access |
| Owner (me) | The BigQuery project `fiery-monitor-508317-a8` and the Looker Studio report |

No credentials or source data are stored in this repository (see `.gitignore`).

## Accountability and AI use

I am responsible for the data, the gap rule and the claims in this product.

| What | How it was checked |
|---|---|
| Claude (Anthropic) drafted `08_product.sql`, the dashboard build guide and this note, from my P0–P3 work and BigQuery results. | I ran each statement and compared the product view with the checked Serving numbers (D2 = P3 check). I built the dashboard myself, following the guide, and confirmed its card values for Amphibians, 2015 onward. The expiry finding came from my own D3 runs; the fix was checked with D5 (no expiry left in `srv`) and by rerunning D2. |
