-- Analysis behind docs/findings.md

-- January-July is the primary comparison. The August rows show how much the cutoff matters.
CREATE OR REPLACE VIEW an_year_comparison AS
SELECT period, count(*) AS measured_deliveries, count(*) FILTER (is_late) AS late_orders, avg(is_late::INTEGER) AS late_rate,
       quantile_cont(delivery_days, 0.5) AS median_delivery_days, quantile_cont(delivery_days, 0.9) AS p90_delivery_days,
       avg(promised_days) AS average_promised_days
FROM (
    SELECT 'Jan-Aug ' || year(purchase_month) AS period, * FROM fact_orders WHERE month(purchase_month) <= 8
    UNION ALL SELECT 'Jan-Jul ' || year(purchase_month), * FROM fact_orders WHERE month(purchase_month) <= 7
    UNION ALL SELECT 'Jan-Jul without Feb and Mar ' || year(purchase_month), * FROM fact_orders WHERE month(purchase_month) IN (1,4,5,6,7)
    UNION ALL SELECT 'Jan-Aug, due by cutoff ' || year(purchase_month), * FROM fact_orders WHERE month(purchase_month) <= 8 AND promised_date <= observation_cutoff()
) WHERE is_measured GROUP BY 1 ORDER BY 1;

-- Did shorter promises cause the rise? Compare like with like, then apply the 2017 mix to 2018
CREATE OR REPLACE VIEW an_promise_mix AS
WITH b AS (
    SELECT year(purchase_month) AS y, is_late,
           CASE WHEN promised_days < 15 THEN '1: under 15' WHEN promised_days < 20 THEN '2: 15-19' WHEN promised_days < 25 THEN '3: 20-24'
                WHEN promised_days < 30 THEN '4: 25-29' WHEN promised_days < 40 THEN '5: 30-39' ELSE '6: 40 or more' END AS promised_days_band
    FROM fact_orders WHERE is_measured AND month(purchase_month) <= 7 AND year(purchase_month) IN (2017, 2018)
), g AS (
    SELECT promised_days_band, count(*) FILTER (y = 2017) AS deliveries_2017, count(*) FILTER (y = 2018) AS deliveries_2018,
           avg(is_late::INTEGER) FILTER (y = 2017) AS late_rate_2017, avg(is_late::INTEGER) FILTER (y = 2018) AS late_rate_2018
    FROM b GROUP BY 1
)
SELECT *, sum(deliveries_2017 * late_rate_2018) OVER () / sum(deliveries_2017) OVER () AS late_rate_2018_with_2017_mix
FROM g ORDER BY 1;

CREATE OR REPLACE VIEW an_stages AS
SELECT CASE WHEN is_late THEN 'Late' ELSE 'On time' END AS outcome, count(*) AS orders,
       avg(approval_days) AS average_approval_days, avg(handling_days) AS average_handling_days, avg(transit_days) AS average_transit_days,
       median(approval_days) AS median_approval_days, median(handling_days) AS median_handling_days, median(transit_days) AS median_transit_days
FROM fact_orders WHERE stage_check = 'Valid' GROUP BY 1 ORDER BY 1;

CREATE OR REPLACE VIEW an_dispatch AS
SELECT dispatch_outcome, count(*) AS deliveries, count(*) FILTER (is_late) AS late_orders, avg(is_late::INTEGER) AS late_rate,
       count(*) FILTER (is_late) / sum(count(*) FILTER (is_late)) OVER ()::DOUBLE AS share_of_late_orders
FROM fact_orders WHERE is_measured GROUP BY 1 ORDER BY 1;

CREATE OR REPLACE VIEW an_delay_and_reviews AS
SELECT CASE WHEN delay_days <= -10 THEN '1: 10+ days early' WHEN delay_days < 0 THEN '2: 1-9 days early' WHEN delay_days = 0 THEN '3: On promised day'
            WHEN delay_days <= 3 THEN '4: 1-3 days late' WHEN delay_days <= 7 THEN '5: 4-7 days late'
            WHEN delay_days <= 14 THEN '6: 8-14 days late' ELSE '7: 15+ days late' END AS delay_band,
       count(*) AS deliveries, count(review_score) AS reviewed_orders, avg(review_score) AS average_review_score,
       count(*) FILTER (review_score <= 2) / count(review_score)::DOUBLE AS negative_review_rate
FROM fact_orders WHERE is_measured GROUP BY 1 ORDER BY 1;

CREATE OR REPLACE VIEW an_review_timing AS
SELECT CASE WHEN is_late THEN 'Late' ELSE 'On time' END AS outcome, review_timing, count(*) AS reviewed_orders,
       avg(review_score) AS average_review_score, avg((review_score <= 2)::INTEGER) AS negative_review_rate
FROM fact_orders WHERE is_measured AND review_score IS NOT NULL GROUP BY 1, 2 ORDER BY 1, 2;

-- AC-009: size of the association, and whether it holds inside states, months and categories
CREATE OR REPLACE VIEW an_association AS
WITH b AS (SELECT * FROM fact_orders WHERE is_measured AND review_score IS NOT NULL),
ranked AS (
    SELECT rank() OVER (ORDER BY delay_days) + (count(*) OVER (PARTITION BY delay_days) - 1) / 2.0 AS rd,
           rank() OVER (ORDER BY review_score) + (count(*) OVER (PARTITION BY review_score) - 1) / 2.0 AS rs FROM b
), totals AS (
    SELECT avg((review_score <= 2)::INTEGER) FILTER (is_late) AS late_neg, avg((review_score <= 2)::INTEGER) FILTER (NOT is_late) AS ok_neg FROM b
), strata AS (
    SELECT 'customer state' AS stratum, state_code AS g, b.* FROM b
    UNION ALL SELECT 'purchase month', purchase_month::VARCHAR, b.* FROM b
), cells AS (
    SELECT stratum, g, count(*) FILTER (is_late) AS n1, count(*) FILTER (NOT is_late) AS n0,
           count(*) FILTER (is_late AND review_score <= 2) AS a, count(*) FILTER (NOT is_late AND review_score <= 2) AS c
    FROM strata GROUP BY 1, 2
), mh AS (  -- Mantel-Haenszel risk ratio
    SELECT stratum, sum(a * n0 / (n1 + n0)::DOUBLE) / sum(c * n1 / (n1 + n0)::DOUBLE) AS rr FROM cells GROUP BY 1
)
SELECT 'Negative review rate, late orders' AS statistic, late_neg AS value FROM totals
UNION ALL SELECT 'Negative review rate, on-time orders', ok_neg FROM totals
UNION ALL SELECT 'Risk ratio, unadjusted', late_neg / ok_neg FROM totals
UNION ALL SELECT 'Risk ratio, adjusted for ' || stratum, rr FROM mh
UNION ALL SELECT 'Spearman correlation, delay days and score', corr(rd, rs) FROM ranked
UNION ALL SELECT 'Share of negative reviews on late orders', (SELECT count(*) FILTER (is_late) / count(*)::DOUBLE FROM b WHERE review_score <= 2);

-- Shipping routes, single-seller orders only, because only they have one clear origin
CREATE OR REPLACE VIEW an_routes AS
SELECT s.seller_state, o.state_code AS customer_state, count(*) AS deliveries, count(*) FILTER (is_late) AS late_orders,
       avg(is_late::INTEGER) AS late_rate, median(transit_days) AS median_transit_days, avg(promised_days) AS average_promised_days
FROM fact_orders o
JOIN (SELECT order_id, any_value(seller_id) AS seller_id FROM fact_order_items GROUP BY 1) i USING (order_id)
JOIN dim_seller s USING (seller_id)
WHERE is_measured AND seller_count = 1
GROUP BY 1, 2 HAVING count(*) >= 200 ORDER BY late_orders DESC;

CREATE OR REPLACE VIEW an_seller_concentration AS
WITH r AS (SELECT *, row_number() OVER (ORDER BY excess_late_orders DESC, member) AS k,
                  sum(late_orders) OVER () AS all_late, sum(measured_deliveries) OVER () AS all_deliveries FROM kpi_sellers WHERE measured_deliveries > 0),
g AS (SELECT unnest([10, 20, 50]) AS top_sellers)
SELECT top_sellers, sum(late_orders) AS late_orders, sum(excess_late_orders) AS excess_late_orders,
       sum(late_orders) / max(all_late)::DOUBLE AS share_of_late_orders, sum(measured_deliveries) / max(all_deliveries)::DOUBLE AS share_of_deliveries
FROM g JOIN r ON r.ranked AND r.k <= top_sellers GROUP BY 1 ORDER BY 1;

CREATE OR REPLACE VIEW an_state_excluding_peak AS
SELECT state_code, count(*) AS deliveries, avg(is_late::INTEGER) AS late_rate,
       avg(is_late::INTEGER) FILTER (purchase_month NOT IN ('2017-11-01', '2018-02-01', '2018-03-01')) AS late_rate_without_three_worst_months,
       median(transit_days) AS median_transit_days, avg(promised_days) AS average_promised_days
FROM fact_orders WHERE is_measured GROUP BY 1 HAVING count(*) >= 50 ORDER BY late_rate DESC;
