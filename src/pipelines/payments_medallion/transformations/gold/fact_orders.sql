CREATE OR REFRESH MATERIALIZED VIEW paygw.payments_gold.fact_orders
AS
SELECT
  o.order_id,
  o.customer_id,
  o.product_id,
  o.channel,
  o.amount,
  o.order_timestamp,
  to_date(o.order_timestamp) AS order_date,
  hour(o.order_timestamp) AS order_hour,
  o.currency,
  ch.region,
  ch.tier,
  p.gateway,
  p.status AS payment_status,
  p.attempt_number,
  p.latency_ms,
  p.refund_amount
FROM paygw.payments_silver.orders o
LEFT JOIN paygw.payments_silver.customers_history ch
  ON o.customer_id = ch.customer_id
 AND o.order_timestamp >= ch.__START_AT
 AND (ch.__END_AT IS NULL OR o.order_timestamp < ch.__END_AT)
LEFT JOIN paygw.payments_silver.payments p
  ON o.order_id = p.order_id;
