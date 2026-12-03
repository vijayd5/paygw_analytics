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
