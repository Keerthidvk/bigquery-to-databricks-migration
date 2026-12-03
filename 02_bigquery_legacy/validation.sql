SELECT 'silver_orders' AS check_name, CAST(COUNT(*) AS FLOAT64) AS bigquery_value FROM silver.orders
UNION ALL SELECT 'silver_items', CAST(COUNT(*) AS FLOAT64) FROM silver.order_items
UNION ALL SELECT 'fact_rows', CAST(COUNT(*) AS FLOAT64) FROM gold.fact_sales
UNION ALL SELECT 'total_revenue', ROUND(SUM(net_amount), 2) FROM gold.fact_sales
UNION ALL SELECT 'customers_in_ltv', CAST(COUNT(*) AS FLOAT64) FROM gold.customer_ltv;