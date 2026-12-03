# paygw_analytics — Payments Gateway Lakehouse

Declarative Automation Bundle (DAB) project: SDP pipeline `payments_medallion` in catalog `paygw`
(bronze → silver → gold) with outage-impact analytics, dashboard, and metric views.
Deployed as `[dev vijaykumar_oracle]` bundle; pipeline completed successfully 2026-11-23.

## Layout
- `src/pipelines/payments_medallion/transformations/` — 16 SQL datasets (4 bronze, 5 silver, 4 gold... incl. reconciliation + SCD history)
- `resources/` — pipeline yml + 2 job ymls + dashboard yml
- `databricks.yml` — bundle definition (outage window, schemas, landing path)
- `.landing-local/` — local landing source files
- `payments_gold_output_metric_views/` — generated metric view definitions
- `PAYGW_objects_lookup.csv` — full object inventory
- Step logs + flow diagrams (step1–step4)

## Re-create
1. `databricks bundle deploy` (update catalog/schema config in databricks.yml)
2. Upload landing files to the configured landing path
3. Start the pipeline; then run the metric-views job + incremental refresh job

## Note
Trial workspace — serverless; quota alerts monitor DBU spend.
