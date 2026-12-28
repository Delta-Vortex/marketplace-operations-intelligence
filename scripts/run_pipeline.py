"""Independent DuckDB pipeline: raw CSV files -> prepared tables -> KPIs and analysis.

It reads only the original files. It never reads anything produced by Power BI.
"""
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
DATABASE = ROOT / "data" / "marketplace.duckdb"
RESULTS = ROOT / "validation" / "sql_results"
SOURCES = {
    "raw_orders": "olist_orders_dataset.csv",
    "raw_items": "olist_order_items_dataset.csv",
    "raw_reviews": "olist_order_reviews_dataset.csv",
    "raw_customers": "olist_customers_dataset.csv",
    "raw_sellers": "olist_sellers_dataset.csv",
    "raw_products": "olist_products_dataset.csv",
    "raw_translation": "product_category_name_translation.csv",
    "raw_payments": "olist_order_payments_dataset.csv",
}
SCRIPTS = ("01_prepare.sql", "02_kpis.sql", "03_data_quality.sql", "04_analysis.sql")


def main() -> None:
    RESULTS.mkdir(parents=True, exist_ok=True)
    DATABASE.unlink(missing_ok=True)
    con = duckdb.connect(str(DATABASE))
    for table, file in SOURCES.items():
        # Everything is loaded as text, so no value is changed before the documented rules run
        path = str(RAW / file).replace("'", "''")
        con.execute(f"""CREATE TABLE {table} AS SELECT * FROM read_csv('{path}',
                        header = true, all_varchar = true, quote = '"', escape = '"')""")
    for script in SCRIPTS:
        print(f"Running sql/{script}")
        con.execute((ROOT / "sql" / script).read_text(encoding="utf-8"))
    views = [r[0] for r in con.execute(r"""
        SELECT view_name FROM duckdb_views()
        WHERE view_name SIMILAR TO '(kpi|dq|an)_.*' ORDER BY 1""").fetchall()]
    for view in views:
        con.execute(f"SELECT * FROM {view}").df().to_csv(
            RESULTS / f"{view}.csv", index=False, lineterminator="\n", float_format="%.6f")
    print(f"Wrote {len(views)} result files to {RESULTS.relative_to(ROOT).as_posix()}")
    print(con.execute("SELECT * FROM kpi_headline").df().T.to_string(header=False))
    con.close()


if __name__ == "__main__":
    main()
