# Refresh the report

You need Windows and Power BI Desktop with support for Power BI projects (`.pbip`).

1. Download the source: `python scripts/download_data.py`. It checks that every file is the version this project was built on.
2. Open `powerbi/MarketplaceOperations.pbip`. The report opens without data, because data is not stored in the repository.
3. Go to **Home > Transform data > Edit parameters** and set `RawFolder` to the full path of `data/raw`, ending with a backslash.
4. Click **Refresh now**. On the test computer this took under a minute.
5. If a message says there are pending changes in your queries, click **Apply changes**. The data loads again and the figures stay the same.
6. Check the result: the Executive overview should show **99,441** total orders and a **6.8%** late rate.

If Power BI asks about privacy levels, choose **Organizational** for the folder.

## Using newer data

`download_data.py` stops if a file has changed. Before accepting a new version, review the observation cutoff (R1), which is set in `sql/01_prepare.sql` and in the `FactOrders` query, and the marked month in `DimDate`. The tests also hold the known issue counts, so they will show what changed.
