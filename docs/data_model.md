# Data model

```mermaid
erDiagram
    DimDate ||--o{ FactOrders : "purchase date"
    DimState ||--o{ FactOrders : "customer state"
    FactOrders ||--o{ FactOrderItems : "order"
    DimSeller ||--o{ FactOrderItems : "seller"
    DimCategory ||--o{ FactOrderItems : "category"
```

The same model in Power BI Desktop:

![Model view in Power BI Desktop](images/power_bi_model_view.png)

## Tables

| Table | Grain | Rows |
|---|---|---:|
| FactOrders | One order | 99,441 |
| FactOrderItems | One order item | 112,650 |
| DimDate | One day, September 2016 to October 2018 | 791 |
| DimState | One Brazilian state, with its macro-region | 27 |
| DimSeller | One seller | 3,095 |
| DimCategory | One product category | 74 |

## Relationships

| From (many) | To (one) | Filter direction | Why |
|---|---|---|---|
| FactOrders | DimDate | Single, date to orders | Standard |
| FactOrders | DimState | Single, state to orders | Standard |
| FactOrderItems | DimSeller | Single, seller to items | Standard |
| FactOrderItems | DimCategory | Single, category to items | Standard |
| FactOrderItems | FactOrders | **Both** | A seller or category filter must reach the orders |

## Design decisions

- **Order facts live on the order.** Status, dates, delays and the latest review are stored once per order, so no measure has to remove duplicates.
- **The two-way filter is safe here.** Orders and items are connected by one path, and no other table links to both, so there is no ambiguity. A seller filter keeps the orders with a matching item, and each order is still counted once.
- **Date means purchase date.** It is the only date every order has.
- **Region means customer state.** The seller's state is an attribute of DimSeller.
