# Findings and recommendations

Figures cover all orders unless a period is named. They come from [`validation/sql_results`](../validation/sql_results). Delivery, review and seller figures describe associations. The data cannot prove causes.

## Answers to the business questions

| Question | Answer |
|---|---|
| 1. How often are orders late? | 6.8% of measured deliveries (6,534 of 96,470), by 10.6 days on average. Another 1,725 orders were promised before the cutoff and have no delivery recorded in the extract. |
| 2. Is performance improving? | Speed yes, reliability no. See finding 1. |
| 3. Which regions and categories are worst? | Rio de Janeiro has the most excess late orders. Alagoas and Maranhão have the highest rates. Categories differ much less, led by health and beauty. |
| 4. Which sellers stand out? | The 20 sellers with the most excess late orders make 9.5% of deliveries and 16.1% of late deliveries. |
| 5. Do late orders score lower? | Yes. 62.4% of late orders get a negative review, against 9.3% of on-time orders. |
| 6. Where do delays build up? | Mostly in carrier transit, with 87% of the observed difference in delivery time. |
| 7. Where should operations start? | See [priorities](#priorities). |

## 1. Delivery got faster but less reliable

| January to July | 2017 | 2018 |
|---|---:|---:|
| Late delivery rate | 3.63% | 7.94% |
| Median delivery duration | 10.7 days | 10.1 days |
| Average promised duration | 26.5 days | 24.5 days |

The late rate rose by 4.3 percentage points.

**Shorter promises do not explain this on their own.** The late rate rose in four of six bands of promised duration. If 2018 had kept the 2017 mix of promises, its late rate would have been 8.4%, higher than the actual 7.9%. This compares promise lengths only, so other changes may still play a part.

**Action:** track the late rate and delivery time together. Speed alone hides the problem.

## 2. Three months hold almost half of the late orders

November 2017, February 2018 and March 2018 have 48% of late orders and 22% of deliveries. Their late rates were 12.4%, 14.1% and 19.0%, against 4.5% in the other months.

Without February and March, the January to July late rate still rose, from 3.5% to 4.4%.

**Action:** review what happened in those months with the carriers, and agree capacity and longer promises before the next known peak. The data shows when performance failed, not why.

## 3. Carrier transit accounts for 87% of the observed delivery-time difference

| Average days | On time | Late | Difference |
|---|---:|---:|---:|
| Payment approval | 0.4 | 0.5 | 0.1 |
| Seller handling | 2.7 | 5.6 | 2.9 |
| Carrier transit | 8.0 | 27.9 | 19.9 |

The remaining 13% is almost all seller handling. 72% of late orders had been handed to the carrier by the seller's deadline.

**Action:** put carrier performance first, with tracking of parcels that pass their usual transit time.

## 4. Rio de Janeiro is the largest regional problem

It has 12.8% of deliveries and 22.9% of late orders: 1,495 late, about 653 more than expected. In February and March 2018, 34.3% of its deliveries were late.

Typical transit is not much slower than in Minas Gerais (median 8.4 against 7.2 days), but the late rate is 12.1% against 4.6%. The problem is unreliable deliveries rather than distance alone. Orders from São Paulo sellers to Rio de Janeiro are late in 14.3% of cases, against 5.3% to Minas Gerais.

In the Northeast, Alagoas (21.4%) and Maranhão (17.4%) have higher rates on far fewer orders.

**Action:** start with the São Paulo to Rio de Janeiro route.

## 5. A small group of sellers dispatches late

Orders handed over after the seller's deadline arrive late in 20.8% of cases, against 5.4% for the rest. Among the 425 sellers with at least 50 deliveries, 42 miss the deadline on at least a quarter of their orders.

| Seller | Deliveries | Late rate | Excess late | Late dispatch |
|---|---:|---:|---:|---:|
| 4a3ca931 | 1,772 | 9.7% | +55 | 8.7% |
| 06a2c3af | 389 | 19.0% | +51 | 31.1% |
| 4869f7a5 | 1,124 | 10.5% | +35 | 5.5% |
| 88460e8e | 246 | 17.1% | +20 | 47.6% |

These sellers need different responses. 06a2c3af and 88460e8e often dispatch late. 4a3ca931 and 4869f7a5 mostly dispatch on time, so the cause is more likely after handover.

**Action:** set up dispatch reviews with the sellers who miss deadlines, and look at routes and carriers for the others.

## 6. Reviews collapse after three days of delay

| Arrival | Negative reviews |
|---|---:|
| On the promised day | 12.4% |
| 1-3 days late | 32.1% |
| 4-7 days late | 67.7% |
| 8-14 days late | 80.2% |

Late orders are 6.7 times as likely to get a negative review. The ratio stays at about 6.5 when orders are compared within the same state or the same month.

**70% of reviews on late orders were answered before the parcel arrived.** Those are negative in 80.8% of cases, against 19.4% when the customer answered after delivery. The two groups may differ in other ways, so this does not prove that waiting is the cause.

Late orders account for 32% of negative reviews on measured deliveries, so most negative reviews have other causes.

**Action:** contact customers before an order is three days late, and test sending the survey only after delivery. A test with a comparison group would show whether either helps.

## 7. Many promises are far too cautious

64% of deliveries arrive at least ten days early, while some routes miss their promise in more than one order in ten.

**Action:** set promised dates by route and season instead of applying similar margins everywhere.

## Priorities

| Priority | Focus | Evidence |
|---|---|---|
| 1 | Carrier transit from São Paulo to Rio de Janeiro | 1,147 late orders on one route |
| 2 | Capacity and promises for peak months | 48% of late orders in three months |
| 3 | Contact before the third day of delay | Negative reviews double from 32% to 68% |
| 4 | Sellers who miss dispatch deadlines | 42 sellers, late rate 20.8% after a missed deadline |
| 5 | Promised dates by route | 64% arrive ten or more days early |
