-- KPI definitions, written once and reused for every selection. NULL means "no filter".
-- Category and seller filters select orders with at least one matching item. Each order still counts once.
CREATE OR REPLACE MACRO report_measures(p_months, p_states, p_categories, p_sellers) AS TABLE
WITH items AS (
    SELECT i.* FROM fact_order_items i JOIN dim_category c USING (category_key)
    WHERE (p_categories IS NULL OR list_contains(p_categories, c.category))
      AND (p_sellers IS NULL OR list_contains(p_sellers, i.seller_id))
), orders AS (
    SELECT o.*, dispatch_outcome <> 'Not known' AS dispatch_known FROM fact_orders o
    WHERE (p_months IS NULL OR list_contains(p_months, o.purchase_month))
      AND (p_states IS NULL OR list_contains(p_states, o.state_code))
      AND ((p_categories IS NULL AND p_sellers IS NULL) OR o.order_id IN (SELECT order_id FROM items))
), item_values AS (
    SELECT count(*) AS order_items, sum(price) AS item_value, sum(freight) AS freight_value
    FROM items WHERE order_id IN (SELECT order_id FROM orders)
), marketplace AS (  -- same months, all sellers, categories and states
    SELECT purchase_month, count(*) AS measured, count(*) FILTER (is_late) AS late
    FROM fact_orders WHERE is_measured AND (p_months IS NULL OR list_contains(p_months, purchase_month))
    GROUP BY 1
), expected AS (  -- R12: deliveries x the marketplace late rate of the same month
    SELECT sum(s.n * m.late / m.measured::DOUBLE) AS expected_late
    FROM (SELECT purchase_month, count(*) AS n FROM orders WHERE is_measured GROUP BY 1) s
    JOIN marketplace m USING (purchase_month)
), base AS (
    SELECT count(*) AS total_orders,
           count(*) FILTER (order_status = 'delivered') AS delivered_orders,
           count(*) FILTER (order_status = 'canceled') AS cancelled_orders,
           count(*) FILTER (order_status = 'unavailable') AS unavailable_orders,
           count(*) FILTER (is_overdue) AS overdue_orders,
           count(*) FILTER (is_measured) AS measured_deliveries,
           count(*) FILTER (is_late) AS late_orders,
           avg(delivery_days) AS average_delivery_days,
           quantile_cont(delivery_days, 0.5) AS median_delivery_days,
           quantile_cont(delivery_days, 0.9) AS p90_delivery_days,
           avg(promised_days) AS average_promised_days,
           avg(delay_days) FILTER (is_late) AS average_delay_days,
           quantile_cont(delay_days, 0.5) FILTER (is_late) AS median_delay_days,
           count(*) FILTER (stage_check = 'Valid') AS stage_orders,
           avg(approval_days) AS average_approval_days,
           avg(handling_days) AS average_handling_days,
           avg(transit_days) AS average_transit_days,
           quantile_cont(approval_days, 0.5) AS median_approval_days,
           quantile_cont(handling_days, 0.5) AS median_handling_days,
           quantile_cont(transit_days, 0.5) AS median_transit_days,
           count(*) FILTER (dispatch_outcome = 'After deadline') AS late_dispatch_orders,
           count(*) FILTER (dispatch_known) AS dispatch_known_orders,
           count(review_score) AS reviewed_orders,
           avg(review_score) AS average_review_score,
           count(*) FILTER (review_score <= 2) AS negative_reviews,
           count(*) FILTER (review_score = 3) AS neutral_reviews,
           count(*) FILTER (review_score >= 4) AS positive_reviews,
           count(*) FILTER (item_count = 0) AS orders_without_items,
           count(*) FILTER (order_status = 'delivered' AND NOT is_measured) AS delivered_without_date,
           count(*) FILTER (stage_check = 'Out of sequence') AS out_of_sequence_orders,
           count(*) FILTER (stage_check = 'Missing timestamp') AS missing_stage_orders,
           count(*) FILTER (seller_count > 1) AS multi_seller_orders,
           count(*) FILTER (review_count > 1) AS multi_review_orders
    FROM orders
)
SELECT b.* EXCLUDE (dispatch_known_orders),
       cancelled_orders / nullif(total_orders, 0)::DOUBLE AS cancellation_rate,
       unavailable_orders / nullif(total_orders, 0)::DOUBLE AS unavailable_rate,
       (cancelled_orders + unavailable_orders) / nullif(total_orders, 0)::DOUBLE AS cancelled_or_unavailable_rate,
       measured_deliveries - late_orders AS on_time_orders,
       (measured_deliveries - late_orders) / nullif(measured_deliveries, 0)::DOUBLE AS on_time_rate,
       late_orders / nullif(measured_deliveries, 0)::DOUBLE AS late_rate,
       late_dispatch_orders / nullif(dispatch_known_orders, 0)::DOUBLE AS late_dispatch_rate,
       reviewed_orders / nullif(total_orders, 0)::DOUBLE AS review_coverage,
       negative_reviews / nullif(reviewed_orders, 0)::DOUBLE AS negative_review_rate,
       neutral_reviews / nullif(reviewed_orders, 0)::DOUBLE AS neutral_review_rate,
       positive_reviews / nullif(reviewed_orders, 0)::DOUBLE AS positive_review_rate,
       (SELECT sum(late) / nullif(sum(measured), 0)::DOUBLE FROM marketplace) AS marketplace_late_rate,
       e.expected_late AS expected_late_orders,
       late_orders - e.expected_late AS excess_late_orders,
       late_orders / nullif((SELECT sum(late) FROM marketplace), 0)::DOUBLE AS share_of_late_orders,
       measured_deliveries / nullif((SELECT sum(measured) FROM marketplace), 0)::DOUBLE AS share_of_deliveries,
       v.order_items, v.item_value, v.freight_value
FROM base b, expected e, item_values v;

CREATE OR REPLACE VIEW kpi_headline AS SELECT * FROM report_measures(NULL, NULL, NULL, NULL);

CREATE OR REPLACE VIEW kpi_monthly AS
SELECT purchase_month, count(*) AS total_orders, count(*) FILTER (is_measured) AS measured_deliveries,
       count(*) FILTER (is_late) AS late_orders, late_orders / nullif(measured_deliveries, 0)::DOUBLE AS late_rate,
       quantile_cont(delivery_days, 0.5) AS median_delivery_days, quantile_cont(delivery_days, 0.9) AS p90_delivery_days,
       avg(promised_days) AS average_promised_days,
       count(*) FILTER (review_score <= 2) / nullif(count(review_score), 0)::DOUBLE AS negative_review_rate
FROM fact_orders GROUP BY 1 ORDER BY 1;

-- Orders per member. A multi-seller or multi-category order counts once under each.
CREATE OR REPLACE VIEW member_orders AS
SELECT 'state' AS kind, state_code AS member, order_id FROM fact_orders
UNION ALL SELECT DISTINCT 'seller', seller_id, order_id FROM fact_order_items
UNION ALL SELECT DISTINCT 'category', category, order_id FROM fact_order_items JOIN dim_category USING (category_key);

CREATE OR REPLACE VIEW member_kpis AS
WITH month_rate AS (
    SELECT purchase_month, avg(is_late::INTEGER) AS rate FROM fact_orders WHERE is_measured GROUP BY 1
)
SELECT kind, member, count(*) AS total_orders, count(*) FILTER (is_measured) AS measured_deliveries,
       count(*) FILTER (is_late) AS late_orders, late_orders / nullif(measured_deliveries, 0)::DOUBLE AS late_rate,
       sum(rate) FILTER (is_measured) AS expected_late_orders, late_orders - expected_late_orders AS excess_late_orders,
       quantile_cont(delivery_days, 0.5) AS median_delivery_days,
       count(*) FILTER (dispatch_outcome = 'After deadline')
           / nullif(count(*) FILTER (dispatch_outcome <> 'Not known'), 0)::DOUBLE AS late_dispatch_rate,
       avg(review_score) AS average_review_score,
       count(*) FILTER (review_score <= 2) / nullif(count(review_score), 0)::DOUBLE AS negative_review_rate
FROM member_orders JOIN fact_orders USING (order_id) LEFT JOIN month_rate USING (purchase_month)
GROUP BY kind, member;

-- R12: rankings need at least 50 measured deliveries
CREATE OR REPLACE VIEW kpi_states AS
SELECT s.state_name, s.region, m.* EXCLUDE (kind), measured_deliveries >= 50 AS ranked
FROM member_kpis m JOIN dim_state s ON s.state_code = m.member WHERE kind = 'state' ORDER BY excess_late_orders DESC;

CREATE OR REPLACE VIEW kpi_categories AS
SELECT * EXCLUDE (kind), measured_deliveries >= 50 AS ranked
FROM member_kpis WHERE kind = 'category' ORDER BY excess_late_orders DESC, member;

CREATE OR REPLACE VIEW kpi_sellers AS
SELECT s.seller, s.seller_state, m.* EXCLUDE (kind), measured_deliveries >= 50 AS ranked
FROM member_kpis m JOIN dim_seller s ON s.seller_id = m.member WHERE kind = 'seller' ORDER BY excess_late_orders DESC, member;
