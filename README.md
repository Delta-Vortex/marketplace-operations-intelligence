# Marketplace Operations Intelligence

An interactive Power BI report on delivery reliability and customer reviews for 99,441 marketplace orders, checked against an independent SQL calculation.

> **Portfolio simulation.** The business request, the reviews and the manager are simulated. The data is a real, public dataset. This is not commercial work.

![Executive overview page](docs/images/01_executive_overview.png)

## The request

Management received complaints about late deliveries and unhappy customers. They need to know where delivery fails, whether delays go together with poor reviews, and what to investigate first.

## Key results

| | |
|---|---|
| Late delivery rate | 6.8% of 96,470 measured deliveries |
| January to July, 2017 to 2018 | Late rate up from 3.63% to 7.94% |
| Median delivery time | 10.2 days |
| Negative reviews | 62.4% of late orders, 9.3% of on-time orders |
| Power BI figures matching SQL | 25,603 of 25,603 |

- **Delivery got faster but less reliable.** The median time fell while the late rate more than doubled.
- **The time is lost in carrier transit.** It accounts for 87% of the difference between late and on-time orders.
- **Rio de Janeiro comes first.** It has 13% of deliveries and 23% of late orders.
- **The last month is misleading.** August 2018 shows 6.2% late, but 8.9% when only orders due by the data cutoff are counted.

These are associations, not proof of cause. More in [findings and recommendations](docs/findings.md).

## The report

| Page | Question it answers |
|---|---|
| Executive overview | Are we keeping our delivery promises, and how do customers respond? |
| [Delivery performance](docs/images/02_delivery_performance.png) | How late are we, and where in the order lifecycle is time lost? |
| [Customer experience](docs/images/03_customer_experience.png) | How do delays relate to review scores? |
| [Seller and regional performance](docs/images/04_seller_and_regional_performance.png) | Where should operations look first? |
| [Data quality](docs/images/05_data_quality.png) | What was in the source, and how was it treated? |

Purchase month, region, customer state, category and seller filters apply across all pages.

## How it works

```mermaid
flowchart LR
    A[Olist CSV files] --> B[Power Query] --> C[Data model and DAX] --> D[Power BI report]
    A --> E[DuckDB SQL] --> F[SQL results and analysis]
    C --> G{Reconciliation}
    F --> G
```

Power Query prepares the data for the report. DuckDB prepares it again from the original files, so a preparation error on either side shows up as a difference.

## Run it

```
python -m venv .venv
.venv\Scripts\python -m pip install -r requirements.txt
.venv\Scripts\python scripts\download_data.py
.venv\Scripts\python scripts\run_pipeline.py
.venv\Scripts\python -m pytest
```

To open the report with data, follow the [refresh guide](docs/refresh_guide.md).

## Documentation

| Document | Content |
|---|---|
| [Findings](docs/findings.md) | Answers, evidence and recommended actions |
| [Business rules](docs/business_rules.md) | KPI definitions, denominators and the observation cutoff |
| [Data quality](docs/data_quality.md) | Sources, issues found and treatment |
| [Data model](docs/data_model.md) | Tables, relationships and filter directions |
| [Power Query](docs/power_query.md) | Transformations |
| [DAX measures](docs/dax_measures.md) | Every measure with its definition |
| [Validation](docs/validation.md) | Reconciliation, filter tests and automated tests |
| [Assumptions and limitations](docs/assumptions_and_limitations.md) | What the figures can and cannot show |

## Tools

Power BI Desktop (PBIP, PBIR and TMDL), Power Query, DAX, DuckDB, SQL and Python.

## Data source

Olist, [Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), Kaggle, licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). The source files are not included. The data was cleaned, classified and aggregated for this project. The result files in `validation` are derived from it and carry the same licence.
