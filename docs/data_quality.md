# Data sources and quality

## Sources

| File | Rows | Grain | Used for |
|---|---:|---|---|
| `olist_orders_dataset.csv` | 99,441 | One row per order | Status, timestamps, promised date |
| `olist_order_items_dataset.csv` | 112,650 | One row per item in an order | Seller, product, shipping deadline, price, freight |
| `olist_order_reviews_dataset.csv` | 99,224 | One row per review and order | Score and answer time |
| `olist_customers_dataset.csv` | 99,441 | One row per order-level customer ID | Customer state |
| `olist_sellers_dataset.csv` | 3,095 | One row per seller | Seller state |
| `olist_products_dataset.csv` | 32,951 | One row per product | Category |
| `product_category_name_translation.csv` | 71 | One row per category | English names |
| `olist_order_payments_dataset.csv` | 103,886 | One row per payment | SQL amount check only |

Two files are not in the Power BI model. **Payments** serve no required KPI, and joining them to items would multiply rows. **Geolocation** is not needed, because the state is already on the customer and seller files.

## Findings and treatment

| Issue | Count | Treatment |
|---|---:|---|
| Duplicate order, item or payment keys | 0 | None needed |
| Repeated `review_id` (rows beyond the first) | 814 | Kept. The same review is attached to several orders, so the key is review and order together |
| Orders with more than one review | 547 | Latest answer used (R8) |
| Items, reviews or orders pointing to a missing record | 0 | None needed |
| Orders without items | 775 | Kept in totals. They have no seller or category |
| Orders without a review | 768 | Left out of review KPIs |
| Orders with several sellers | 1,278 | R13 |
| Delivered orders without a delivery date | 8 | Left out of delivery KPIs |
| Delivered orders without an approval or handover time | 14 and 2 | Left out of stage durations only |
| Products without a category | 610 | "Uncategorised" |
| Categories without a translation | 2 | Source name kept |
| Carrier handover before approval | 1,359 | Left out of stage durations only |
| Carrier handover before purchase | 166 | Left out of stage durations only |
| Delivery before carrier handover | 23 | Left out of stage durations only |
| Delivery before purchase | 0 | None needed |
| Cancelled orders with a delivery date | 6 | Counted as cancelled |
| Shipping deadlines after November 2018 | 4 | Kept. They can only make a late dispatch look on time |
| Orders where items plus freight differ from payments by more than 0.05 | 260 | Kept. No KPI uses payments |

The timestamp counts cover all orders. 1,373 measured deliveries are out of sequence and 15 lack a timestamp, which leaves 95,082 with valid stages.

## Selection bias at the end of the data

The 1,998 measured deliveries promised after 31 August 2018 were all on time. This does not mean that every order promised after the cutoff was delivered: the extract has 2,064 of them, and the other 66 have no delivery (62 cancelled, 4 shipped).

The late rate counts deliveries only, so these orders add on-time deliveries and no late ones.

| August 2018 | Late rate |
|---|---:|
| All measured deliveries | 6.19% |
| Only orders due by the cutoff | 8.88% |

30% of August orders were promised after the cutoff, against 1% in July and almost none before. The 8.88% still leaves out undelivered orders, so it is not a final late rate either. August is marked in the report and left out of the year comparison.

## The risk of inflated counts

| Join | Rows |
|---|---:|
| Orders | 99,441 |
| Orders joined directly to items | 112,650 |
| Orders joined to items and payments | 117,601 |

The last join would also raise item value from R$ 13.59 million to R$ 14.21 million. Items and reviews are therefore reduced to one row per order before they are joined, and tests check both the order count and the amounts.

All counts come from `sql/03_data_quality.sql`, with results in [`validation/sql_results`](../validation/sql_results).
