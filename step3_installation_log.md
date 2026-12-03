# Step 3 Installation Log - Medallion Pipeline

Date: 2026-11-23

## Objective

Build and validate the serverless declarative medallion pipeline:

- Bronze incremental ingestion
- Silver cleaned, typed, deduplicated data
- Silver SCD Type 2 customer history
- Silver data-quality expectations
- Silver bronze-to-silver order reconciliation
- Gold daily sales
- Gold hourly gateway health
- Gold customer outage impact
- Gold order fact table

Step 3 did not run a full refresh and did not drop or delete any existing data.

## Bundle

Bundle name: `payments_lakehouse`

Targets:

| Target | Mode | Workspace | Deployment |
|---|---|---|---|
| dev | development | `mydefault_ai` | Deployed |
| prod | production | `mydefault_ai` | Validated only |

The bundle is not deployed to production.

Profile: `mydefault_ai`

Catalog: `paygw`

Landing volume: `/Volumes/paygw/paygw_schema/landing`

## Pipeline Configuration

Pipeline name: `[dev vijaykumar_oracle] payments_medallion`

Pipeline ID: `06704928-69dc-45d2-99ab-3b4d614b7cab`

Compute:

- Serverless: enabled
- Continuous: disabled
- Channel: `CURRENT`
- Development mode: enabled for `dev`

Pipeline parameters:

| Parameter | Value |
|---|---|
| `landing_path` | `/Volumes/paygw/paygw_schema/landing` |
| `bronze_schema` | `payments_bronze` |
| `silver_schema` | `payments_silver` |
| `gold_schema` | `payments_gold` |
| `outage_start` | `2026-09-24 10:00:00` |
| `outage_end` | `2026-09-24 15:00:00` |
| `impact_window_days` | `14` |
| `max_order_loss_pct` | `5` |

## Unity Catalog Schemas

The following schemas were created and verified:

| Schema | Full Name |
|---|---|
| Bronze | `paygw.payments_bronze` |
| Silver | `paygw.payments_silver` |
| Gold | `paygw.payments_gold` |

## Bronze

Bronze streaming tables:

| Dataset | Purpose |
|---|---|
| `paygw.payments_bronze.products_raw` | Auto Loader ingestion of product CSV files |
| `paygw.payments_bronze.customers_cdc_raw` | Auto Loader ingestion of customer change-feed CSV files |
| `paygw.payments_bronze.orders_raw` | Auto Loader ingestion of order CSV files |
| `paygw.payments_bronze.payments_raw` | Auto Loader ingestion of payment CSV files |

Each Bronze dataset preserves:

- The source row values
- `_metadata.file_path` as `source_file`
- `current_timestamp()` as `arrival_time`

## Silver

Created Silver datasets:

| Dataset | Type | Behavior |
|---|---|---|
| `paygw.payments_silver.products` | Materialized view | Typed product catalog |
| `paygw.payments_silver.customers_history` | Streaming table with SCD Type 2 Auto CDC | Customer region and tier history |
| `paygw.payments_silver.orders` | Streaming table | Typed, deduplicated and quality-filtered orders |
| `paygw.payments_silver.payments` | Streaming table | Typed and quality-filtered payments |
| `paygw.payments_silver.orders_reconciliation` | Private materialized view | Order-loss aggregate check |

Silver expectations:

| Dataset | Constraint | Action |
|---|---|---|
| Orders | Order ID is not null | Drop row |
| Orders | Customer is not null | Drop row |
| Orders | Amount is positive | Drop row |
| Orders | Order date is not in the future | Drop row |
| Payments | Status is succeeded, failed or refunded | Drop row |
| Orders reconciliation | Lost orders do not exceed 5% | Fail update |

Customer history uses:

- Key: `customer_id`
- Sequence: `effective_from`
- Operation: `DELETE` when `operation = 'DELETE'`
- Storage mode: SCD Type 2

## Gold

Created Gold materialized views:

| Dataset | Purpose |
|---|---|
| `paygw.payments_gold.daily_sales` | Daily order count, revenue and lost revenue |
| `paygw.payments_gold.gateway_health_hourly` | Hourly attempts, failures, failure rate and latency |
| `paygw.payments_gold.customer_outage_impact` | Customer-level outage impact using tier at order time |
| `paygw.payments_gold.fact_orders` | Order-level semantic fact table |

## Bundle Validation

Strict validation passed for both targets after the following corrections:

- Removed deprecated pipeline `development` property.
- Removed bundle schema resource prefixing that conflicted with fixed schema names.
- Fixed production workspace root to a user-owned Workspace path.
- Changed pipeline library glob to `transformations/**`.
- Changed customer CDC to supported SCD Type 2 source columns.
- Replaced named SQL parameter syntax with pipeline interpolation.
- Changed streaming Silver order and payment reads to `FROM STREAM(...)`.

Validation commands:

```powershell
databricks bundle validate --strict --target dev --profile mydefault_ai --output json
databricks bundle validate --strict --target prod --profile mydefault_ai --output json
```

Both commands completed successfully.

## Deployment

Only the `dev` target was deployed:

```powershell
databricks bundle deploy --target dev --profile mydefault_ai
```

Deployment result:

- Pipeline resource created successfully
- Initial pipeline resources: `1 created`
- Subsequent redeployments uploaded updated SQL files
- No production deployment was performed

## Pipeline Validation

One incremental update was attempted before the SQL graph was corrected and failed for:

1. Unsupported customer `COLUMNS` expression in the first customer CDC attempt.
2. Unbound `landing_path` named parameter in the next attempt.
3. Batch read from a Bronze streaming table in Silver streaming tables.

After correction, a validate-only update was run:

```powershell
databricks pipelines start-update 06704928-69dc-45d2-99ab-3b4d614b7cab --validate-only --profile mydefault_ai
```

Validate-only update ID:

```text
98129fff-a5d3-4222-b49a-7d9dbb9a00f2
```

Final validate-only update state:

```text
COMPLETED
```

This confirms that the pipeline graph and SQL source files passed the Databricks analysis phase.

## Not Performed

The following operations were intentionally not performed:

- Full refresh
- Incremental data materialization
- Table deletion
- Production deployment
- Drop of Bronze, Silver or Gold data

## Databricks UI Verification Checklist

- Open **Workflows & Jobs** and find `[dev vijaykumar_oracle] payments_medallion`.
- Confirm pipeline state is `IDLE`.
- Open the pipeline **Settings** page.
- Confirm serverless compute is enabled.
- Confirm the landing path configuration is `/Volumes/paygw/paygw_schema/landing`.
- Open **Data Quality** after a materialized update.
- Confirm Bronze, Silver and Gold datasets appear in the pipeline graph.
- Verify the bronze, silver and gold schemas in **Catalog Explorer**.

## Step 3 Status

Step 3 implementation and validation completed:

- Bundle created
- Dev bundle deployed
- Prod bundle validated
- Pipeline resource created
- Serverless declarative pipeline defined
- Graph and SQL validate-only update completed
- Bronze, Silver and Gold layers implemented
- No full refresh or destructive operation performed

Send `continue` to begin Step 4: orchestration and incremental load.

## Deployed Objects and State at the End of Step 3

The following objects were present in the workspace at the end of Step 3:

- Unity Catalog catalog: `paygw`
- Landing schema: `paygw.paygw_schema`
- Managed landing volume: `paygw.paygw_schema.landing`
- Medallion schemas: `paygw.payments_bronze`, `paygw.payments_silver`, and `paygw.payments_gold`
- One deployed Lakeflow pipeline: `[dev vijaykumar_oracle] payments_medallion`
  - Pipeline ID: `06704928-69dc-45d2-99ab-3b4d614b7cab`
  - Serverless compute enabled
  - Triggered mode; no schedule or file trigger
  - Most recent validate-only update completed successfully

Pipeline SQL transformations are defined under:

```text
src\pipelines\payments_medallion\transformations\
```

The bundle configuration is in `databricks.yml` and `resources\payments_medallion.pipeline.yml`.
Synthetic data generation and raw profiling utilities are in:

```text
src\data_gen\generate.py
src\data_gen\profile_raw.py
```

The authoritative, editable source files are maintained in the **local project workspace** at:

```text
C:\Users\Roshini\OneDrive\Desktop\databricks_ai_tools-main\src\data_gen\
```

They are intended to be run from the local project virtual environment. They are **not Databricks pipeline transformations, notebooks, or pipeline tasks**; the deployed pipeline transformations are SQL files under `src\pipelines\payments_medallion\transformations\`.

**Databricks workspace sync detail:** bundle deployment syncs project files to the Databricks bundle workspace directory. Copies of both Python files were verified at:

```text
/Workspace/Users/vijaykumar.oracle@gmail.com/.bundle/payments_lakehouse/dev/files/src/data_gen/
```

Therefore, the editable project sources are in the local project workspace, and synced file copies also exist in the Databricks workspace. Those synced copies are not configured or used as executable pipeline code.

## YAML Configuration Files and Workspace Locations

The YAML files are authored and maintained in the local project workspace. They are also synced into the deployed Databricks bundle workspace; they are not local-only.

| Local project file | Purpose | Verified Databricks bundle copy |
|---|---|---|
| `databricks.yml` | Bundle name, variables, and `dev` / `prod` targets | `/Workspace/Users/vijaykumar.oracle@gmail.com/.bundle/payments_lakehouse/dev/files/databricks.yml` |
| `resources\payments_medallion.pipeline.yml` | Declarative configuration for the `payments_medallion` pipeline | `/Workspace/Users/vijaykumar.oracle@gmail.com/.bundle/payments_lakehouse/dev/files/resources/payments_medallion.pipeline.yml` |

The workspace copies were checked with the Databricks CLI (`workspace get-status` for `databricks.yml` and `workspace list` for the `resources` folder). The source YAML files configure the bundle and pipeline; the Databricks service also stores the deployed pipeline resource configuration. The YAML files are not separate pipeline tasks or SQL transformations.

Local project locations:

```text
C:\Users\Roshini\OneDrive\Desktop\databricks_ai_tools-main\databricks.yml
C:\Users\Roshini\OneDrive\Desktop\databricks_ai_tools-main\resources\payments_medallion.pipeline.yml
```

At the end of Step 3, there was **no separate orchestration job**. The Bronze, Silver, and Gold schemas had no materialized tables because no successful data-processing pipeline update had run. The validate-only update checked pipeline analysis but did not write datasets.

Planned for later stages at that point:

- Step 4 manually triggered orchestration job
- Step 5 governed metric view and dashboard

At the end of Step 3, only the `dev` bundle target had been deployed. The `prod` target was validated only.

## Observation

Stage 3 deployment published the pipeline resource and SQL transformation definitions to `dev`. The final validate-only update passed, but it did not read the landing CSVs or materialize Bronze, Silver, or Gold data. A separate pipeline update was required to execute the transformations; the baseline and incremental data-processing updates occurred in Step 4.

## Technical Summary and Physical Objects

- **Bundle purpose:** `payments_lakehouse` groups `databricks.yml`, the pipeline resource YAML, target-specific settings, and the SQL transformation files into one deployable unit. Strict validation checked the `dev` and `prod` definitions using profile `mydefault_ai`; only `dev` was deployed.
- **Deployment purpose:** `bundle deploy --target dev` published the pipeline configuration and SQL files to the dev workspace and created the pipeline resource, making those transformations available for a later pipeline update. A separate pipeline update—not deployment—executes the SQL and reads the CSVs.
- **Pipeline resource:** `[dev vijaykumar_oracle] payments_medallion`, ID `06704928-69dc-45d2-99ab-3b4d614b7cab`; serverless and triggered, with no schedule or file trigger.
- **Unity Catalog locations:** Existing landing volume `paygw.paygw_schema.landing`; pipeline schemas `paygw.payments_bronze`, `paygw.payments_silver`, and `paygw.payments_gold`.
- **Configured data flow:** Stage 3 defined the CSV-to-Bronze-to-Silver-to-Gold path in the pipeline SQL: Auto Loader reads files from the landing volume, then the Bronze, Silver, and Gold transformations process them during a pipeline update.
- **Validation result:** Final validate-only update `98129fff-a5d3-4222-b49a-7d9dbb9a00f2` completed successfully after the SQL graph corrections. It validated pipeline analysis but did not process or materialize data.
- **Step 3 boundary:** The CSV-to-Gold flow was defined and deployed in Stage 3, but it was not executed against the data in this stage. No full refresh, successful incremental data-processing update, table deletion, or production deployment occurred. At the end of Step 3, the Bronze, Silver, and Gold tables were defined but not materialized; actual data processing followed in Step 4.

## Conclusion

Stage 3 prepared and deployed the complete CSV-to-Bronze-to-Silver-to-Gold pipeline definition to `dev`; the validate-only analysis passed, but no CSV data was processed in Stage 3. The actual baseline and incremental data runs occurred in Step 4, as documented in the Step 4 log.

Reference: [step3_flow_diagram.pdf](./step3_flow_diagram.pdf) — one-page outline of the Stage 3 pipeline deployment and validation flow.
