"""Checks on the source data and on the prepared tables."""
import pytest


@pytest.mark.parametrize("table, key", [
    ("raw_orders", "order_id"), ("raw_customers", "customer_id"), ("raw_sellers", "seller_id"), ("raw_products", "product_id"),
    ("raw_items", "(order_id, order_item_id)"), ("raw_payments", "(order_id, payment_sequential)"), ("raw_reviews", "(review_id, order_id)"),
    ("fact_orders", "order_id"), ("fact_order_items", "(order_id, order_item_id)"),
    ("dim_seller", "seller_id"), ("dim_seller", "seller"), ("dim_category", "category_key"), ("dim_category", "category"), ("dim_state", "state_code"),
])
def test_key_is_unique(rows, table, key):
    assert rows(f"SELECT count(*) - count(DISTINCT {key}) FROM {table}") == [(0,)]


@pytest.mark.parametrize("child, column, parent, key", [
    ("raw_items", "order_id", "raw_orders", "order_id"), ("raw_items", "seller_id", "raw_sellers", "seller_id"),
    ("raw_items", "product_id", "raw_products", "product_id"), ("raw_reviews", "order_id", "raw_orders", "order_id"),
    ("raw_orders", "customer_id", "raw_customers", "customer_id"), ("fact_orders", "state_code", "dim_state", "state_code"),
    ("fact_order_items", "category_key", "dim_category", "category_key"),
])
def test_every_reference_exists(rows, child, column, parent, key):
    assert rows(f"SELECT count(*) FROM {child} c WHERE NOT EXISTS (FROM {parent} p WHERE p.{key} = c.{column})") == [(0,)]


def test_required_values_are_present(rows):
    assert rows("""SELECT count(*) FROM raw_orders WHERE order_id IS NULL OR customer_id IS NULL OR order_status IS NULL
                   OR order_purchase_timestamp IS NULL OR order_estimated_delivery_date IS NULL""") == [(0,)]


def test_order_status_has_only_known_values(rows):
    assert {r[0] for r in rows("SELECT DISTINCT order_status FROM raw_orders")} == {
        "created", "approved", "invoiced", "processing", "shipped", "delivered", "canceled", "unavailable"}


def test_review_scores_are_1_to_5(rows):
    assert rows("SELECT count(*) FROM raw_reviews WHERE review_score NOT IN ('1', '2', '3', '4', '5')") == [(0,)]


def test_known_source_issues_have_not_changed(rows):
    """A new version of the source would change these counts, and the documentation with them."""
    found = dict(rows("SELECT test, occurrences FROM dq_summary"))
    assert found["Delivered orders without a delivery date"] == 8
    assert found["Orders without items"] == 775
    assert found["Orders with more than one review"] == 547
    assert found["Carrier handover before approval"] == 1359
    assert found["Delivery before carrier handover"] == 23
    assert found["Delivery before purchase"] == 0


def test_no_order_is_lost_or_multiplied(rows):
    assert rows("SELECT (SELECT count(*) FROM fact_orders), (SELECT count(*) FROM raw_orders)") == [(99441, 99441)]


def test_item_and_freight_value_are_not_inflated(rows):
    (prepared, raw), = rows("""SELECT (SELECT sum(price + freight) FROM fact_order_items),
        (SELECT sum(price::DECIMAL(12, 2) + freight_value::DECIMAL(12, 2)) FROM raw_items)""")
    assert prepared == raw


def test_a_direct_join_would_inflate_orders(rows):
    """Shows that the risk in AC-005 is real, so the pre-aggregation is needed."""
    (orders, joined), = rows("SELECT orders, rows_after_direct_item_join FROM dq_join_inflation")
    assert joined > orders


def test_stage_durations_are_never_negative_and_add_up(rows):
    assert rows("""SELECT count(*) FROM fact_orders WHERE stage_check = 'Valid'
                   AND (least(approval_days, handling_days, transit_days) < 0
                        OR abs(approval_days + handling_days + transit_days - delivery_days) > 1e-9)""") == [(0,)]


def test_only_august_2018_is_materially_affected_by_the_cutoff(rows):
    assert [str(r[0]) for r in rows("""SELECT purchase_month FROM dq_cutoff_effect
        WHERE share_promised_after_cutoff > 0.05 AND total_orders >= 100""")] == ["2018-08-01"]


def test_trend_months_have_enough_orders(rows):
    assert rows("SELECT min(total_orders) FROM kpi_monthly WHERE purchase_month BETWEEN '2017-01-01' AND '2018-08-01'")[0][0] >= 500
