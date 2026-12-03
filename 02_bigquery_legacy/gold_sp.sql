CREATE OR REPLACE PROCEDURE gold.sp_build_gold()
OPTIONS(strict_mode=false)
BEGIN
  CREATE OR REPLACE TABLE gold.fact_sales AS
  SELECT o.order_id, o.order_date, c.customer_id, c.country,
         p.product_id, p.category, i.quantity,
         i.quantity * p.unit_price AS net_amount
  FROM silver.order_items i
  JOIN silver.orders o    USING (order_id)
  JOIN silver.customers c USING (customer_id)
  JOIN raw.products p     USING (product_id)
  WHERE o.status = 'completed';

  CREATE OR REPLACE TABLE gold.daily_sales AS
  SELECT order_date, country, category,
         SUM(net_amount) AS revenue,
         COUNT(DISTINCT order_id) AS orders
  FROM gold.fact_sales
  GROUP BY 1, 2, 3;

  CREATE OR REPLACE TABLE gold.customer_ltv AS
  SELECT customer_id, country, SUM(net_amount) AS lifetime_value,
         COUNT(DISTINCT order_id) AS orders
  FROM gold.fact_sales
  GROUP BY 1, 2;
END;