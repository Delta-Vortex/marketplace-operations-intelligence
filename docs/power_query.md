# Power Query

Power Query reads the original CSV files. The code is in `powerbi/MarketplaceOperations.SemanticModel/definition`.

| Query | Loaded | What it does |
|---|---|---|
| `RawFolder` | Parameter | Folder with the CSV files |
| `stg_Orders` | No | Turns empty timestamps into null, then sets types |
| `stg_Items` | No | Sets types, with prices as fixed decimals |
| `stg_LatestReviews` | No | Finds the latest review per order (R8) and counts reviews |
| `stg_CustomerStates` | No | State per customer ID |
| `stg_ProductCategories` | No | Category per product, with "uncategorised" for missing values |
| `stg_Translations` | No | English names, with columns named by position because the file starts with a byte order mark |
| `stg_Sellers` | No | Seller ID and state |
| `FactOrders` | Yes | Reduces items to one row per order, joins state and review, then applies R3 to R6, R9 and R10 |
| `FactOrderItems` | Yes | Joins the category to each item |
| `DimSeller`, `DimCategory`, `DimState`, `DimDate` | Yes | Dimensions |

- **Review text contains line breaks,** so the files are read with full quote handling.
- **The latest review is found with a text key** of answer time, survey date, review ID and score. ISO timestamps sort correctly as text.
