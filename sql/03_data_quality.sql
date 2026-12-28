CREATE OR REPLACE VIEW dq_summary AS
WITH o AS (
    SELECT order_purchase_timestamp::TIMESTAMP p, order_approved_at::TIMESTAMP a, order_delivered_carrier_date::TIMESTAMP c,
           order_delivered_customer_date::TIMESTAMP d, order_status FROM raw_orders
), paid AS (SELECT order_id, sum(payment_value::DECIMAL(12, 2)) AS paid FROM raw_payments GROUP BY 1),
billed AS (SELECT order_id, sum(price + freight) AS billed FROM fact_order_items GROUP BY 1)
SELECT * FROM (VALUES
    (1,  'Keys', 'Duplicate order_id in orders', (SELECT count(*) - count(DISTINCT order_id) FROM raw_orders)),
    (2,  'Keys', 'Duplicate order_id + order_item_id in items', (SELECT count(*) - count(DISTINCT (order_id, order_item_id)) FROM raw_items)),
    (3,  'Keys', 'Duplicate order_id + payment_sequential in payments', (SELECT count(*) - count(DISTINCT (order_id, payment_sequential)) FROM raw_payments)),
    (4,  'Keys', 'Repeated review_id in reviews (rows beyond the first)', (SELECT count(*) - count(DISTINCT review_id) FROM raw_reviews)),
    (5,  'Keys', 'Orders with more than one review', (SELECT count(*) FROM fact_orders WHERE review_count > 1)),
    (6,  'Relationships', 'Items without an order, product or seller', (SELECT count(*) FROM raw_items i WHERE NOT EXISTS (FROM raw_orders o WHERE o.order_id = i.order_id) OR NOT EXISTS (FROM raw_products p WHERE p.product_id = i.product_id) OR NOT EXISTS (FROM raw_sellers s WHERE s.seller_id = i.seller_id))),
    (7,  'Relationships', 'Reviews without an order', (SELECT count(*) FROM raw_reviews r WHERE NOT EXISTS (FROM raw_orders o WHERE o.order_id = r.order_id))),
    (8,  'Relationships', 'Orders without items', (SELECT count(*) FROM fact_orders WHERE item_count = 0)),
    (9,  'Relationships', 'Orders without a review', (SELECT count(*) FROM fact_orders WHERE review_count = 0)),
    (10, 'Relationships', 'Orders with several sellers', (SELECT count(*) FROM fact_orders WHERE seller_count > 1)),
    (11, 'Missing values', 'Delivered orders without a delivery date', (SELECT count(*) FROM o WHERE order_status = 'delivered' AND d IS NULL)),
    (12, 'Missing values', 'Delivered orders without an approval time', (SELECT count(*) FROM o WHERE order_status = 'delivered' AND a IS NULL)),
    (13, 'Missing values', 'Delivered orders without a carrier handover time', (SELECT count(*) FROM o WHERE order_status = 'delivered' AND c IS NULL)),
    (14, 'Missing values', 'Products without a category', (SELECT count(*) FROM raw_products WHERE product_category_name IS NULL)),
    (15, 'Missing values', 'Categories without an English translation', (SELECT count(DISTINCT product_category_name) FROM raw_products WHERE product_category_name IS NOT NULL AND product_category_name NOT IN (SELECT product_category_name FROM raw_translation))),
    (16, 'Timestamps', 'Carrier handover before approval', (SELECT count(*) FROM o WHERE c < a)),
    (17, 'Timestamps', 'Carrier handover before purchase', (SELECT count(*) FROM o WHERE c < p)),
    (18, 'Timestamps', 'Delivery before carrier handover', (SELECT count(*) FROM o WHERE d < c)),
    (19, 'Timestamps', 'Delivery before purchase', (SELECT count(*) FROM o WHERE d < p)),
    (20, 'Timestamps', 'Cancelled orders with a delivery date', (SELECT count(*) FROM o WHERE order_status = 'canceled' AND d IS NOT NULL)),
    (21, 'Timestamps', 'Item shipping deadlines after November 2018', (SELECT count(*) FROM fact_order_items WHERE shipping_limit >= '2018-12-01')),
    (22, 'Amounts', 'Orders where items + freight differ from payments by more than 0.05', (SELECT count(*) FROM paid JOIN billed USING (order_id) WHERE abs(paid - billed) > 0.05))
) AS t(id, area, test, occurrences);

CREATE OR REPLACE VIEW dq_order_status AS
SELECT order_status, count(*) AS orders, count(delivered_at) AS with_delivery_date,
       count(*) FILTER (is_overdue) AS overdue_at_cutoff, count(review_score) AS reviewed,
       avg(review_score) AS average_review_score
FROM fact_orders GROUP BY 1 ORDER BY 2 DESC;

-- Orders promised after the cutoff exist only if already delivered, so the last months look too good
CREATE OR REPLACE VIEW dq_cutoff_effect AS
SELECT purchase_month, count(*) AS total_orders,
       count(*) FILTER (promised_date > observation_cutoff()) AS promised_after_cutoff,
       promised_after_cutoff / count(*)::DOUBLE AS share_promised_after_cutoff,
       avg(is_late::INTEGER) FILTER (is_measured) AS late_rate,
       avg(is_late::INTEGER) FILTER (is_measured AND promised_date <= observation_cutoff()) AS late_rate_due_by_cutoff,
       count(*) FILTER (order_status IN ('created','approved','invoiced','processing','shipped')) / count(*)::DOUBLE AS open_order_share
FROM fact_orders GROUP BY 1 ORDER BY 1;

-- What a direct join to items would do to order counts and the late rate
CREATE OR REPLACE VIEW dq_join_inflation AS
SELECT (SELECT count(*) FROM fact_orders) AS orders,
       (SELECT count(*) FROM raw_orders JOIN raw_items USING (order_id)) AS rows_after_direct_item_join,
       (SELECT count(*) FROM raw_orders JOIN raw_items USING (order_id) JOIN raw_payments USING (order_id)) AS rows_after_item_and_payment_join,
       (SELECT sum(price) FROM fact_order_items) AS item_value,
       (SELECT sum(price::DECIMAL(12,2)) FROM raw_items JOIN raw_payments USING (order_id)) AS item_value_after_payment_join;
