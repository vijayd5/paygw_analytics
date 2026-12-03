# Step 4 Installation Log - Orchestration and Incremental Load

Date: 2026-11-23

## Objective

Add a manually triggered job that incrementally updates the medallion pipeline, add one day of synthetic source files without replacing historical files, and verify that the new data reaches Gold.

## Outcome

The dev job is deployed and both the corrected historical baseline run and the incremental run completed successfully. The new date, 2026-10-23, is present in `gold.daily_sales` and `gold.gateway_health_hourly`.

There is one outstanding data issue: the Gold order-level fact table has no 2026-10-23 rows, even though its Silver-source query returns 548 rows. The pipeline reported the fact flow as completed and emitted no WARN or ERROR events. This discrepancy is recorded below; no full refresh or table deletion was run to address it.

## Job and Pipeline Configuration

| Setting | Value |
|---|---|
| Workspace profile | `mydefault_ai` |
| Job | `[dev vijaykumar_oracle] Payments Lakehouse Incremental Refresh` |
| Job ID | `1090461553100737` |
| Pipeline | `[dev vijaykumar_oracle] payments_medallion` |
| Pipeline ID | `06704928-69dc-45d2-99ab-3b4d614b7cab` |
| Compute | Serverless pipeline |
| Job performance target | `STANDARD` (manual batch workload, no tight latency requirement) |
| Trigger | Manual only; no schedule or file-arrival trigger |
| Concurrent runs | 1 |
| Task | `refresh_payments_medallion` |
| Pipeline task `full_refresh` | `false` |
| Failure notification | `vijaykumar.oracle@gmail.com` |
| Job tag | `aidevkit_project: payments_lakehouse` |

The job contains one pipeline task and does not run separate SQL or Python transformation tasks. Transformations remain in the declarative pipeline SQL.

## Step 4 Files and Implementation

- `resources/payments_incremental_refresh.job.yml` defines the manual job, the incremental pipeline task, failure email, job tag, concurrency limit, and `STANDARD` performance target.
- `src/data_gen/generate.py` supports an append-only `add-day` mode. It preserves existing local files, continues IDs from historical maxima, writes date-specific order/payment filenames, and refuses to generate the same day again when those files already exist.
- `src/pipelines/payments_medallion/transformations/silver/orders.sql` and `payments.sql` use streaming-compatible `SELECT DISTINCT` de-duplication rather than `ROW_NUMBER()`. Existing Silver metadata columns remain in the output schema.
- Strict bundle validation for both `dev` and `prod` passed before deployment. Only `dev` was deployed. Python syntax validation passed.

## Baseline Run and Corrective Change

The first real baseline attempt, job run `480984481262395`, failed because `ROW_NUMBER()` is unsupported on the streaming Silver DataFrames. The job wrapper was subsequently canceled while its failed pipeline update was retrying. This was not a full refresh, table drop, or data deletion.

The SQL de-duplication was then changed to `SELECT DISTINCT`, the bundle was validated and redeployed, and the corrected baseline completed:

| Item | Result |
|---|---|
| Job run | `444954309771514` |
| Pipeline update | `45dbc5e1-523f-4ff1-9e17-c0241f997cdc` |
| Pipeline update mode | Incremental, `full_refresh=false` |
| Job result | `SUCCESS` |

## Extra-Day Data Generation and Upload

Generated locally in add-day mode for `2026-10-23`. The add-day generator used the existing `.landing-local` history and did not clear or rewrite historical data.

| Source | Local file | Rows generated | First generated ID |
|---|---|---:|---:|
| Orders | `.landing-local\orders\part-20261023-0001.csv` | 520 | `order_id=1027297` |
| Payments | `.landing-local\payments\part-20261023-0001.csv` | 548 | `payment_id=5028833` |

The new IDs continue after the historical maxima (`order_id=1027296` and `payment_id=5028832`). Before upload, the landing directories contained the historical `part-0001.csv` through `part-0010.csv` files and did not contain either date-specific filename.

Uploaded only these two files, without the overwrite option, to:

- `/Volumes/paygw/paygw_schema/landing/orders/part-20261023-0001.csv`
- `/Volumes/paygw/paygw_schema/landing/payments/part-20261023-0001.csv`

The uploaded filenames were verified in the Unity Catalog volume.

## Incremental Job Run

| Item | Result |
|---|---|
| Job run | `618328881535082` |
| Pipeline update | `74078914-5cbd-47e3-9652-63e7002f8062` |
| Pipeline update mode | Incremental, `full_refresh=false` |
| Job result | `SUCCESS` |
| Pipeline warnings/errors | None found in the update log |

The update processed the date-specific files. The following counts were queried after completion:

| Check | Rows |
|---|---:|
| Bronze order rows from the new order file | 520 |
| Bronze payment rows from the new payment file | 548 |
| Silver orders with `order_timestamp` on 2026-10-23 | 520 |
| Silver payments with `payment_timestamp` on 2026-10-23 | 542 |
| Gold daily-sales rows for 2026-10-23 | 1 |
| Gold gateway-health aggregates for 2026-10-23 | 49 |

The Gold daily-sales result for 2026-10-23 is:

| Orders | Revenue | Lost revenue |
|---:|---:|---:|
| 520 | 173,792.60 | 3,205.51 |

## Final Unity Catalog Row Counts

Counts observed after the incremental update:

| Layer | Table | Rows |
|---|---|---:|
| Bronze | `paygw.payments_bronze.products_raw` | 40 |
| Bronze | `paygw.payments_bronze.customers_cdc_raw` | 5,080 |
| Bronze | `paygw.payments_bronze.orders_raw` | 27,817 |
| Bronze | `paygw.payments_bronze.payments_raw` | 29,380 |
| Silver | `paygw.payments_silver.products` | 40 |
| Silver | `paygw.payments_silver.customers_history` | 5,035 |
| Silver | `paygw.payments_silver.orders` | 27,115 |
| Silver | `paygw.payments_silver.payments` | 29,374 |
| Gold | `paygw.payments_gold.daily_sales` | 61 |
| Gold | `paygw.payments_gold.gateway_health_hourly` | 3,061 |
| Gold | `paygw.payments_gold.customer_outage_impact` | 93 |
| Gold | `paygw.payments_gold.fact_orders` | 28,082 |

## Outstanding Gold Fact Discrepancy

The pipeline update completed the `paygw.payments_gold.fact_orders` flow, but the table does not include the new date:

- `fact_orders` row count: 28,082.
- Maximum `fact_orders.order_date`: `2026-10-22`.
- `fact_orders` rows for `2026-10-23`: 0.
- The same left-join query over Silver orders, customer history, and payments returns 548 rows for `2026-10-23`.
- The incremental update log reports the fact flow as completed and contains no WARN or ERROR events.

The new day is verified in Gold daily sales and gateway health, but the order-level fact is not current for that day. This must be resolved before relying on `fact_orders` as the complete semantic-layer source. A full refresh, table drop, or delete was not performed. Per `PROJECT.md`, approval is required before any full refresh or destructive recovery is attempted.

## Observation

The incremental job completed successfully and processed the appended 2026-10-23 files through Bronze and Silver. Gold `daily_sales` and `gateway_health_hourly` contain the new date, but `fact_orders` does not: it ends at 2026-10-22 even though the corresponding Silver-side join returns 548 rows. The update log contains no warning or error explaining this discrepancy. Step 4 therefore verified incremental ingestion and two Gold outputs, while the Gold order-level fact remains incomplete.

## UI Verification Checklist

1. In Workflows, locate job ID `1090461553100737`; confirm it has no schedule, one pipeline task, a failure email, and a successful run `618328881535082`.
2. In the job task details, confirm pipeline ID `06704928-69dc-45d2-99ab-3b4d614b7cab` and `full_refresh=false`.
3. In the pipeline update history, confirm update `74078914-5cbd-47e3-9652-63e7002f8062` completed.
4. In Catalog Explorer, open `paygw.payments_bronze`, `paygw.payments_silver`, and `paygw.payments_gold` and compare the table counts above.
5. In `paygw.payments_gold.daily_sales`, filter `sales_date` to `2026-10-23`; expect 520 orders, revenue `173792.60`, and lost revenue `3205.51`.
6. In `paygw.payments_gold.fact_orders`, note that `order_date` currently ends at `2026-10-22`; the 2026-10-23 gap remains unresolved.

## Safety and Deployment State

- No full refresh was run.
- No tables or files were dropped or deleted.
- The two new source files were appended under unique names; historical landing files were left in place.
- The bundle remains deployed only to `dev`; `prod` was validated only and was not deployed.
- Step 5 is separate; this log does not claim any Stage 5 implementation or deployment.

## Technical Summary and Physical Objects

- **Orchestration:** Bundle job `[dev vijaykumar_oracle] Payments Lakehouse Incremental Refresh` (ID `1090461553100737`) runs one manual pipeline task with `full_refresh=false`, one concurrent run, and failure email notification. It has no schedule or file-arrival trigger.
- **Pipeline:** The job invokes the serverless `payments_medallion` pipeline (ID `06704928-69dc-45d2-99ab-3b4d614b7cab`). Transformations remain in the declarative SQL pipeline; the job does not run separate Python or SQL transformation tasks.
- **Baseline correction:** An initial baseline attempt failed because `ROW_NUMBER()` is unsupported on the streaming Silver DataFrames. Silver order and payment de-duplication was changed to streaming-compatible `SELECT DISTINCT`; the corrected baseline and subsequent incremental run completed successfully.
- **Append-only input:** The add-day generator created 520 orders and 548 payments for 2026-10-23 with IDs continuing the existing sequence. Only the two uniquely named CSVs were uploaded to the Unity Catalog landing volume; historical files were not overwritten.
- **Incremental results:** Run `618328881535082` and pipeline update `74078914-5cbd-47e3-9652-63e7002f8062` succeeded. The new date is present in Bronze (520 order rows, 548 payment rows), Silver (520 orders, 542 payments), Gold `daily_sales` (520 orders, revenue `173792.60`, lost revenue `3205.51`), and Gold `gateway_health_hourly` (49 hourly aggregates).
- **Outstanding issue:** Gold `fact_orders` has 28,082 rows and no 2026-10-23 rows; its maximum `order_date` remains 2026-10-22. The Silver-side join returns 548 rows for the new date, so the fact table must not be treated as complete. No full refresh, table drop, or deletion was used to investigate it.
- **Environment boundary:** Strict bundle validation passed for `dev` and `prod`; deployment was limited to `dev`. The pipeline update log had no WARN or ERROR events, but that does not resolve the `fact_orders` discrepancy.

## Conclusion

Step 4 completed the manual orchestration and incremental-load workflow: the job and pipeline run succeeded, and the appended day reached Bronze, Silver, Gold daily sales, and Gold gateway health without replacing historical files. Completion is partial at the semantic-fact layer because `fact_orders` is missing 2026-10-23 despite matching Silver-side rows. Preserve this as an open issue; do not perform a full refresh or destructive recovery without approval.

Reference: [step4_flow_diagram.pdf](./step4_flow_diagram.pdf) — one-page flow of the append-only input, incremental job, layer results, and unresolved Gold fact discrepancy.
