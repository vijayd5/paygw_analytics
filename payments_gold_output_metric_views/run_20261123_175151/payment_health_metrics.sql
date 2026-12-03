CREATE OR REPLACE VIEW paygw.payments_gold.payment_health_metrics
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
source: paygw.payments_gold.gateway_health_hourly
comment: "Governed hourly payment-attempt and failure-rate metrics by gateway."
dimensions:
  - name: Payment Hour
    expr: hour_timestamp
    comment: "UTC hour bucket for payment gateway activity."
    display_name: Payment Hour
    synonyms: [Hour, Hourly Timestamp]
  - name: Payment Date
    expr: "TO_DATE(hour_timestamp)"
    comment: "UTC calendar date for the payment hour."
    display_name: Payment Date
    synonyms: [Date]
  - name: Gateway
    expr: gateway
    comment: "Payment gateway associated with the hourly attempt and failure counts."
    display_name: Gateway
    synonyms: [Payment Provider]
measures:
  - name: Payment Attempts
    expr: SUM(attempts)
    comment: "Total payment attempts, including retries."
    display_name: Payment Attempts
    synonyms: [Attempts]
  - name: Failed Payment Attempts
    expr: SUM(failures)
    comment: "Payment attempts recorded as failed, including retries."
    display_name: Failed Payment Attempts
    synonyms: [Failed Attempts]
  - name: Payment Failure Rate
    expr: "MEASURE(`Failed Payment Attempts`) / MEASURE(`Payment Attempts`)"
    comment: "Failed payment attempts divided by total attempts; recomputed from counts rather than averaging hourly rates."
    display_name: Payment Failure Rate
    synonyms: [Failure Rate]
$$;
