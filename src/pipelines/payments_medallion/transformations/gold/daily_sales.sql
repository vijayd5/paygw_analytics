CREATE OR REFRESH MATERIALIZED VIEW paygw.payments_gold.daily_sales
AS
WITH successful_orders AS (
  SELECT
    o.order_id,
    o.customer_id,
    o.amount,
    to_date(o.order_timestamp) AS sales_date,
    p.gateway
  FROM paygw.payments_silver.orders o
  LEFT JOIN (
    SELECT DISTINCT order_id, gateway
    FROM paygw.payments_silver.payments
    WHERE status = 'succeeded'
  ) p ON o.order_id = p.order_id
),
failed_orders AS (
  SELECT DISTINCT order_id, amount
  FROM paygw.payments_silver.orders o
  LEFT JOIN paygw.payments_silver.payments p USING (order_id)
  WHERE p.status = 'failed'
)
SELECT
  sales_date,
  COUNT(DISTINCT order_id) AS orders,
  CAST(SUM(amount) AS DECIMAL(18,2)) AS revenue,
  CAST(SUM(CASE
    WHEN order_id IN (SELECT order_id FROM failed_orders)
    THEN amount ELSE 0 END) AS DECIMAL(18,2)) AS lost_revenue
FROM successful_orders
GROUP BY sales_date;
