CREATE OR REFRESH PRIVATE MATERIALIZED VIEW paygw.payments_silver.orders_reconciliation (
  CONSTRAINT order_loss_within_threshold EXPECT (
    lost_order_pct <= CAST(${max_order_loss_pct} AS DECIMAL(18,4))
  ) ON VIOLATION FAIL UPDATE
)
AS
WITH bronze AS (
  SELECT COUNT(DISTINCT CAST(order_id AS BIGINT)) AS total_orders
  FROM paygw.payments_bronze.orders_raw
),
silver AS (
  SELECT COUNT(DISTINCT order_id) AS total_orders
  FROM paygw.payments_silver.orders
)
SELECT
  bronze.total_orders AS bronze_orders,
  silver.total_orders AS silver_orders,
  CAST(bronze.total_orders - silver.total_orders AS DECIMAL(18,4)) /
    NULLIF(bronze.total_orders, 0) * 100 AS lost_order_pct
FROM bronze CROSS JOIN silver;
