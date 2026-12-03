# Step 1 Flow Log

Date: 2026-11-23

This is the separate companion record for the Step 1 flow diagram and its file/program inventory. The setup outcomes and original UI checklist remain in [step1_installation_log.md](./step1_installation_log.md).

## Flow Diagram

[Open the Step 1 flow diagram (PDF)](./step1_flow_diagram.pdf).

The diagram distinguishes the local project workspace from the Databricks workspace and shows this sequence:

1. Read project requirements and use the workspace details supplied for setup.
2. Verify Databricks CLI authentication, current identity, and SQL warehouse.
3. Create the Unity Catalog catalog, base schema, and managed landing volume.
4. Prepare the local Python environment and generate historical multipart CSV data.
5. Upload the generated files to the Unity Catalog volume and verify them in Catalog Explorer.

The CLI profile configuration at `C:\Users\Roshini\.databrickscfg` is shown only by path and profile name. Credentials are not included in the diagram or this log.

## Files and Programs in the Step 1 Flow

### Local project workspace

| File or directory | Role |
|---|---|
| [PROJECT.md](./PROJECT.md) | Project requirements and one-step-at-a-time workflow |
| [requirements.txt](./requirements.txt) | Declared Python dependencies: Databricks Connect, Faker, and pandas |
| [.venv/](./.venv/) | Local Python environment; not copied to the Databricks volume |
| [src/data_gen/generate.py](./src/data_gen/generate.py) | Historical data generator |
| [.landing-local/manifest.txt](./.landing-local/manifest.txt) | Generation dates, outage window, and source row totals |
| [.landing-local/products/](./.landing-local/products/) | Historical `part-0001.csv` |
| [.landing-local/customers/](./.landing-local/customers/) | Historical `part-0001.csv` and `part-0002.csv` |
| [.landing-local/orders/](./.landing-local/orders/) | Historical `part-0001.csv` through `part-0010.csv` |
| [.landing-local/payments/](./.landing-local/payments/) | Historical `part-0001.csv` through `part-0010.csv` |

Programs and runtime:

- Python 3.12.10 and `pip` created `.venv` and installed the declared dependencies.
- Databricks Connect 17.3.17, Faker, and pandas were installed in that environment.
- Databricks CLI verified workspace access and copied the generated files.
- Databricks SQL created the catalog with `CREATE CATALOG IF NOT EXISTS paygw;`.

The selected CLI profile was `mydefault_ai`. The originally requested `dev-paygw-workspace` profile was not configured.

### Databricks workspace resources

| Resource | Step 1 value |
|---|---|
| Workspace | `https://dbc-cce953ec-20db.cloud.databricks.com` |
| SQL warehouse | `Serverless Starter Warehouse` (`a3e422e5251a901f`) |
| Catalog | `paygw` |
| Base schema | `paygw.paygw_schema` |
| Managed volume | `paygw.paygw_schema.landing` |
| Volume path | `/Volumes/paygw/paygw_schema/landing` |

The historical data upload used:

```powershell
databricks fs cp -r .landing-local dbfs:/Volumes/paygw/paygw_schema/landing --overwrite --profile mydefault_ai
```

### Historical file counts

At Step 1, `.landing-local` contained 23 historical CSV parts plus `manifest.txt`:

| Source | Historical CSV parts | Rows |
|---|---:|---:|
| Products | 1 | 40 |
| Customers | 2 | 5,080 change-feed rows (5,000 initial customers) |
| Orders | 10 | 27,297 |
| Payments | 10 | 28,832 |

Step 4 later added `part-20261023-0001.csv` to both the local and volume `orders` and `payments` directories. Those files are additional to the historical Step 1 set.

## Diagram Generation Record

- Output: [step1_flow_diagram.pdf](./step1_flow_diagram.pdf), saved in the project workspace beside the Step 1 logs.
- Format: one-page PDF with separate local and Databricks workspace lanes.
- Validation: checked the PDF header, end marker, cross-reference location, one-page count, and key diagram labels.
- No PDF package was added to project dependencies. The temporary generator script was removed after producing the PDF.

Later-step files are intentionally outside the Step 1 flow: [profile_raw.py](./src/data_gen/profile_raw.py) was added in Step 2; [databricks.yml](./databricks.yml) and [resources/payments_medallion.pipeline.yml](./resources/payments_medallion.pipeline.yml) in Step 3; and [resources/payments_incremental_refresh.job.yml](./resources/payments_incremental_refresh.job.yml) in Step 4.
