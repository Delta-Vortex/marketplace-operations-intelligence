"""Compare the figures shown in the report with independent SQL results.

Input: validation/powerbi_export.tsv, the result of the DAX query
"Reconciliation export" copied from Power BI Desktop (see docs/validation.md).

How values are compared:
- Counts and amounts must be equal.
- Averages, percentiles, rates and expected orders may differ by 0.000000001 (floating point).
- A blank count in Power BI equals zero in SQL. For every other measure, Power BI must be blank
  exactly when SQL has no result.
The script fails on any difference, missing item or extra item.
"""
import csv
import sys
from decimal import Decimal
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
EXPORT = ROOT / "validation" / "powerbi_export.tsv"
REPORT = ROOT / "validation" / "reconciliation.csv"
DATABASE = ROOT / "data" / "marketplace.duckdb"
TOLERANCE = Decimal("0.000000001")

COUNTS = {"total_orders", "delivered_orders", "cancelled_orders", "unavailable_orders", "overdue_orders", "measured_deliveries",
          "late_orders", "on_time_orders", "stage_orders", "late_dispatch_orders", "reviewed_orders", "negative_reviews",
          "neutral_reviews", "positive_reviews", "order_items", "item_value", "freight_value", "orders_without_items",
          "delivered_without_date", "out_of_sequence_orders", "missing_stage_orders", "multi_seller_orders", "multi_review_orders"}
STATUS = "CASE order_status WHEN 'canceled' THEN 'Cancelled' ELSE upper(left(order_status, 1)) || substr(order_status, 2) END"
OUTCOME = "CASE WHEN NOT is_measured THEN 'Not measured' WHEN is_late THEN 'Late' ELSE 'On time' END"
BAND = """CASE WHEN NOT is_measured THEN 'Not measured' WHEN delay_days <= -10 THEN '10+ days early' WHEN delay_days < 0 THEN '1-9 days early'
          WHEN delay_days = 0 THEN 'On promised day' WHEN delay_days <= 3 THEN '1-3 days late' WHEN delay_days <= 7 THEN '4-7 days late'
          WHEN delay_days <= 14 THEN '8-14 days late' ELSE '15+ days late' END"""
MEASURE_SQL = {
    "total_orders": "count(*)", "measured_deliveries": "count(*) FILTER (is_measured)", "late_orders": "count(*) FILTER (is_late)",
    "late_rate": "count(*) FILTER (is_late) / nullif(count(*) FILTER (is_measured), 0)::DOUBLE",
    "overdue_orders": "count(*) FILTER (is_overdue)", "reviewed_orders": "count(review_score)", "average_review_score": "avg(review_score)",
    "negative_review_rate": "count(*) FILTER (review_score <= 2) / nullif(count(review_score), 0)::DOUBLE",
    "neutral_review_rate": "count(*) FILTER (review_score = 3) / nullif(count(review_score), 0)::DOUBLE",
    "positive_review_rate": "count(*) FILTER (review_score >= 4) / nullif(count(review_score), 0)::DOUBLE",
    "average_approval_days": "avg(approval_days)", "average_handling_days": "avg(handling_days)", "average_transit_days": "avg(transit_days)",
    "median_handling_days": "median(handling_days)", "median_transit_days": "median(transit_days)",
}
GROUPS = {
    "outcome": (OUTCOME, ["total_orders", "average_approval_days", "average_handling_days", "average_transit_days", "median_handling_days",
                          "median_transit_days", "reviewed_orders", "average_review_score", "negative_review_rate", "neutral_review_rate",
                          "positive_review_rate"]),
    "delay band": (BAND, ["measured_deliveries", "reviewed_orders", "average_review_score", "negative_review_rate"]),
    "dispatch": ("dispatch_outcome", ["measured_deliveries", "late_orders", "late_rate"]),
    "review timing": (f"{OUTCOME} || '|' || review_timing", ["reviewed_orders", "average_review_score", "negative_review_rate"]),
    "status": (STATUS, ["total_orders", "overdue_orders", "reviewed_orders", "average_review_score", "negative_review_rate"]),
    "stage check": ("stage_check", ["total_orders"]),
}
SELLER_MEASURES = ["measured_deliveries", "late_orders", "late_rate", "excess_late_orders", "late_dispatch_rate", "negative_review_rate"]


def selections(con) -> dict:
    """Scope name -> (months, states, categories, sellers)."""
    states = dict(con.execute("SELECT region, list(state_code) FROM dim_state GROUP BY 1").fetchall())
    category_names = [r[0] for r in con.execute("SELECT category FROM dim_category ORDER BY 1").fetchall()]
    seller = {name: con.execute("SELECT seller_id FROM dim_seller WHERE seller = ?", [name]).fetchall()[0][0]
              for name in ("Seller 06a2c3af", "Seller 4a3ca931")}
    northeast = states["Northeast"]
    return {
        "all data": (None, None, None, None),
        "filter: Rio de Janeiro": (None, ["RJ"], None, None),
        "filter: March 2018": (["2018-03-01"], None, None, None),
        "filter: August 2018": (["2018-08-01"], None, None, None),
        "filter: Northeast": (None, northeast, None, None),
        "filter: Office furniture": (None, None, ["Office furniture"], None),
        "filter: Seller 06a2c3af": (None, None, None, [seller["Seller 06a2c3af"]]),
        "filter: Rio de Janeiro, February and March 2018": (["2018-02-01", "2018-03-01"], ["RJ"], None, None),
        "filter: Northeast, Health beauty": (None, northeast, ["Health beauty"], None),
        "filter: Seller 4a3ca931, November 2017": (["2017-11-01"], None, None, [seller["Seller 4a3ca931"]]),
        "filter: Seller 4a3ca931, Bed bath table": (None, None, ["Bed bath table"], [seller["Seller 4a3ca931"]]),
        "filter: Sao Paulo, Watches gifts, January and June 2018": (["2018-01-01", "2018-06-01"], ["SP"], ["Watches gifts"], None),
        "filter: Roraima, Seller 06a2c3af (no orders)": (None, ["RR"], None, [seller["Seller 06a2c3af"]]),
        **{f"period: Jan-Jul {y}": ([f"{y}-{m:02}-01" for m in range(1, 8)], None, None, None) for y in (2017, 2018)},
        **{f"month: {y}-{m:02}-01": ([f"{y}-{m:02}-01"], None, None, None)
           for y in (2016, 2017, 2018) for m in range(1, 13) if (2016, 9) <= (y, m) <= (2018, 10)},
        **{f"region: {r}": (None, codes, None, None) for r, codes in states.items()},
        **{f"state: {code}": (None, [code], None, None) for codes in states.values() for code in codes},
        **{f"category: {c}": (None, None, [c], None) for c in category_names},
    }


def sql_results(con) -> dict:
    out = {}
    for scope, parameters in selections(con).items():
        cursor = con.execute("SELECT * FROM report_measures(?::DATE[], ?::VARCHAR[], ?::VARCHAR[], ?::VARCHAR[])", list(parameters))
        names = [d[0] for d in cursor.description]
        row = dict(zip(names, cursor.fetchall()[0]))
        ranked = (row["measured_deliveries"] or 0) >= 50
        row["excess_late_orders_ranked"] = row["excess_late_orders"] if ranked else None
        out.update({(scope, name): value for name, value in row.items()})
    for name in SELLER_MEASURES:
        out.update({(f"seller: {name}", member): value for member, value in
                    con.execute(f"SELECT member, {name} FROM kpi_sellers WHERE measured_deliveries > 0").fetchall()})
    for group, (expression, names) in GROUPS.items():
        for name in names:
            out.update({(f"{group}: {name}", member): value for member, value in
                        con.execute(f"SELECT {expression}, {MEASURE_SQL[name]} FROM fact_orders GROUP BY 1").fetchall()})
    return out


def powerbi_results(path: Path) -> dict:
    with path.open(encoding="utf-8-sig", newline="") as handle:
        rows = [row for row in csv.reader(handle, delimiter="\t") if row][1:]
    out = {}
    for scope, item, value in rows:
        if (scope, item) in out:
            raise SystemExit(f"Duplicate item in the Power BI export: {(scope, item)}")
        out[(scope, item)] = None if value == "BLANK" else Decimal(value)
    return out


def measure_name(key) -> str:
    scope, item = key
    area, _, rest = scope.partition(": ")
    return rest if area == "seller" or area in GROUPS else item


def matches(measure, sql, pbi) -> bool:
    if measure in COUNTS:
        return Decimal(str(sql or 0)) == (pbi or 0)
    if sql is None or pbi is None:
        return sql is None and pbi is None
    return abs(Decimal(str(sql)) - pbi) <= TOLERANCE


def compare(sql: dict, pbi: dict):
    summary, problems = {}, []
    for key in sorted(sql.keys() | pbi.keys()):
        ok = key in sql and key in pbi and matches(measure_name(key), sql[key], pbi[key])
        area = key[0] if key[0].startswith(("all", "filter", "period")) else key[0].split(":")[0]
        checked, passed = summary.get(area, (0, 0))
        summary[area] = (checked + 1, passed + ok)
        if not ok:
            problems.append((*key, "SQL:", sql.get(key, "missing"), "Power BI:", pbi.get(key, "missing")))
    return summary, problems


def main() -> None:
    con = duckdb.connect(str(DATABASE), read_only=True)
    sql = sql_results(con)
    if "--sql-only" in sys.argv:
        print(f"{len(sql)} SQL figures ready to compare")
        return
    summary, problems = compare(sql, powerbi_results(EXPORT))
    with REPORT.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(["area", "figures_compared", "figures_matching"])
        writer.writerows([area, *values] for area, values in summary.items())
    for area, (checked, passed) in summary.items():
        print(f"{area:62}{passed:>7} of {checked}")
    for problem in problems[:25]:
        print("DIFFERENCE", *problem)
    if problems:
        raise SystemExit(f"{len(problems)} differences")
    print(f"All {len(sql)} figures match.")


if __name__ == "__main__":
    main()
