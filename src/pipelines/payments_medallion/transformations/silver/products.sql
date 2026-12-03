CREATE OR REFRESH MATERIALIZED VIEW paygw.payments_silver.products
AS
SELECT
  CAST(product_id AS BIGINT) AS product_id,
  CAST(product_name AS STRING) AS product_name,
  CAST(category AS STRING) AS category,
  CAST(list_price AS DECIMAL(18,2)) AS list_price
FROM paygw.payments_bronze.products_raw;
