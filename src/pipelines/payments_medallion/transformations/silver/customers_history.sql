CREATE OR REFRESH STREAMING TABLE paygw.payments_silver.customers_history;

CREATE FLOW customers_history_flow AS AUTO CDC INTO paygw.payments_silver.customers_history
FROM STREAM(paygw.payments_bronze.customers_cdc_raw)
KEYS (customer_id)
APPLY AS DELETE WHEN operation = 'DELETE'
SEQUENCE BY to_timestamp(effective_from)
COLUMNS customer_id, region, tier, effective_from
STORED AS SCD TYPE 2;
