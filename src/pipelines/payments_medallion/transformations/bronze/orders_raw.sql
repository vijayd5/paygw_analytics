CREATE OR REFRESH STREAMING TABLE paygw.payments_bronze.orders_raw
AS
SELECT
  *,
  _metadata.file_path AS source_file,
  current_timestamp() AS arrival_time
FROM STREAM read_files(
  '${landing_path}/orders/*.csv',
  format => 'csv',
  header => true,
  inferColumnTypes => true
);
