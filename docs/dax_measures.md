# DAX measures

All measures are in the `_Measures` table. This list matches `powerbi/MarketplaceOperations.SemanticModel/definition/tables/_Measures.tmdl`.

- **Zero and blank differ.** A count is 0 when the selection has orders but none of that kind. It is blank when there is nothing to count.
- **Marketplace comparisons** ignore the seller, category and state filters, and follow the month filter.

## Operations

### Total Orders

All orders in the extract, whatever their status.

```dax
Total Orders =
COUNTROWS ( FactOrders )
```

### Delivered Orders

Orders with status delivered.

```dax
Delivered Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[OrderStatus] = "Delivered" ) ) + 0
)
```

### Cancelled Orders

Orders with status canceled. Unavailable orders are not included.

```dax
Cancelled Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[OrderStatus] = "Cancelled" ) ) + 0
)
```

### Unavailable Orders

Orders with status unavailable.

```dax
Unavailable Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[OrderStatus] = "Unavailable" ) ) + 0
)
```

### Overdue Undelivered Orders

Orders promised before the observation cutoff, 31 August 2018, with no delivery recorded in the extract. Not a strict snapshot of that date.

```dax
Overdue Undelivered Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[IsOverdue] = TRUE () ) ) + 0
)
```

### Cancellation Rate

Cancelled orders divided by total orders.

```dax
Cancellation Rate =
DIVIDE ( [Cancelled Orders] + 0, [Total Orders] )
```

### Unavailable Rate

Unavailable orders divided by total orders.

```dax
Unavailable Rate =
DIVIDE ( [Unavailable Orders] + 0, [Total Orders] )
```

### Cancelled or Unavailable Rate

Combined rate. Not the same as the cancellation rate.

```dax
Cancelled or Unavailable Rate =
DIVIDE ( [Cancelled Orders] + [Unavailable Orders] + 0, [Total Orders] )
```

## Delivery

### Measured Deliveries

Delivered orders with a valid delivery date and promised date. Denominator of the on-time and late rates.

```dax
Measured Deliveries =
CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[IsMeasured] = TRUE () ) )
```

### Late Orders

Measured deliveries that arrived on a calendar date after the promised date.

```dax
Late Orders =
IF (
    [Measured Deliveries] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[IsLate] = TRUE () ) ) + 0
)
```

### On-time Orders

Measured deliveries that arrived on or before the promised date.

```dax
On-time Orders =
[Measured Deliveries] - [Late Orders]
```

### On-time Delivery Rate

On-time orders divided by measured deliveries.

```dax
On-time Delivery Rate =
DIVIDE ( [On-time Orders] + 0, [Measured Deliveries] )
```

### Late Delivery Rate

Late orders divided by measured deliveries.

```dax
Late Delivery Rate =
DIVIDE ( [Late Orders] + 0, [Measured Deliveries] )
```

### Average Delivery Days

Mean elapsed time from purchase to delivery, in days.

```dax
Average Delivery Days =
CALCULATE ( AVERAGE ( FactOrders[DeliveryDays] ), KEEPFILTERS ( FactOrders[IsMeasured] = TRUE () ) )
```

### Median Delivery Days

Median elapsed time from purchase to delivery, in days.

```dax
Median Delivery Days =
CALCULATE ( MEDIAN ( FactOrders[DeliveryDays] ), KEEPFILTERS ( FactOrders[IsMeasured] = TRUE () ) )
```

### P90 Delivery Days

90th percentile of elapsed time from purchase to delivery, with linear interpolation.

```dax
P90 Delivery Days =
CALCULATE ( PERCENTILE.INC ( FactOrders[DeliveryDays], 0.9 ), KEEPFILTERS ( FactOrders[IsMeasured] = TRUE () ) )
```

### Average Promised Days

Mean calendar days from purchase to the promised date, for measured deliveries.

```dax
Average Promised Days =
CALCULATE ( AVERAGE ( FactOrders[PromisedDays] ), KEEPFILTERS ( FactOrders[IsMeasured] = TRUE () ) )
```

### Average Delay Days

Mean calendar days past the promised date, late orders only.

```dax
Average Delay Days =
CALCULATE ( AVERAGE ( FactOrders[DelayDays] ), KEEPFILTERS ( FactOrders[IsLate] = TRUE () ) )
```

### Median Delay Days

Median calendar days past the promised date, late orders only.

```dax
Median Delay Days =
CALCULATE ( MEDIAN ( FactOrders[DelayDays] ), KEEPFILTERS ( FactOrders[IsLate] = TRUE () ) )
```

## Order lifecycle

### Orders With Valid Stages

Measured deliveries whose four timestamps all exist and are in order. Base of all stage durations.

```dax
Orders With Valid Stages =
IF (
    [Measured Deliveries] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[StageCheck] = "Valid" ) ) + 0
)
```

### Average Approval Days

Mean days from purchase to payment approval.

```dax
Average Approval Days =
CALCULATE ( AVERAGE ( FactOrders[ApprovalDays] ), KEEPFILTERS ( FactOrders[StageCheck] = "Valid" ) )
```

### Average Handling Days

Mean days from approval to carrier handover (seller handling).

```dax
Average Handling Days =
CALCULATE ( AVERAGE ( FactOrders[HandlingDays] ), KEEPFILTERS ( FactOrders[StageCheck] = "Valid" ) )
```

### Average Transit Days

Mean days from carrier handover to delivery.

```dax
Average Transit Days =
CALCULATE ( AVERAGE ( FactOrders[TransitDays] ), KEEPFILTERS ( FactOrders[StageCheck] = "Valid" ) )
```

### Median Approval Days

Median days from purchase to payment approval.

```dax
Median Approval Days =
CALCULATE ( MEDIAN ( FactOrders[ApprovalDays] ), KEEPFILTERS ( FactOrders[StageCheck] = "Valid" ) )
```

### Median Handling Days

Median days from approval to carrier handover.

```dax
Median Handling Days =
CALCULATE ( MEDIAN ( FactOrders[HandlingDays] ), KEEPFILTERS ( FactOrders[StageCheck] = "Valid" ) )
```

### Median Transit Days

Median days from carrier handover to delivery.

```dax
Median Transit Days =
CALCULATE ( MEDIAN ( FactOrders[TransitDays] ), KEEPFILTERS ( FactOrders[StageCheck] = "Valid" ) )
```

### Late Dispatch Orders

Measured deliveries handed to the carrier after the latest seller shipping deadline on the order.

```dax
Late Dispatch Orders =
IF (
    [Measured Deliveries] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[DispatchOutcome] = "After deadline" ) ) + 0
)
```

### Late Dispatch Rate

Late dispatch orders divided by measured deliveries with a known handover time and deadline.

```dax
Late Dispatch Rate =
DIVIDE ( [Late Dispatch Orders] + 0, CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[DispatchOutcome] <> "Not known" ) ) )
```

## Customer experience

### Reviewed Orders

Orders with at least one review. The latest review counts.

```dax
Reviewed Orders =
COUNT ( FactOrders[ReviewScore] )
```

### Review Coverage

Reviewed orders divided by total orders.

```dax
Review Coverage =
DIVIDE ( [Reviewed Orders] + 0, [Total Orders] )
```

### Average Review Score

Mean latest score per reviewed order, 1 to 5.

```dax
Average Review Score =
AVERAGE ( FactOrders[ReviewScore] )
```

### Negative Reviews

Reviewed orders with score 1 or 2.

```dax
Negative Reviews =
IF (
    [Reviewed Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[ReviewScore] IN { 1, 2 } ) ) + 0
)
```

### Neutral Reviews

Reviewed orders with score 3.

```dax
Neutral Reviews =
IF (
    [Reviewed Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[ReviewScore] = 3 ) ) + 0
)
```

### Positive Reviews

Reviewed orders with score 4 or 5.

```dax
Positive Reviews =
IF (
    [Reviewed Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[ReviewScore] IN { 4, 5 } ) ) + 0
)
```

### Negative Review Rate

Negative reviews divided by reviewed orders.

```dax
Negative Review Rate =
DIVIDE ( [Negative Reviews] + 0, [Reviewed Orders] )
```

### Neutral Review Rate

Neutral reviews divided by reviewed orders.

```dax
Neutral Review Rate =
DIVIDE ( [Neutral Reviews] + 0, [Reviewed Orders] )
```

### Positive Review Rate

Positive reviews divided by reviewed orders.

```dax
Positive Review Rate =
DIVIDE ( [Positive Reviews] + 0, [Reviewed Orders] )
```

## Volume-adjusted comparison

### Marketplace Late Rate

Late delivery rate of the whole marketplace in the selected months.

```dax
Marketplace Late Rate =
CALCULATE (
    [Late Delivery Rate],
    REMOVEFILTERS ( DimSeller ),
    REMOVEFILTERS ( DimCategory ),
    REMOVEFILTERS ( DimState )
)
```

### Expected Late Orders

Late orders the selection would have at the marketplace late rate of each purchase month.

```dax
Expected Late Orders =
SUMX (
    VALUES ( DimDate[MonthStart] ),
    [Measured Deliveries] * [Marketplace Late Rate]
)
```

### Excess Late Orders

Late orders minus expected late orders. Positive means worse than the marketplace.

```dax
Excess Late Orders =
IF ( [Measured Deliveries] > 0, [Late Orders] - [Expected Late Orders] )
```

### Excess Late Orders (ranked)

Excess late orders, only for selections with at least 50 measured deliveries. Used for rankings.

```dax
Excess Late Orders (ranked) =
IF ( [Measured Deliveries] >= 50, [Excess Late Orders] )
```

### Share of Late Orders

Share of all late orders in the selected months.

```dax
Share of Late Orders =
DIVIDE (
    [Late Orders] + 0,
    CALCULATE ( [Late Orders], REMOVEFILTERS ( DimSeller ), REMOVEFILTERS ( DimCategory ), REMOVEFILTERS ( DimState ) )
)
```

### Share of Deliveries

Share of all measured deliveries in the selected months.

```dax
Share of Deliveries =
DIVIDE (
    [Measured Deliveries] + 0,
    CALCULATE ( [Measured Deliveries], REMOVEFILTERS ( DimSeller ), REMOVEFILTERS ( DimCategory ), REMOVEFILTERS ( DimState ) )
)
```

## Data quality

### Order Items

Order item rows.

```dax
Order Items =
COUNTROWS ( FactOrderItems )
```

### Item Value

Sum of item prices in BRL, each item counted once.

```dax
Item Value =
SUM ( FactOrderItems[Price] )
```

### Freight Value

Sum of item freight in BRL, each item counted once.

```dax
Freight Value =
SUM ( FactOrderItems[Freight] )
```

### Orders Without Items

Orders with no item rows. They have no seller or category.

```dax
Orders Without Items =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[ItemCount] = 0 ) ) + 0
)
```

### Delivered Without Date

Delivered orders without a delivery date. Left out of delivery KPIs.

```dax
Delivered Without Date =
IF (
    [Total Orders] > 0,
    CALCULATE (
        COUNTROWS ( FactOrders ),
        KEEPFILTERS ( FactOrders[OrderStatus] = "Delivered" ),
        KEEPFILTERS ( FactOrders[IsMeasured] = FALSE () )
    ) + 0
)
```

### Out of Sequence Orders

Measured deliveries whose timestamps are in an impossible order. Left out of stage durations only.

```dax
Out of Sequence Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[StageCheck] = "Out of sequence" ) ) + 0
)
```

### Missing Stage Orders

Measured deliveries without an approval or handover time. Left out of stage durations only.

```dax
Missing Stage Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[StageCheck] = "Missing timestamp" ) ) + 0
)
```

### Multi-seller Orders

Orders with items from more than one seller.

```dax
Multi-seller Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[SellerCount] > 1 ) ) + 0
)
```

### Multi-review Orders

Orders with more than one review.

```dax
Multi-review Orders =
IF (
    [Total Orders] > 0,
    CALCULATE ( COUNTROWS ( FactOrders ), KEEPFILTERS ( FactOrders[ReviewCount] > 1 ) ) + 0
)
```
