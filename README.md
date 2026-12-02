# BigQuery → Databricks Migration (End to End)

A hands-on migration project built to back up the Databricks Partners **Delivery Expert – Execution: BigQuery Migration** credential.

A legacy analytics stack (Postgres → BigQuery stored procedures → Power BI) is migrated to Databricks (Postgres → bronze/silver/gold notebooks → Lakeflow Job → Unity Catalog metric view → AI/BI dashboard). Every layer is validated against the legacy numbers.

> Built on **Databricks Free Edition** with **synthetic data**. For learning and demonstration only.

---

## Architecture

```mermaid
flowchart LR
    PG[(Neon PostgreSQL<br/>source, unchanged)]

    subgraph Legacy
        BQ[BigQuery<br/>raw → silver → gold<br/>stored procedures]
        PBI[Power BI<br/>M query + DAX]
        BQ --> PBI
    end

    subgraph Databricks
        FED[Lakehouse Federation<br/>live connection]
        NB[Notebooks<br/>bronze → silver → gold]
        JOB[Lakeflow Job]
        MV[Unity Catalog<br/>metric view]
        DASH[AI/BI dashboard]
        FED --> NB --> MV --> DASH
        JOB -. orchestrates .-> NB
    end

    PG -->|loaded with a Colab notebook| BQ
    PG --> FED
```

| Layer | Legacy | Migrated to Databricks |
|---|---|---|
| Source | Postgres (Neon) | Same Postgres, live via Lakehouse Federation |
| Landing | BigQuery `raw` | Bronze tables |
| Cleaning | `silver.sp_clean_data` | `01_clean_silver` notebook |
| Aggregation | `gold.sp_build_gold` | `02_build_gold` notebook |
| Orchestration | `CALL` statements | Lakeflow Job (4 tasks) |
| Measures | DAX | Unity Catalog metric view |
| Report | Power BI | AI/BI dashboard |

---

## The data

Synthetic e-commerce data, seeded with deliberate quality problems so the cleaning logic has real work to do.

| Table | Rows | Problems seeded |
|---|---|---|
| `customers` | 500 | NULL emails, messy country text (`IN`, `india`, `India`, `UK`, …) |
| `products` | 50 | — |
| `orders` | 5,060 | 60 duplicate orders, orphan customer IDs, mixed-case status |
| `order_items` | 12,000 | Zero and negative quantities |

---

## Validation

The same five checks were run on both platforms.

| Check | BigQuery | Databricks |
|---|---|---|
| Cleaned orders (`silver.orders`) | 4,824 | 4,824 |
| Order items (`silver.order_items`) | 9,692 | 9,692 |
| Fact rows (`gold.fact_sales`) | 4,794 | 4,794 |
| Total revenue | 2,443,408.64 | 2,443,408.64 |
| Customers (`gold.customer_ltv`) | 494 | 494 |

Dashboard counters (Year, Category and Country filters on *All*):

| Counter | Power BI | Databricks |
|---|---|---|
| Total Revenue | 2.44M | 2.44M |
| Orders | 2,087 | 2,087 |
| Customers | 494 | 494 |
| Units Sold | 9,610 | 9,610 |
| AOV | 1.17K | 1.17K |
| Revenue LY | 1.32M | 1.32M |

---

## From DAX to a metric view

| DAX | Metric view measure |
|---|---|
| `Total Revenue = SUM(fact_sales[net_amount])` | `SUM(net_amount) FILTER (WHERE period_type = 'CY')` |
| `Orders = DISTINCTCOUNT(fact_sales[order_id])` | `COUNT(DISTINCT order_id) FILTER (WHERE period_type = 'CY')` |
| `Customers = DISTINCTCOUNT(fact_sales[customer_id])` | `COUNT(DISTINCT customer_id) FILTER (WHERE period_type = 'CY')` |
| `Units Sold = SUM(fact_sales[quantity])` | `SUM(quantity) FILTER (WHERE period_type = 'CY')` |
| `AOV = DIVIDE([Total Revenue], [Orders])` | revenue / `NULLIF(orders, 0)` |
| `Revenue LY = CALCULATE([Total Revenue], SAMEPERIODLASTYEAR('Date'[Date]))` | `SUM(net_amount) FILTER (WHERE period_type = 'LY')` |

### Why a helper view?

`SAMEPERIODLASTYEAR` shifts the dates in the current filter context, so it works at any grain (total, year, month, country). A window measure only behaves that way when the ordering field is in the query.

The fix is `fact_sales_yoy`, a helper view that holds every sale twice: once as itself (`CY`) and once with its date moved forward one year (`LY`). Any slice by year, month, country or category then picks up last year's rows automatically, and Revenue LY matches Power BI.

---

## Repository layout

```
.
├── 01_source_postgres/     seed.sql
├── 02_bigquery_legacy/     stored_procedures.sql, validation.sql, run_pipeline.sql
├── 03_powerbi/             m_query.pq, dax_measures.md, bigquery.pbit
├── 04_databricks/          bronze_ingestion, 01_clean_silver, 02_build_gold,
│                           validation, 04_semantic_layer
├── 05_metric_view/         fact_sales_yoy.sql, sales_metrics.sql
├── docs/                   screenshots and the architecture diagram
└── README.md
```

---

## How to reproduce

1. **Source.** Create a free Neon project. Run `01_source_postgres/seed.sql` in the Neon SQL editor. Add the cursor columns (`updated_at`, `row_id`) if you plan to use Lakeflow Connect.
2. **Legacy side.** In the BigQuery sandbox, create the datasets `raw`, `silver` and `gold` in the same location. Load the four tables from Postgres with a Colab notebook (the sandbox has no external connectors). Create and run the procedures in `02_bigquery_legacy/`.
3. **Power BI.** Open `03_powerbi/bigquery.pbit`, connect it to the BigQuery `gold` dataset in **Import** mode, and mark the `Date` table as a date table.
4. **Databricks connection.** Create a PostgreSQL connection and a foreign catalog (`neon_pg_catalog`). On Free Edition, complete identity verification so outbound access is available.
5. **Pipeline.** Run the notebooks in `04_databricks/`, or create the Lakeflow Job: `00_ingest_bronze` → `clean_silver` → `build_gold` → `04_semantic_layer`. The catalog in this project is named `bigquery`; adjust the three-part names if yours differs.
6. **Semantic layer.** Run `05_metric_view/fact_sales_yoy.sql` and then `sales_metrics.sql`.
7. **Dashboard.** Create an AI/BI dashboard using the metric view for the counters, and `fact_sales` for the order-records table.

---

## Notes and limitations

- **How the BigQuery side was loaded:** from the same Postgres with a Colab notebook, because the free BigQuery sandbox has no external connectors. The Databricks side reads Postgres live.
- **Time-intelligence:** the dashboards use the core measures above. The metric view YAML also defines `yoy_pct` and `revenue_ytd`; these were not validated against Power BI and are not shown on either dashboard. `TOTALYTD` has no one-to-one metric view equivalent.
- **Not a performance or cost study.** Nothing here measures speed or cost.
- **Free tiers:** Databricks Free Edition is for non-commercial use, and quotas apply.

---

## Security

No credentials are stored in this repository. Connection details are entered at runtime (the Colab notebook uses `getpass`). Rotate any credential that was ever shown in a screenshot.
