# Step 2 Log - Raw Data Profiling

Date: 2026-11-23

## Scope

Step 2 profiled local copies of the four source datasets previously uploaded to the landing volume:

- `paygw.paygw_schema.landing/products`
- `paygw.paygw_schema.landing/customers`
- `paygw.paygw_schema.landing/orders`
- `paygw.paygw_schema.landing/payments`

All profile results below were calculated from the local multi-part CSV files in `.landing-local`; the profiler did not read directly from the Unity Catalog volume.

The per-column null counts below are reproducible by applying pandas `DataFrame.isna().sum()` to each concatenated dataset; the current `profile_raw.py` script does not emit them.

These row counts document the Stage 2 baseline. Step 4 later appended incremental order and payment files to `.landing-local`, so rerunning the profiler against the current directory will report higher totals for those datasets.

## Products Profile

**Profiling logic:** `read_parts()` reads the sorted `products/*.csv` files with pandas and concatenates them. The profile counts rows and uses `category.value_counts()` for the category distribution.

Rows: 40

Null counts:

| Column | Nulls |
|---|---:|
| `product_id` | 0 |
| `product_name` | 0 |
| `category` | 0 |
| `list_price` | 0 |

Category distribution:

| Category | Count |
|---|---:|
| Electronics | 8 |
| Home | 8 |
| Fashion | 8 |
| Sports | 8 |
| Books | 8 |

## Customers Profile

**Profiling logic:** The script concatenates all customer CSV parts, counts rows and `operation` values, then filters `INSERT` rows to calculate the initial region and tier distributions and `effective_from` range. It counts every `UPDATE` as a downgrade and every `DELETE`; for this generated feed, all 35 updates are post-outage tier downgrades. It does not compare before-and-after customer records to infer the change.

**CDC and SCD:** Stage 2 only profiles the CDC operation labels; it does not apply CDC or construct customer history. Stage 3 ingests the change-feed files into `paygw.payments_bronze.customers_cdc_raw`, then uses AUTO CDC to populate `paygw.payments_silver.customers_history`, keyed by `customer_id`, sequenced by `to_timestamp(effective_from)`, treating `operation = 'DELETE'` as a delete and storing history as SCD Type 2.

Rows: 5,080 change-feed records

Null counts:

| Column | Nulls |
|---|---:|
| `customer_id` | 0 |
| `region` | 0 |
| `tier` | 0 |
| `effective_from` | 0 |
| `effective_to` | 5,080 |
| `operation` | 0 |

Change-feed operations:

| Operation | Count |
|---|---:|
| INSERT | 5,000 |
| UPDATE | 35 |
| DELETE | 45 |

Initial customer regions:

| Region | Count |
|---|---:|
| North | 1,309 |
| West | 1,241 |
| South | 1,230 |
| East | 1,220 |

Initial customer tiers:

| Tier | Count |
|---|---:|
| Standard | 3,906 |
| Premium | 844 |
| Enterprise | 250 |

Enterprise customers represent 5% of the 5,000-customer base. The profile found 35 updates representing post-outage tier downgrades and 45 deletes.

Initial effective dates range from `2026-08-24T00:00:00` to `2026-08-24T00:00:00`.

## Orders Profile

**Profiling logic:** The script counts rows, reports the `order_timestamp` range and channel frequencies, and calculates amount minimum, median, mean, 95th percentile, and maximum. It parses timestamps as UTC for the future-date check; counts missing customer IDs, amounts less than or equal to zero, future timestamps, and duplicate `order_id` values. Enterprise revenue share uses only orders with a non-null customer, positive amount, and timestamp no later than the current UTC time; the enterprise customer set comes from customer `INSERT` rows with tier `Enterprise`.

Rows: 27,297

Null counts:

| Column | Nulls |
|---|---:|
| `order_id` | 0 |
| `customer_id` | 687 |
| `product_id` | 0 |
| `channel` | 0 |
| `amount` | 0 |
| `order_timestamp` | 0 |
| `currency` | 0 |

Date range:

| Bound | Timestamp |
|---|---|
| Minimum | `2026-08-24T04:08:27` |
| Maximum | `2027-01-20T00:00:00` |

The maximum is a deliberate future-date quality issue.

Channel distribution:

| Channel | Count |
|---|---:|
| Web | 15,055 |
| Mobile | 10,322 |
| Partner | 1,920 |

Order amount distribution:

| Statistic | Amount |
|---|---:|
| Minimum | -89.17 |
| Median | 269.69 |
| Mean | 315.45 |
| P95 | 558.84 |
| Maximum | 2780.86 |

Deliberate quality records:

| Check | Count |
|---|---:|
| Missing customer | 687 |
| Non-positive amount | 8 |
| Future-dated order | 6 |
| Duplicate order ID | 1 |

The enterprise revenue share in valid profiled orders was 21.26%.

## Payments Profile

**Profiling logic:** The script counts rows, reports timestamp bounds, and calculates gateway, status, and attempt-number frequencies. It calculates latency minimum, median, mean, 95th percentile, and maximum, and counts rows whose status is `unknown_status`.

Rows: 28,832

Null counts:

| Column | Nulls |
|---|---:|
| `payment_id` | 0 |
| `order_id` | 0 |
| `gateway` | 0 |
| `attempt_number` | 0 |
| `status` | 0 |
| `latency_ms` | 0 |
| `payment_timestamp` | 0 |
| `refund_amount` | 0 |

Date range:

| Bound | Timestamp |
|---|---|
| Minimum | `2026-08-24T04:08:27` |
| Maximum | `2026-10-27T20:13:13` |

Gateway distribution:

| Gateway | Count |
|---|---:|
| NimbusPay | 20,061 |
| CedarPay | 5,334 |
| OrbitPay | 3,437 |

Payment status distribution:

| Status | Count |
|---|---:|
| Succeeded | 26,588 |
| Failed | 1,787 |
| Refunded | 451 |
| Unknown status | 6 |

Attempt distribution:

| Attempt Number | Count |
|---|---:|
| 1 | 27,296 |
| 2 | 1,159 |
| 3 | 365 |
| 4 | 12 |

Latency distribution:

| Statistic | Latency (ms) |
|---|---:|
| Minimum | 0.0 |
| Median | 274.3 |
| Mean | 305.60 |
| P95 | 656.07 |
| Maximum | 3198.0 |

## Outage Window Profile

Window: `2026-09-24 10:00:00 UTC` through `2026-09-24 15:00:00 UTC`

**Profiling logic:** The script parses payment timestamps as UTC and includes rows at both window boundaries (`>=` start and `<=` end). For each gateway, it counts payment-attempt rows, counts rows with status `failed`, divides failed attempts by all attempts in the window, and calculates median latency over those same rows. These are attempts, including retries, not distinct orders.

| Gateway | Attempts | Failed | Failure Rate | Median Latency (ms) |
|---|---:|---:|---:|---:|
| NimbusPay | 152 | 118 | 77.63% | 2297.3 |
| CedarPay | 17 | 0 | 0.0% | 241.7 |
| OrbitPay | 6 | 0 | 0.0% | 234.15 |

**How the spike is determined:** NimbusPay's outage rate is `118 / 152 = 77.63%`. Compared with the separately profiled normal rate of `5.76%`, this is an increase of `71.87` percentage points (about `13.5x`). The outage-window median latency of `2297.3 ms` is additional evidence of degradation. The current script calculates the outage-window metrics; it does not calculate the separate normal-rate baseline.

## Profile Findings

The raw data is consistent with the intended scenario:

- Enterprise customers are a small 5% customer share.
- NimbusPay carries most of the payment traffic.
- NimbusPay has a clear outage spike on `2026-09-24`.
- Outage failures and retries are visible.
- Outage latency increases substantially.
- 35 customer tier updates model post-outage downgrades.
- Missing customers, non-positive amounts, future dates, duplicate orders, and unknown statuses are visible for pipeline quality rules.

## Step 2 Status

Step 2 profiling completed successfully.

Artifacts created:

- `src/data_gen/profile_raw.py`
- `step2_log installation.md`

Databricks UI verification points:

- Open **Catalog Explorer** and navigate to `paygw.paygw_schema.landing`.
- Confirm all four source directories contain the profiled CSV files.
- Confirm the files are arranged in multiple parts.
- Review the orders, payments, and customers distributions with the numbers above.

## Technical Summary and Physical Objects

- **Profiler and input:** `src\data_gen\profile_raw.py` reads and concatenates the local multi-part CSVs under `.landing-local` with pandas, then prints a JSON profile. It does not read directly from the Unity Catalog volume.
- **Unity Catalog source objects:** The Stage 1 managed volume is `paygw.paygw_schema.landing`, at `/Volumes/paygw/paygw_schema/landing`, with `products`, `customers`, `orders`, and `payments` directories. Matching CSVs were uploaded in Step 1; Step 2 profiled the local copies only and did not read from or modify the volume.
- **Profile outcome:** The dataset counts, distributions, and quality findings are detailed above. The outage profile confirms NimbusPay's failure rate rose to `77.63%` during the outage window, versus `5.76%` normally, with median outage latency of `2297.3 ms`.
- **Step 2 scope:** Profiling and documentation only. No Unity Catalog objects, tables, pipelines, or jobs were created, and no data was written to the volume.

## Conclusion

Step 2 profiling is complete. Send `continue` to begin Step 3: building the medallion pipeline.

Reference: [step2_flow_diagram.pdf](./step2_flow_diagram.pdf) — one-page outline of the Stage 2 raw-data profiling flow.
