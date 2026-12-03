CREATE OR REFRESH STREAMING TABLE paygw.payments_silver.payments (
  CONSTRAINT known_payment_status EXPECT (
    status IN ('succeeded', 'failed', 'refunded')
  ) ON VIOLATION DROP ROW
)
AS
SELECT DISTINCT
  CAST(payment_id AS BIGINT) AS payment_id,
  CAST(order_id AS BIGINT) AS order_id,
  CAST(gateway AS STRING) AS gateway,
  CAST(attempt_number AS INT) AS attempt_number,
  CAST(status AS STRING) AS status,
  CAST(latency_ms AS DECIMAL(12,1)) AS latency_ms,
  to_timestamp(payment_timestamp) AS payment_timestamp,
  CAST(refund_amount AS DECIMAL(18,2)) AS refund_amount,
  CAST(NULL AS STRING) AS source_file,
  CAST(NULL AS TIMESTAMP) AS arrival_time
FROM STREAM(paygw.payments_bronze.payments_raw);
