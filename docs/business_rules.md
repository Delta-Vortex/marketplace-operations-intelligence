# Business rules

Both pipelines implement these rules separately: Power Query in the semantic model and SQL in `sql/01_prepare.sql` and `sql/02_kpis.sql`. Neither reads the other's output. Definitions marked **M** were decided by the manager on 28 December 2026.

## Rules

| ID | Rule |
|---|---|
| R1 **M** | The observation cutoff is **31 August 2018**. See [why](#why-31-august-2018). |
| R2 | Every order in the source is kept. An order that cannot be measured is left out of a KPI, not deleted. |
| R3 **M** | A **measured delivery** has status delivered, a delivery date and a promised date. It is the denominator of the on-time and late rates. |
| R4 **M** | Late means delivered on a calendar date after the promised date. Delivery on the promised date is on time. |
| R5 **M** | Delivery duration is elapsed time from purchase to delivery, in days with decimals. Promised duration is whole calendar days from purchase to the promised date. |
| R6 **M** | **Overdue, undelivered** orders were promised before the cutoff and have no delivery recorded in the extract. Their status is created, approved, invoiced, processing or shipped. They are reported separately and are not in the late rate. |
| R7 **M** | Trends use the purchase month, from January 2017 to August 2018. The year comparison uses January to July. August 2018 is shown with a visible qualification. |
| R8 **M** | One review per order: the latest answer. Ties go to the later survey date, then the higher review ID. |
| R9 | Stage durations use measured deliveries whose four timestamps all exist and are in order. |
| R10 | An order was dispatched late if the carrier received it after the latest seller shipping deadline on the order. |
| R11 | Categories use the English translation, else the source name, else "Uncategorised". Source spellings are kept. |
| R12 | Rankings use **excess late orders** and need at least 50 measured deliveries. |
| R13 | An order with several sellers or categories counts once in totals and once under each seller or category. |

## KPI definitions

| KPI | Numerator or calculation | Denominator or base |
|---|---|---|
| Total orders | All orders | |
| Delivered orders | Status delivered, including 8 without a delivery date | |
| Cancelled orders | Status canceled | |
| Cancellation rate | Cancelled orders | Total orders |
| Cancelled or unavailable rate | Cancelled plus unavailable orders | Total orders |
| On-time delivery rate | Measured deliveries on or before the promised date | Measured deliveries |
| Late delivery rate | Measured deliveries after the promised date | Measured deliveries |
| Average, median and 90th percentile delivery duration | R5. The percentile uses linear interpolation | Measured deliveries |
| Average delay among late orders | Calendar days past the promised date | Late orders |
| Average review score | Latest score per order | Reviewed orders |
| Negative review rate | Score 1 or 2 | Reviewed orders |
| Neutral and positive review rate | Score 3; score 4 or 5 | Reviewed orders |
| Review coverage | Reviewed orders | Total orders |

## Why 31 August 2018

- The last review survey in the data was sent on that date.
- Recorded deliveries drop from 1,607 in the week of 27 August to 28 the week after.
- No order that was promised after 31 August appears as delivered later than 31 August.

How later activity is treated:

- **59 deliveries after the cutoff** are kept as recorded. All 59 were late. They count as late deliveries, not as overdue orders, although their promised dates were also before the cutoff.
- **20 orders bought in September and October 2018** count in the order totals. None was delivered, and 19 were cancelled.
- **1,725 orders** were promised before the cutoff and have no delivery recorded in the extract. This is not a strict snapshot of 31 August, which would also include the 59 orders above. Their real outcome is unknown. Another 4 open orders were promised after the cutoff.

## Excess late orders

Expected late orders = the sum over purchase months of (measured deliveries in the selection × the marketplace late rate of that month). Excess = actual minus expected.

A raw late rate favours sellers with few orders and punishes sellers who happened to sell in a bad month. A raw count punishes large sellers. Excess late orders accounts for both volume and month, and shows how many late orders would disappear if the selection performed like the marketplace.
