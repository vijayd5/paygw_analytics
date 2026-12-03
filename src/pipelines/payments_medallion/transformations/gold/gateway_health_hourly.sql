CREATE OR REFRESH MATERIALIZED VIEW paygw.payments_gold.gateway_health_hourly
AS
SELECT
  gateway,
  date_trunc('hour', payment_timestamp) AS hour_timestamp,
  COUNT(*) AS attempts,
  COUNT(CASE WHEN status = 'failed' THEN 1 END) AS failures,
  CAST(
    COUNT(CASE WHEN status = 'failed' THEN 1 END) * 1.0 /
    NULLIF(COUNT(*), 0)
  AS DECIMAL(18,6)) AS failure_rate,
  AVG(CAST(latency_ms AS DECIMAL(18,2))) AS avg_latency_ms
FROM paygw.payments_silver.payments
GROUP BY gateway, date_trunc('hour', payment_timestamp);
