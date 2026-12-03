CREATE OR REPLACE VIEW paygw.payments_gold.outage_order_outcomes_base AS
WITH per_order AS (
  SELECT
    order_id,
    MAX(customer_id) AS customer_id,
    MAX(order_date) AS order_date,
    MAX(order_hour) AS order_hour,
    MAX(region) AS region,
    MAX(channel) AS channel,
    MAX(tier) AS tier,
    MAX(amount) AS order_amount,
    MAX(CASE
      WHEN gateway = 'NimbusPay' AND payment_status = 'failed' THEN 1
      ELSE 0
    END) AS has_nimbus_failure,
    MAX(CASE
      WHEN payment_status = 'succeeded' THEN 1
      ELSE 0
    END) AS has_any_success
  FROM paygw.payments_gold.fact_orders
  WHERE order_timestamp BETWEEN TIMESTAMP '2026-09-24 10:00:00'
                            AND TIMESTAMP '2026-09-24 15:00:00'
  GROUP BY order_id
)
SELECT
  order_id,
  customer_id,
  order_date,
  order_hour,
  region,
  channel,
  tier,
  'NimbusPay' AS gateway,
  order_amount,
  has_nimbus_failure,
  has_any_success
FROM per_order
WHERE has_nimbus_failure = 1;
