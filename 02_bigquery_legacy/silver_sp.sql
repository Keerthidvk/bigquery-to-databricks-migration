CREATE OR REPLACE PROCEDURE silver.sp_clean_data()
BEGIN
  CREATE OR REPLACE TABLE silver.customers AS
  SELECT customer_id, name, email,
    CASE UPPER(TRIM(country))
      WHEN 'IN' THEN 'India'   WHEN 'INDIA' THEN 'India'
      WHEN 'USA' THEN 'United States' WHEN 'UNITED STATES' THEN 'United States'
      WHEN 'UK' THEN 'United Kingdom' WHEN 'GERMANY' THEN 'Germany'
      ELSE 'Unknown' END AS country
  FROM raw.customers;

  CREATE OR REPLACE TABLE silver.orders AS
  SELECT order_id, customer_id, CAST(order_date AS DATE) AS order_date,
         LOWER(TRIM(status)) AS status
  FROM raw.orders
  WHERE customer_id IN (SELECT customer_id FROM raw.customers)
  QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_date) = 1;

  CREATE OR REPLACE TABLE silver.order_items AS
  SELECT i.order_id, i.product_id, i.quantity
  FROM raw.order_items i
  JOIN silver.orders o USING (order_id)
  WHERE i.quantity > 0;
END;

CREATE OR REPLACE PROCEDURE gold.sp_build_gold()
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