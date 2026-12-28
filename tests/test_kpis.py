"""KPI checks. Expected values are recalculated in plain Python from the raw CSV files, without the project's SQL."""
import csv
from collections import defaultdict
from datetime import date, datetime
from statistics import mean, median

import pytest

from conftest import ROOT

RAW = ROOT / "data" / "raw"


def read(name):
    with (RAW / name).open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def stamp(value):
    return datetime.fromisoformat(value) if value else None


@pytest.fixture(scope="module")
def expected():
    orders = read("olist_orders_dataset.csv")
    delivered = [o for o in orders if o["order_status"] == "delivered" and o["order_delivered_customer_date"]]
    delays = [(stamp(o["order_delivered_customer_date"]).date() - stamp(o["order_estimated_delivery_date"]).date()).days for o in delivered]
    days = sorted((stamp(o["order_delivered_customer_date"]) - stamp(o["order_purchase_timestamp"])).total_seconds() / 86400 for o in delivered)
    late = [d for d in delays if d > 0]
    reviews = defaultdict(list)
    for r in read("olist_order_reviews_dataset.csv"):
        reviews[r["order_id"]].append((r["review_answer_timestamp"], r["review_creation_date"], r["review_id"], int(r["review_score"])))
    scores = [max(found)[3] for found in reviews.values()]
    position = 0.9 * (len(days) - 1)
    low = int(position)
    return {
        "total_orders": len(orders),
        "delivered_orders": sum(o["order_status"] == "delivered" for o in orders),
        "cancelled_orders": sum(o["order_status"] == "canceled" for o in orders),
        "cancellation_rate": sum(o["order_status"] == "canceled" for o in orders) / len(orders),
        "on_time_rate": 1 - len(late) / len(delivered),
        "late_rate": len(late) / len(delivered),
        "average_delivery_days": mean(days),
        "median_delivery_days": median(days),
        "p90_delivery_days": days[low] + (position - low) * (days[low + 1] - days[low]),
        "average_delay_days": mean(late),
        "average_review_score": mean(scores),
        "negative_review_rate": sum(s <= 2 for s in scores) / len(scores),
    }


@pytest.mark.parametrize("kpi", ["total_orders", "delivered_orders", "cancelled_orders", "cancellation_rate", "on_time_rate", "late_rate",
                                 "average_delivery_days", "median_delivery_days", "p90_delivery_days", "average_delay_days",
                                 "average_review_score", "negative_review_rate"])
def test_required_kpi_matches_a_plain_python_calculation(rows, expected, kpi):
    assert rows(f"SELECT {kpi} FROM kpi_headline")[0][0] == pytest.approx(expected[kpi], abs=1e-9)


def test_approved_year_comparison(rows):
    """Figures approved by the manager on 28 December 2026. January-July is the primary comparison."""
    found = {r[0]: tuple(round(v, d) for v, d in zip(r[1:], (4, 1, 1))) for r in rows(
        "SELECT period, late_rate, median_delivery_days, average_promised_days FROM an_year_comparison")}
    assert found["Jan-Jul 2017"][0] == 0.0363
    assert found["Jan-Jul 2018"][0] == 0.0794
    assert found["Jan-Aug 2017"] == (0.035, 10.4, 26.0)
    assert found["Jan-Aug 2018"] == (0.0773, 9.5, 23.4)


def test_august_2018_qualification(rows):
    assert rows("""SELECT round(late_rate, 4), round(late_rate_due_by_cutoff, 4) FROM dq_cutoff_effect
                   WHERE purchase_month = '2018-08-01'""") == [(0.0619, 0.0888)]
    # Orders promised after the cutoff: all, measured deliveries, late, cancelled
    assert rows("""SELECT count(*), count(*) FILTER (is_measured), count(*) FILTER (is_late), count(*) FILTER (order_status = 'canceled')
                   FROM fact_orders WHERE promised_date > DATE '2018-08-31'""") == [(2064, 1998, 0, 62)]


def test_delivery_on_the_promised_day_is_on_time(rows):
    assert rows("SELECT count(*), count(*) FILTER (is_late) FROM fact_orders WHERE delay_days = 0") == [(1292, 0)]


def test_rates_use_the_documented_denominators(rows):
    (on_time, late, negative, neutral, positive), = rows("""SELECT on_time_rate, late_rate, negative_review_rate, neutral_review_rate,
        positive_review_rate FROM kpi_headline""")
    assert on_time + late == pytest.approx(1)
    assert negative + neutral + positive == pytest.approx(1)


def test_overdue_orders_were_promised_before_the_cutoff_with_no_delivery_recorded(rows):
    assert rows("SELECT count(*) FROM fact_orders WHERE is_overdue") == [(1725,)]
    assert rows("""SELECT count(*) FROM fact_orders WHERE is_overdue AND
                   (delivered_at IS NOT NULL OR order_status IN ('delivered', 'canceled', 'unavailable') OR promised_date >= DATE '2018-08-31')""") == [(0,)]
    # Not a strict snapshot: these were also overdue on 31 August, but their later delivery is recorded
    assert rows("""SELECT count(*), count(*) FILTER (is_overdue) FROM fact_orders
                   WHERE promised_date < DATE '2018-08-31' AND delivered_at::DATE > DATE '2018-08-31'""") == [(59, 0)]


def test_monthly_and_state_totals_add_up_to_the_headline(rows):
    headline = rows("SELECT total_orders, measured_deliveries, late_orders FROM kpi_headline")
    for view in ("kpi_monthly", "kpi_states"):
        assert rows(f"SELECT sum(total_orders)::BIGINT, sum(measured_deliveries)::BIGINT, sum(late_orders)::BIGINT FROM {view}") == headline


def test_excess_late_orders_cancel_out_across_states(rows):
    assert rows("SELECT sum(excess_late_orders) FROM kpi_states")[0][0] == pytest.approx(0, abs=1e-6)


@pytest.mark.parametrize("view", ["kpi_sellers", "kpi_categories", "kpi_states"])
def test_small_members_are_not_ranked(rows, view):
    assert rows(f"SELECT count(*) FROM {view} WHERE ranked AND measured_deliveries < 50") == [(0,)]


def test_multi_seller_order_counts_once_per_seller_and_once_in_total(rows):
    (per_seller, with_items, extra), = rows("""SELECT (SELECT sum(total_orders)::BIGINT FROM kpi_sellers),
        (SELECT count(*) FROM fact_orders WHERE item_count > 0), (SELECT sum(seller_count - 1)::BIGINT FROM fact_orders WHERE seller_count > 1)""")
    assert per_seller == with_items + extra


# Filter scenarios: the reusable measure macro against a direct query with its own conditions
SCENARIOS = {
    "state": ("NULL, ['RJ'], NULL, NULL", "state_code = 'RJ'"),
    "month": ("[DATE '2018-03-01'], NULL, NULL, NULL", "purchase_date BETWEEN '2018-03-01' AND '2018-03-31'"),
    "separate months": ("[DATE '2017-11-01', DATE '2018-03-01'], NULL, NULL, NULL",
                        "purchase_date BETWEEN '2017-11-01' AND '2017-11-30' OR purchase_date BETWEEN '2018-03-01' AND '2018-03-31'"),
    "category": ("NULL, NULL, ['Office furniture'], NULL",
                 "order_id IN (SELECT order_id FROM raw_items JOIN raw_products USING (product_id) WHERE product_category_name = 'moveis_escritorio')"),
    "seller": ("NULL, NULL, NULL, ['06a2c3af7b3aee5d69171b0e14f0ee87']",
               "order_id IN (SELECT order_id FROM raw_items WHERE seller_id = '06a2c3af7b3aee5d69171b0e14f0ee87')"),
    "state, month and category": ("[DATE '2018-02-01'], ['RJ'], ['Health beauty'], NULL",
        """state_code = 'RJ' AND purchase_date BETWEEN '2018-02-01' AND '2018-02-28' AND order_id IN
           (SELECT order_id FROM raw_items JOIN raw_products USING (product_id) WHERE product_category_name = 'beleza_saude')"""),
}


@pytest.mark.parametrize("name", SCENARIOS)
def test_filter_scenario(rows, name):
    arguments, condition = SCENARIOS[name]
    macro = rows(f"SELECT total_orders, late_orders, median_delivery_days, negative_reviews FROM report_measures({arguments})")
    direct = rows(f"""SELECT count(*), count(*) FILTER (is_late), median(delivery_days), count(*) FILTER (review_score <= 2)
                      FROM fact_orders WHERE {condition}""")
    assert macro == direct and macro[0][0] > 0
