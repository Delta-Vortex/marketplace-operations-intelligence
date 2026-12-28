# Validation

## Approach

| | Power BI report | SQL check |
|---|---|---|
| Input | Original CSV files | Original CSV files |
| Preparation | Power Query | `sql/01_prepare.sql` |
| Calculation | DAX | `sql/02_kpis.sql` |

The two sides share the written [business rules](business_rules.md) and nothing else.

## Reconciliation result

**25,603 of 25,603 figures match.** Every measure shown in the report is included.

| Selection | Figures | Matching |
|---|---:|---:|
| All data | 52 | 52 |
| Each of 26 months | 1,352 | 1,352 |
| January to July 2017 and 2018 | 104 | 104 |
| Each of 27 states and 5 regions | 1,664 | 1,664 |
| Each of 74 categories | 3,848 | 3,848 |
| 12 filter selections (below) | 624 | 624 |
| Six measures for each of 2,970 sellers with deliveries | 17,820 | 17,820 |
| Chart and table groups (outcome, delay, dispatch, review timing, status, timestamps) | 139 | 139 |

How values are compared:

- **Counts and amounts** must be equal.
- **Averages, percentiles, rates and expected orders** may differ by 0.000000001.
- **A blank count** equals zero. Any other measure must be blank exactly when SQL has no result.

The comparison was also tested with four planted errors: one extra late order, a rate changed by 0.01 percentage points, a zero in place of a blank, and a missing row. All four were reported.

Evidence: [`powerbi_export.tsv`](../validation/powerbi_export.tsv), [`reconciliation.csv`](../validation/reconciliation.csv) and [`sql_results`](../validation/sql_results).

## Filter tests

All 52 measures were compared with SQL for each selection. The first six were also selected by hand in the live report.

| Selection | Deliveries | Late rate | Negative reviews | Result | Screenshot |
|---|---:|---:|---:|---|---|
| Rio de Janeiro | 12,350 | 12.1% | 20.7% | Pass | [View](images/filter_tests/1_rio_de_janeiro.png) |
| Rio de Janeiro, February and March 2018 | 1,743 | 34.3% | 38.3% | Pass | [View](images/filter_tests/2_rio_de_janeiro_feb_mar_2018.png) |
| March 2018 | 7,003 | 19.0% | 22.8% | Pass | [View](images/filter_tests/3_march_2018.png) |
| Office furniture | 1,254 | 8.1% | 22.6% | Pass | [View](images/filter_tests/4_office_furniture.png) |
| Northeast, Health beauty | 1,054 | 15.9% | 17.7% | Pass | [View](images/filter_tests/5_northeast_health_beauty.png) |
| Seller 06a2c3af | 389 | 19.0% | 16.8% | Pass | [View](images/filter_tests/6_seller_06a2c3af.png) |
| August 2018 | | | | Pass | |
| Northeast | | | | Pass | |
| Seller 4a3ca931, November 2017 | | | | Pass | |
| Seller 4a3ca931, Bed bath table | | | | Pass | |
| São Paulo, Watches gifts, January and June 2018 | | | | Pass | |
| Roraima, Seller 06a2c3af | 0 | Blank | Blank | Pass: no orders | |

## Faults found and fixed

| Fault | Fix |
|---|---|
| Counts of zero were shown as "(Blank)" on cards | Counts are 0 when the selection has orders |
| The seller list was too long to use and cut off the IDs | Search box added to the seller and category filters |
| Labels were missing on the monthly late rate chart | Chart type and label size changed |

No figure was wrong in any of these cases. The reconciliation was repeated on the final model.

## Automated tests

`python -m pytest` runs 65 checks:

- **Source and prepared data:** unique keys, valid references, allowed values, known issue counts, and no inflation of orders or amounts.
- **KPIs:** the 12 required KPIs are recalculated in plain Python from the raw files, without the project's SQL. Six filter selections are checked against separate queries.
- **Power BI files:** every field used by a visual exists, every page has the five filters, every displayed measure is in the reconciliation, and no visuals overlap.

## Refresh test

The report was opened without data and refreshed from the original files. The headline figures were the same after every refresh.

## Repeat the reconciliation

1. Run `python scripts/run_pipeline.py`.
2. Open the report, refresh it, then open **DAX query view**.
3. Run the query **Reconciliation export**, then choose **Copy > Entire table**.
4. Paste into an empty text file and save it as `validation/powerbi_export.tsv`.
5. Run `python scripts/reconcile.py`.

## What this does not prove

- **Not every filter combination is tested.**
- **Chart drawing is checked by eye.** The reconciliation covers the values behind the visuals.
- **A match does not make the rules right.** It shows that both sides apply the same rules in the same way.
