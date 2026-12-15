# How the dashboard is built (Looker Studio)

This is the exact procedure used to build the P4 dashboard, so it can be rebuilt. It reads one BigQuery view, `fiery-monitor-508317-a8.srv.v_gap_map`, created by [`sql/08_product.sql`](../sql/08_product.sql) D1.

**Before you start:** run [`sql/08_product.sql`](../sql/08_product.sql) **D1** (creates the view) and **D2** (checks it) in BigQuery.

## 1. Create the report and connect the data

1. Go to [lookerstudio.google.com](https://lookerstudio.google.com), signed in with the Google account that owns the BigQuery project.
2. Click **Create → Report**.
3. In **Add data to report**, choose **BigQuery**. Authorize if asked.
4. Choose **My Projects → fiery-monitor-508317-a8 → srv → v_gap_map**, then **Add**, then **Add to report**.
5. Delete the table Looker Studio adds automatically (click it, press Delete).
6. Click the report name (top left, "Untitled Report") and rename it **Minnesota Wildlife Survey Gap Finder**.

## 2. Add the two filters (single-select)

The map shows one square per location, so **exactly one animal group and one period** must be selected. Otherwise a square's counts from several groups or periods would be added together.

1. **Add a control → Drop-down list.** Place it top left. (Use a *control*, not a table: a table of groups does not filter anything, and the cards then add up all six group/period combinations.)
   - **Control field:** `animal_group`
   - **Default selection:** `Amphibians`
   - **STYLE tab:** turn **off** "Multiple selections" (single select) and turn off "Show 'Select all' option" if shown.
2. **Add a control → Drop-down list** again, next to it.
   - **Control field:** `period`
   - **Default selection:** `2015 onward`
   - **STYLE tab:** single select, as above.

> **Note (2026-12-14):** in this report the default selections did not persist for viewers; the shared dashboard opens with both drop-downs empty. See *Known open issue* in [`p4-product.md`](p4-product.md) for the effect and the planned fix (one page per group/period with page-level filters).

## 3. Add the map

1. **Add a chart → Google Maps → Filled map.** Make it large (most of the page).
2. **SETUP tab:**
   - **Location:** `cell_key` (unique ID of each square)
   - **Geospatial field:** `square_shape`
   - **Color metric:** `gap_level`, aggregation **Max**
   - **Tooltip:** `gap_status`
3. **STYLE tab → Filled Area Layer:**
   - Color: low (0) = light grey, middle (1) = orange, high (2) = red.
   - Opacity around 70%, border color white.
4. Click a square to check: the tooltip should show its gap status.

## 4. Add the summary numbers (scorecards)

Add three **Scorecard** charts above or beside the map (**Add a chart → Scorecard**):

| Scorecard | Metric | Aggregation | Rename to |
|---|---|---|---|
| 1 | `gap_square` | Sum | Possible-gap squares |
| 2 | `record_count` | Sum | Records |
| 3 | `cell_key` | Count Distinct | Squares in Minnesota |

To rename a card: in SETUP, hover over the left edge of the metric chip and click the pencil; or rename the field once under **Resource → Manage added data sources → Edit**; or tick **Hide metric name** (STYLE) and add a text box as the label.

With Amphibians and 2015 onward selected, they should read **185**, **15,005** and **482**.

## 5. Add the list of gap squares

1. **Add a chart → Table.**
2. **Dimensions:** `cell_key`, `center_latlon`, `gap_status`, `border`
3. **Metrics:** `record_count` (Sum), `records_per_100km2` (Sum)
4. **Filter** (SETUP tab → Add a filter → Create a filter): Include `gap_square` Equal to `1`. Name it "Gap squares only".
5. **Sort:** `records_per_100km2` ascending.

## 6. Add the explanation text

Add **Text** boxes (**Insert → Text**) with these contents:

- **Title:** Minnesota Wildlife Survey Gap Finder
- **Who and what:** For survey coordinators planning field surveys. Shows which areas of Minnesota have few or no wildlife records for the selected animal group and period, as candidates for new surveys.
- **How to read it:** Minnesota is divided into 482 squares of about 28 × 19 km. Red = no records. Orange = few records (lowest quarter by records per 100 km² of in-state area). Grey = recorded.
- **Caution:** Shows where people have recorded animals, not how many animals live there. A gap may mean few observers. Border squares are partly outside Minnesota; read their gaps with care.
- **Data date:** add a **Scorecard** with metric `gbif_snapshot_date` (aggregation Max) labelled "GBIF data snapshot".
- **Source:** GBIF occurrence data via BigQuery public datasets. Code and documentation: https://github.com/Stephenrobs2003/SEIS-732

## 7. Share

1. Click **Share** (top right).
2. Add **john.chandler@gmail.com** as **Viewer**.
3. Check **Data credentials**: **Resource → Manage added data sources → Edit** shows **Owner's credentials**. This lets viewers see the dashboard without their own BigQuery access.
4. Copy the report link (**View** mode) for the README and Canvas.

## 8. Check it

With **Amphibians** and **2015 onward** selected, the scorecards should show **185 / 15,005 / 482**, matching the Serving number checked in P3. Then switch to another group and period and confirm the map and numbers change.
