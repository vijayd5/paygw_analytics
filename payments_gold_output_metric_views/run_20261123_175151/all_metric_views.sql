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

CREATE OR REPLACE VIEW paygw.payments_gold.sales_revenue_metrics
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
source: paygw.payments_gold.daily_sales
comment: "Governed daily sales metrics using the current Gold daily_sales definitions."
dimensions:
  - name: Sales Date
    expr: sales_date
    comment: "Calendar date for the daily sales aggregate."
    display_name: Sales Date
    synonyms: [Date, Order Date]
  - name: Sales Month
    expr: "DATE_TRUNC('MONTH', sales_date)"
    comment: "Calendar month containing the sales date."
    display_name: Sales Month
    synonyms: [Month]
measures:
  - name: Revenue
    expr: SUM(revenue)
    comment: "Sum of order amounts as defined by Gold daily_sales; the source does not restrict this measure to successfully settled payments."
    display_name: Revenue
    synonyms: [Sales Amount]
  - name: Orders
    expr: SUM(orders)
    comment: "Number of orders as defined by Gold daily_sales."
    display_name: Orders
    synonyms: [Order Count]
  - name: Gold Lost Revenue
    expr: SUM(lost_revenue)
    comment: "Gold daily_sales amount for orders with at least one failed payment attempt; the source does not exclude orders that later succeeded."
    display_name: Gold Lost Revenue
    synonyms: [Lost Revenue]
$$;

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

CREATE OR REPLACE VIEW paygw.payments_gold.outage_impact_metrics
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
source: paygw.payments_gold.outage_order_outcomes_base
comment: "Governed outage-window impact metrics based on one row per order after deduplicating NimbusPay payment retries."
dimensions:
  - name: Outage Date
    expr: order_date
    comment: "Calendar date of the order during the configured outage window."
    display_name: Outage Date
    synonyms: [Date, Order Date]
  - name: Outage Hour
    expr: order_hour
    comment: "Hour of the order during the configured outage window."
    display_name: Outage Hour
    synonyms: [Hour]
  - name: Region
    expr: "COALESCE(region, 'Unknown')"
    comment: "Customer region at order time; missing values are grouped as Unknown."
    display_name: Region
    synonyms: [Customer Region]
  - name: Channel
    expr: "COALESCE(channel, 'Unknown')"
    comment: "Order channel; missing values are grouped as Unknown."
    display_name: Channel
    synonyms: [Sales Channel]
  - name: Gateway
    expr: gateway
    comment: "Gateway with the failed attempt in this outage-specific model; currently NimbusPay."
    display_name: Gateway
    synonyms: [Payment Provider]
  - name: Tier
    expr: "COALESCE(tier, 'Unknown')"
    comment: "Customer tier at order time; missing values are grouped as Unknown."
    display_name: Tier
    synonyms: [Customer Tier]
  - name: Affected Customer ID
    expr: customer_id
    comment: "Synthetic customer identifier used to rank customers affected by a failed outage-window payment."
    display_name: Affected Customer ID
    synonyms: [Customer, Customer ID]
measures:
  - name: Failed Orders
    expr: "COUNT(1) FILTER (WHERE has_nimbus_failure = 1 AND has_any_success = 0)"
    comment: "Unique orders with a failed NimbusPay attempt in the outage window and no successful payment attempt."
    display_name: Failed Orders
    synonyms: [Unrecovered Failed Orders]
  - name: Lost Revenue
    expr: "SUM(order_amount) FILTER (WHERE has_nimbus_failure = 1 AND has_any_success = 0)"
    comment: "Order amount counted once for each outage-window order with a failed NimbusPay attempt and no successful payment attempt."
    display_name: Lost Revenue
    synonyms: [Unrecovered Revenue]
  - name: Affected Enterprise Customers
    expr: "COUNT(DISTINCT customer_id) FILTER (WHERE tier = 'Enterprise' AND has_nimbus_failure = 1)"
    comment: "Distinct enterprise customers with at least one failed NimbusPay attempt during the configured outage window."
    display_name: Affected Enterprise Customers
    synonyms: [Impacted Enterprise Customers]
$$;
