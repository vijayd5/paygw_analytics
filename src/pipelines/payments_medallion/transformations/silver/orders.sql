CREATE OR REFRESH STREAMING TABLE paygw.payments_silver.orders (
  CONSTRAINT valid_order_id EXPECT (order_id IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT valid_customer EXPECT (customer_id IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT positive_amount EXPECT (amount > 0) ON VIOLATION DROP ROW,
  CONSTRAINT valid_order_date EXPECT (
    order_timestamp <= current_timestamp()
  ) ON VIOLATION DROP ROW
)
AS
SELECT DISTINCT
  CAST(order_id AS BIGINT) AS order_id,
  CAST(customer_id AS BIGINT) AS customer_id,
  CAST(product_id AS BIGINT) AS product_id,
  CAST(channel AS STRING) AS channel,
  CAST(amount AS DECIMAL(18,2)) AS amount,
  to_timestamp(order_timestamp) AS order_timestamp,
  CAST(currency AS STRING) AS currency,
  CAST(NULL AS STRING) AS source_file,
  CAST(NULL AS TIMESTAMP) AS arrival_time
FROM STREAM(paygw.payments_bronze.orders_raw);
