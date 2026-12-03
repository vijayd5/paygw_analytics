CREATE OR REFRESH STREAMING TABLE paygw.payments_bronze.customers_cdc_raw
AS
SELECT
  *,
  _metadata.file_path AS source_file,
  current_timestamp() AS arrival_time
FROM STREAM read_files(
  '${landing_path}/customers/*.csv',
  format => 'csv',
  header => true,
  inferColumnTypes => true
);
