CREATE OR REFRESH MATERIALIZED VIEW paygw.payments_gold.customer_outage_impact
AS
WITH outage_orders AS (
  SELECT
    o.order_id,
    o.customer_id,
    o.amount,
    o.order_timestamp,
    ch.tier,
    ch.region,
    p.gateway
  FROM paygw.payments_silver.orders o
  JOIN paygw.payments_silver.customers_history ch
    ON o.customer_id = ch.customer_id
   AND o.order_timestamp >= ch.__START_AT
   AND (ch.__END_AT IS NULL OR o.order_timestamp < ch.__END_AT)
  JOIN paygw.payments_silver.payments p
    ON o.order_id = p.order_id
  WHERE o.order_timestamp BETWEEN CAST('${outage_start}' AS TIMESTAMP)
                             AND CAST('${outage_end}' AS TIMESTAMP)
),
aggregated AS (
  SELECT
    customer_id,
    MAX(region) AS region,
    MAX(tier) AS tier_at_outage,
    COUNT(DISTINCT order_id) AS outage_orders,
    CAST(SUM(CASE WHEN gateway = 'NimbusPay' THEN amount ELSE 0 END) AS DECIMAL(18,2)) AS nimbus_outage_revenue,
    CAST(SUM(CASE WHEN gateway = 'NimbusPay' THEN amount ELSE 0 END) AS DECIMAL(18,2)) AS estimated_lost_revenue
  FROM outage_orders
  GROUP BY customer_id
)
SELECT
  a.*,
  CASE WHEN EXISTS (
    SELECT 1
    FROM paygw.payments_silver.customers_history h
    WHERE h.customer_id = a.customer_id
      AND h.tier <> a.tier_at_outage
      AND h.__START_AT <= CAST('${outage_end}' AS TIMESTAMP) + INTERVAL 14 DAYS
  ) THEN TRUE ELSE FALSE END AS downgraded
FROM aggregated a;
