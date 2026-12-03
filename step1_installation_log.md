# Payments Lakehouse - Step 1 Installation Log

Date: 2026-11-23

## Workspace Details

- Databricks host: `https://dbc-cce953ec-20db.cloud.databricks.com`
- Requested CLI profile: `dev-paygw-workspace`
- Valid profile used: `mydefault_ai`
- Unity Catalog catalog: `paygw`
- Base schema: `paygw_schema`
- Landing volume: `paygw.paygw_schema.landing`
- SQL warehouse: `Serverless Starter Warehouse`
- Warehouse ID: `a3e422e5251a901f`
- Failure alert email: `vijaykumar.oracle@gmail.com`

## Workspace Access Verification

The `mydefault_ai` profile was valid and authenticated successfully.
The Databricks CLI version was `1.27.0`.

The supplied `dev-paygw-workspace` profile was not configured in:

```text
C:\Users\Roshini\.databrickscfg
```

Workspace authentication identified the following user:

- `vijaykumar.oracle@gmail.com`

The SQL warehouse `Serverless Starter Warehouse` was found and is serverless-enabled.

## Unity Catalog Resources

The requested catalog `paygw` did not initially exist. It was created successfully using SQL default storage:

```sql
CREATE CATALOG IF NOT EXISTS paygw;
```

The following resources were created:

| Resource | Full Name | Type |
|---|---|---|
| Catalog | `paygw` | Managed catalog |
| Base schema | `paygw.paygw_schema` | Schema |
| Landing volume | `paygw.paygw_schema.landing` | Managed volume |

The base schema comment was:

```text
Payments Lakehouse base landing schema
```

The landing volume comment was:

```text
Landing area for synthetic payment source files
```

## Local Environment

Python version:

```text
Python 3.12.10
```

The project virtual environment was created at:

```text
.venv
```

Declared dependencies in `requirements.txt` were installed successfully:

- `databricks-connect>=16.4,<17.4`
- `faker`
- `pandas`

The installed Databricks Connect version was `17.3.17`.

## Synthetic Data Generator

Generator file:

```text
src\data_gen\generate.py
```

Generator configuration:

- Mode: historical
- Data start date: `2026-08-24`
- Data end date: `2026-10-22`
- Outage start: `2026-09-24 10:00:00 UTC`
- Outage end: `2026-09-24 15:00:00 UTC`
- Random seed: `20260924`
- Local output: `.landing-local`
- Output format: multi-part CSV files

The generator supports reruns and an extra-day mode:

```powershell
python src\data_gen\generate.py --mode historical --output .landing-local
python src\data_gen\generate.py --mode add-day --day YYYY-MM-DD --output .landing-local
```

## Generated Historical Data

| Source | Records |
|---|---:|
| Products | 40 |
| Initial customers | 5,000 |
| Orders | 27,297 |
| Payment attempts | 28,832 |

The customer CSVs contain 5,080 change-feed records: 5,000 inserts, 35 updates, and 45 deletes.

Generated customer-tier distribution:

- Enterprise customers: 250
- Enterprise customer share: 5%
- Enterprise downgrades: 35

## Confirmed Outage and Quality Numbers

| Check | Result |
|---|---:|
| NimbusPay outage-window failure rate | 77.63% |
| NimbusPay normal failure rate | 5.76% |
| Missing customer IDs | 687 |
| Non-positive order amounts | 8 |
| Future-dated orders | 6 |
| Duplicate order IDs | 1 |
| Unknown payment statuses | 6 |

The observed outage-window failure rate was somewhat higher than the target approximately 60% failure rate, while remaining clearly different from normal behavior.

The source date range began on `2026-08-24`. Deliberately future-dated quality records extended the maximum order timestamp to `2027-01-20`.

## Landing Volume Upload

Historical files were uploaded using the Databricks CLI:

```powershell
databricks fs cp -r .landing-local dbfs:/Volumes/paygw/paygw_schema/landing --overwrite --profile mydefault_ai
```

The volume contains the following source directories:

```text
customers/
manifest.txt
orders/
payments/
products/
```

Multi-part file counts:

| Source | CSV Parts |
|---|---:|
| Customers | 2 |
| Orders | 10 |
| Payments | 10 |
| Products | 1 |

## Databricks UI Verification Checklist

- Open **Catalog Explorer**.
- Confirm that the `paygw` catalog exists.
- Confirm that `paygw.paygw_schema` exists.
- Open `paygw.paygw_schema.landing`.
- Confirm the `customers`, `orders`, `payments`, and `products` directories exist.
- Confirm `orders` and `payments` contain 10 CSV parts each.
- Confirm `customers` contains 2 CSV parts.
- Confirm `products` contains 1 CSV part.

## Step 1 Status

Step 1 completed successfully:

- Workspace access checked
- Unity Catalog catalog and base schema created
- Landing volume created
- Local Python environment created
- Dependencies installed
- Synthetic historical data generated
- Story and quality numbers verified
- Historical files uploaded to the landing volume

## Technical Summary and Physical Objects

- **Workspace and runtime:** Workspace `https://dbc-cce953ec-20db.cloud.databricks.com`; CLI profile `mydefault_ai` (the requested `dev-paygw-workspace` profile was not configured); CLI `1.27.0`; warehouse `Serverless Starter Warehouse` (`a3e422e5251a901f`). Python `3.12.10` and dependencies were installed in `.venv`. Databricks Connect `17.3.17` was installed, but `src\data_gen\generate.py` ran locally.
- **Unity Catalog objects:** Catalog `paygw`; schema `paygw.paygw_schema`; managed volume `paygw.paygw_schema.landing`; uploaded CSV path `/Volumes/paygw/paygw_schema/landing`.
- **Data outcome:** Historical synthetic CSVs were generated and uploaded. Counts and quality checks are recorded above, including NimbusPay's `77.63%` outage-window failure rate versus `5.76%` during normal periods.
- **Step 1 scope:** No medallion tables, pipeline, or job were created. The failure alert email was recorded; job notifications were configured in Step 4.

## Conclusion

Step 1 is complete. Send `continue` to begin Step 2: profiling the raw data.

Reference: [step1_flow_diagram.pdf](./step1_flow_diagram.pdf) — one-page outline of the Step 1 flow.
