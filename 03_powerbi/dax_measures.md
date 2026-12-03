# DAX (legacy Power BI model)

## Date table (calculated table)

```dax
Date =
ADDCOLUMNS (
    CALENDAR ( DATE ( 2024, 1, 1 ), DATE ( 2025, 12, 31 ) ),
    "Year", YEAR ( [Date] ),
    "Month", FORMAT ( [Date], "MMM yyyy" ),
    "Month Start", DATE ( YEAR ( [Date] ), MONTH ( [Date] ), 1 )
)
```

Marked as the date table, with a one-to-many relationship
`Date[Date]` → `fact_sales[order_date]`.

## Measures (table: fact_sales)

```dax
Total Revenue = SUM ( fact_sales[net_amount] )

Orders = DISTINCTCOUNT ( fact_sales[order_id] )

Customers = DISTINCTCOUNT ( fact_sales[customer_id] )

Units Sold = SUM ( fact_sales[quantity] )

AOV = DIVIDE ( [Total Revenue], [Orders] )

Revenue LY =
CALCULATE ( [Total Revenue], SAMEPERIODLASTYEAR ( 'Date'[Date] ) )
```

## Present in the model but not migrated

```dax
YoY % = DIVIDE ( [Total Revenue] - [Revenue LY], [Revenue LY] )

Revenue YTD = TOTALYTD ( [Total Revenue], 'Date'[Date] )
```

## Mapping to the Databricks metric view

| DAX measure | Metric view measure |
|---|---|
| Total Revenue | `total_revenue` |
| Orders | `orders` |
| Customers | `customers` |
| Units Sold | `units_sold` |
| AOV | `aov` |
| Revenue LY | `revenue_ly` (date-shifted helper view `fact_sales_yoy`) |