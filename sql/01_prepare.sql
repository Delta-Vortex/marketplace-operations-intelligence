-- Prepares the raw files. Rule numbers refer to docs/business_rules.md.

-- R1: the last date with normal delivery and survey activity in the extract
CREATE OR REPLACE MACRO observation_cutoff() AS DATE '2018-08-31';

CREATE OR REPLACE TABLE dim_state AS
SELECT * FROM (VALUES
    ('AC','Acre','North'), ('AL','Alagoas','Northeast'), ('AM','Amazonas','North'), ('AP','Amapá','North'),
    ('BA','Bahia','Northeast'), ('CE','Ceará','Northeast'), ('DF','Distrito Federal','Central-West'),
    ('ES','Espírito Santo','Southeast'), ('GO','Goiás','Central-West'), ('MA','Maranhão','Northeast'),
    ('MG','Minas Gerais','Southeast'), ('MS','Mato Grosso do Sul','Central-West'), ('MT','Mato Grosso','Central-West'),
    ('PA','Pará','North'), ('PB','Paraíba','Northeast'), ('PE','Pernambuco','Northeast'), ('PI','Piauí','Northeast'),
    ('PR','Paraná','South'), ('RJ','Rio de Janeiro','Southeast'), ('RN','Rio Grande do Norte','Northeast'),
    ('RO','Rondônia','North'), ('RR','Roraima','North'), ('RS','Rio Grande do Sul','South'),
    ('SC','Santa Catarina','South'), ('SE','Sergipe','Northeast'), ('SP','São Paulo','Southeast'),
    ('TO','Tocantins','North')
) AS t(state_code, state_name, region);

-- R11: English category name, else the source name, else Uncategorised
CREATE OR REPLACE TABLE dim_category AS
SELECT DISTINCT
    coalesce(p.product_category_name, 'uncategorised') AS category_key,
    coalesce(t.product_category_name_english, p.product_category_name, 'uncategorised') AS source_name,
    upper(left(source_name, 1)) || replace(substr(source_name, 2), '_', ' ') AS category
FROM raw_products p
LEFT JOIN raw_translation t USING (product_category_name);

CREATE OR REPLACE TABLE dim_seller AS
SELECT seller_id, 'Seller ' || left(seller_id, 8) AS seller, seller_state FROM raw_sellers;

-- One row per order item
CREATE OR REPLACE TABLE fact_order_items AS
SELECT i.order_id, i.order_item_id::INTEGER AS order_item_id, i.seller_id,
       coalesce(p.product_category_name, 'uncategorised') AS category_key,
       i.shipping_limit_date::TIMESTAMP AS shipping_limit,
       i.price::DECIMAL(12, 2) AS price, i.freight_value::DECIMAL(12, 2) AS freight
FROM raw_items i
LEFT JOIN raw_products p USING (product_id);

-- R8: one review per order, the latest answer. Ties: later survey date, then higher review_id
CREATE OR REPLACE TABLE latest_review AS
SELECT order_id, review_score::INTEGER AS review_score, review_answer_timestamp::TIMESTAMP AS answered_at,
       count(*) OVER (PARTITION BY order_id) AS review_count
FROM raw_reviews
QUALIFY row_number() OVER (PARTITION BY order_id
        ORDER BY review_answer_timestamp DESC, review_creation_date DESC, review_id DESC) = 1;

-- Items are reduced to one row per order BEFORE the join, so orders are never multiplied
CREATE OR REPLACE TABLE order_item_summary AS
SELECT order_id, count(*) AS item_count, count(DISTINCT seller_id) AS seller_count, max(shipping_limit) AS shipping_limit
FROM fact_order_items GROUP BY order_id;

-- One row per order
CREATE OR REPLACE TABLE fact_orders AS
WITH typed AS (
    SELECT order_id, customer_id, order_status,
           order_purchase_timestamp::TIMESTAMP AS purchased_at,
           order_approved_at::TIMESTAMP AS approved_at,
           order_delivered_carrier_date::TIMESTAMP AS carrier_at,
           order_delivered_customer_date::TIMESTAMP AS delivered_at,
           order_estimated_delivery_date::DATE AS promised_date
    FROM raw_orders
), flagged AS (
    SELECT t.*, c.customer_state AS state_code,
           -- R3: orders that can be judged on time or late
           order_status = 'delivered' AND delivered_at IS NOT NULL AND promised_date IS NOT NULL AS is_measured
    FROM typed t JOIN raw_customers c USING (customer_id)
), staged AS (
    SELECT *,
           CASE WHEN NOT is_measured THEN 'Not measured'
                WHEN approved_at IS NULL OR carrier_at IS NULL THEN 'Missing timestamp'
                WHEN purchased_at <= approved_at AND approved_at <= carrier_at AND carrier_at <= delivered_at THEN 'Valid'
                ELSE 'Out of sequence' END AS stage_check
    FROM flagged
)
SELECT s.order_id, s.state_code, s.order_status,
       s.purchased_at::DATE AS purchase_date, date_trunc('month', s.purchased_at)::DATE AS purchase_month,
       s.promised_date, s.delivered_at, s.is_measured,
       -- R4: calendar dates decide on time or late
       s.is_measured AND s.delivered_at::DATE > s.promised_date AS is_late,
       CASE WHEN s.is_measured THEN date_diff('day', s.promised_date, s.delivered_at::DATE) END AS delay_days,
       -- R5: elapsed time for the duration, calendar days for the promise
       CASE WHEN s.is_measured THEN epoch(s.delivered_at - s.purchased_at) / 86400.0 END AS delivery_days,
       CASE WHEN s.is_measured THEN date_diff('day', s.purchased_at::DATE, s.promised_date) END AS promised_days,
       -- R6: promised before the cutoff, with no delivery recorded in the extract
       s.order_status NOT IN ('delivered', 'canceled', 'unavailable')
           AND s.delivered_at IS NULL AND s.promised_date < observation_cutoff() AS is_overdue,
       -- R9: stage durations only where all four timestamps exist and are in order
       s.stage_check,
       CASE WHEN s.stage_check = 'Valid' THEN epoch(s.approved_at - s.purchased_at) / 86400.0 END AS approval_days,
       CASE WHEN s.stage_check = 'Valid' THEN epoch(s.carrier_at - s.approved_at) / 86400.0 END AS handling_days,
       CASE WHEN s.stage_check = 'Valid' THEN epoch(s.delivered_at - s.carrier_at) / 86400.0 END AS transit_days,
       -- R10: handover to the carrier against the latest seller deadline on the order
       CASE WHEN NOT s.is_measured OR s.carrier_at IS NULL OR i.shipping_limit IS NULL THEN 'Not known'
            WHEN s.carrier_at > i.shipping_limit THEN 'After deadline' ELSE 'By deadline' END AS dispatch_outcome,
       r.review_score, coalesce(r.review_count, 0) AS review_count,
       CASE WHEN r.review_score IS NULL OR NOT s.is_measured THEN 'Not applicable'
            WHEN r.answered_at < s.delivered_at THEN 'Before delivery' ELSE 'After delivery' END AS review_timing,
       coalesce(i.item_count, 0) AS item_count, coalesce(i.seller_count, 0) AS seller_count
FROM staged s
LEFT JOIN order_item_summary i USING (order_id)
LEFT JOIN latest_review r USING (order_id);
