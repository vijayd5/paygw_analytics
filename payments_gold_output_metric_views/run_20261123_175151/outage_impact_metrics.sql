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
