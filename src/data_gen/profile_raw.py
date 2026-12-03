import glob
import json
from pathlib import Path

import pandas as pd


def read_parts(source):
    files = sorted(glob.glob(str(source / "*.csv")))
    if not files:
        raise FileNotFoundError(f"No CSV parts found under {source}")
    return pd.concat([pd.read_csv(path) for path in files], ignore_index=True)


def main():
    base = Path(".landing-local")
    products = read_parts(base / "products")
    customers = read_parts(base / "customers")
    orders = read_parts(base / "orders")
    payments = read_parts(base / "payments")

    order_time = pd.to_datetime(orders["order_timestamp"], utc=True)
    payment_time = pd.to_datetime(payments["payment_timestamp"], utc=True)
    inserts = customers[customers["operation"] == "INSERT"]
    enterprise_ids = set(inserts.loc[inserts["tier"] == "Enterprise", "customer_id"])
    valid_orders = orders[
        orders["customer_id"].notna()
        & (orders["amount"] > 0)
        & (order_time <= pd.Timestamp.now(tz="UTC"))
    ].copy()
    enterprise_revenue = valid_orders.loc[
        valid_orders["customer_id"].isin(enterprise_ids), "amount"
    ].sum()

    profile = {
        "products": {
            "rows": len(products),
            "categories": products["category"].value_counts().to_dict(),
        },
        "customers": {
            "rows": len(customers),
            "operations": customers["operation"].value_counts().to_dict(),
            "regions": inserts["region"].value_counts().to_dict(),
            "tiers": inserts["tier"].value_counts().to_dict(),
            "effective_from_min": inserts["effective_from"].min(),
            "effective_from_max": inserts["effective_from"].max(),
            "downgrades": int((customers["operation"] == "UPDATE").sum()),
            "deletes": int((customers["operation"] == "DELETE").sum()),
        },
        "orders": {
            "rows": len(orders),
            "date_min": orders["order_timestamp"].min(),
            "date_max": orders["order_timestamp"].max(),
            "channels": orders["channel"].value_counts().to_dict(),
            "amount": {
                "min": float(orders["amount"].min()),
                "median": float(orders["amount"].median()),
                "mean": float(orders["amount"].mean()),
                "p95": float(orders["amount"].quantile(0.95)),
                "max": float(orders["amount"].max()),
            },
            "bad_missing_customer": int(orders["customer_id"].isna().sum()),
            "bad_nonpositive": int((orders["amount"] <= 0).sum()),
            "bad_future": int(
                (order_time > pd.Timestamp.now(tz="UTC")).sum()
            ),
            "duplicate_ids": int(orders.duplicated("order_id").sum()),
            "enterprise_revenue_share": round(
                float(enterprise_revenue / valid_orders["amount"].sum()), 4
            ),
        },
        "payments": {
            "rows": len(payments),
            "date_min": payments["payment_timestamp"].min(),
            "date_max": payments["payment_timestamp"].max(),
            "gateways": payments["gateway"].value_counts().to_dict(),
            "statuses": payments["status"].value_counts().to_dict(),
            "attempt_numbers": (
                payments["attempt_number"].value_counts().sort_index().to_dict()
            ),
            "latency_ms": {
                "min": float(payments["latency_ms"].min()),
                "median": float(payments["latency_ms"].median()),
                "mean": float(payments["latency_ms"].mean()),
                "p95": float(payments["latency_ms"].quantile(0.95)),
                "max": float(payments["latency_ms"].max()),
            },
            "unknown_statuses": int((payments["status"] == "unknown_status").sum()),
        },
    }

    outage_start = pd.Timestamp("2026-09-24 10:00:00", tz="UTC")
    outage_end = pd.Timestamp("2026-09-24 15:00:00", tz="UTC")
    outage = (
        (payment_time >= outage_start)
        & (payment_time <= outage_end)
    )
    profile["outage"] = {}
    for gateway in sorted(payments["gateway"].unique()):
        gateway_attempts = payments[outage & (payments["gateway"] == gateway)]
        profile["outage"][gateway] = {
            "attempts": len(gateway_attempts),
            "failed": int((gateway_attempts["status"] == "failed").sum()),
            "failure_rate": round(
                (gateway_attempts["status"] == "failed").mean(), 4
            ) if len(gateway_attempts) else None,
            "median_latency_ms": (
                float(gateway_attempts["latency_ms"].median())
                if len(gateway_attempts)
                else None
            ),
        }

    print(json.dumps(profile, indent=2))


if __name__ == "__main__":
    main()
