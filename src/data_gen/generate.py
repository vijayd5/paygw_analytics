import argparse
import csv
import random
import shutil
import subprocess
import sys
from datetime import datetime, timedelta
from pathlib import Path


OUTAGE_START = datetime(2026, 9, 24, 10, 0)
OUTAGE_END = datetime(2026, 9, 24, 15, 0)
HISTORICAL_START = datetime(2026, 8, 24)
HISTORICAL_END = datetime(2026, 10, 22)
GATEWAYS = ("NimbusPay", "CedarPay", "OrbitPay")
REGIONS = ("North", "South", "East", "West")
TIERS = ("Standard", "Premium", "Enterprise")


def multipart_csv(
    path: Path,
    rows,
    fieldnames,
    rows_per_file=3000,
    file_prefix="part",
    clear_existing=True,
):
    path.mkdir(parents=True, exist_ok=True)
    if clear_existing:
        for old_file in path.glob("part-*.csv"):
            old_file.unlink()
    created_files = []
    for index, start in enumerate(range(0, len(rows), rows_per_file), start=1):
        part = path / f"{file_prefix}-{index:04d}.csv"
        with part.open("w", newline="", encoding="utf-8") as handle:
            writer = csv.DictWriter(handle, fieldnames=fieldnames)
            writer.writeheader()
            writer.writerows(rows[start:start + rows_per_file])
        created_files.append(part)
    return created_files


def generate_products(rng):
    products = []
    categories = ("Electronics", "Home", "Fashion", "Sports", "Books")
    for product_id in range(1, 41):
        products.append({
            "product_id": product_id,
            "product_name": f"Product {product_id}",
            "category": categories[(product_id - 1) % len(categories)],
            "list_price": round(rng.uniform(12, 850), 2),
        })
    return products


def generate_customers(rng, base_dir):
    customer_count = 5000
    enterprise_ids = set(rng.sample(range(1, customer_count + 1), 250))
    customer_rows = []
    change_rows = []
    for customer_id in range(1, customer_count + 1):
        if customer_id in enterprise_ids:
            tier = "Enterprise"
            region = rng.choice(("North", "North", "West", "East", "South"))
        else:
            tier = rng.choices(TIERS[:-1], weights=(82, 18), k=1)[0]
            region = rng.choice(REGIONS)
        customer_rows.append({
            "customer_id": customer_id,
            "region": region,
            "tier": tier,
            "effective_from": HISTORICAL_START.isoformat(),
            "effective_to": "",
            "operation": "INSERT",
        })

    for row in customer_rows:
        change_rows.append(row.copy())

    # A small set of enterprise customers loses its tier after the outage.
    downgrade_ids = rng.sample(sorted(enterprise_ids), 35)
    for customer_id in downgrade_ids:
        index = customer_id - 1
        old = customer_rows[index]
        update_day = OUTAGE_START.date() + timedelta(days=rng.randint(2, 14))
        effective_from = datetime.combine(update_day, datetime.min.time())
        change_rows.append({
            "customer_id": customer_id,
            "region": old["region"],
            "tier": "Premium",
            "effective_from": effective_from.isoformat(),
            "effective_to": "",
            "operation": "UPDATE",
        })

    # Include a few deletes in the change feed.
    delete_ids = rng.sample(range(501, customer_count + 1), 45)
    for customer_id in delete_ids:
        delete_day = HISTORICAL_START + timedelta(days=rng.randint(20, 58))
        old = customer_rows[customer_id - 1]
        change_rows.append({
            "customer_id": customer_id,
            "region": old["region"],
            "tier": old["tier"],
            "effective_from": delete_day.isoformat(),
            "effective_to": "",
            "operation": "DELETE",
        })

    customer_fields = ("customer_id", "region", "tier", "effective_from", "effective_to", "operation")
    multipart_csv(base_dir / "customers", change_rows, customer_fields)
    return customer_rows, enterprise_ids, downgrade_ids


def in_outage(timestamp):
    return OUTAGE_START <= timestamp <= OUTAGE_END


def generate_orders_payments(
    rng,
    base_dir,
    enterprise_ids,
    start_day,
    end_day,
    order_id_start=1000001,
    payment_id_start=5000001,
    inject_quality_issues=True,
    file_prefix="part",
    clear_existing=True,
):
    product_count = 40
    orders = []
    payments = []
    bad_customer_ids = (
        set(rng.sample(range(1, 5001), 120))
        if inject_quality_issues
        else set()
    )
    day = start_day
    while day <= end_day:
        weekday = day.weekday()
        weekend_factor = 1.25 if weekday >= 5 else 1.0
        base_count = 520 if weekday in (4, 5) else 390
        order_count = int(base_count * weekend_factor)
        if day == OUTAGE_START.date():
            order_count = int(order_count * 1.15)

        for sequence in range(order_count):
            hour = int(rng.betavariate(5, 2) * 24)
            minute = rng.randrange(60)
            second = rng.randrange(60)
            timestamp = day.replace(hour=hour, minute=minute, second=second)
            customer_id = rng.randint(1, 5000)
            enterprise = customer_id in enterprise_ids
            tier = "Enterprise" if enterprise else rng.choices(("Standard", "Premium"), weights=(82, 18), k=1)[0]

            if enterprise:
                amount = round(rng.uniform(180, 2200) * rng.uniform(0.9, 1.3), 2)
            else:
                amount = round(rng.uniform(25, 500) * rng.uniform(0.8, 1.2), 2)

            channel = rng.choices(("Web", "Mobile", "Partner"), weights=(55, 38, 7), k=1)[0]
            order_id = order_id_start + len(orders)
            order_row = {
                "order_id": order_id,
                "customer_id": customer_id if customer_id not in bad_customer_ids else None,
                "product_id": rng.randint(1, product_count),
                "channel": channel,
                "amount": amount,
                "order_timestamp": timestamp.isoformat(),
                "currency": "USD",
            }

            if enterprise and in_outage(timestamp):
                amount_factor = rng.uniform(0.85, 1.15)
                order_row["amount"] = round(order_row["amount"] * amount_factor, 2)

            gateway_roll = rng.random()
            if gateway_roll < 0.70:
                gateway = "NimbusPay"
            elif gateway_roll < 0.88:
                gateway = "CedarPay"
            else:
                gateway = "OrbitPay"

            final_status = "succeeded"
            attempts = 1
            if gateway == "NimbusPay" and in_outage(timestamp):
                if rng.random() < 0.60:
                    final_status = "failed"
                    attempts = rng.randint(2, 4)
            elif rng.random() < 0.025:
                final_status = "failed"
                attempts = rng.randint(2, 3)

            for attempt in range(1, attempts + 1):
                status = "failed" if attempt < attempts or final_status == "failed" else "succeeded"
                if attempt == attempts and final_status == "failed" and rng.random() < 0.008:
                    status = "unknown_status"
                if gateway == "NimbusPay" and in_outage(timestamp):
                    latency = round(rng.uniform(1400, 3200), 1)
                elif status == "failed":
                    latency = round(rng.uniform(500, 1200), 1)
                else:
                    latency = round(rng.uniform(80, 450), 1)
                payments.append({
                    "payment_id": payment_id_start + len(payments),
                    "order_id": order_id,
                    "gateway": gateway,
                    "attempt_number": attempt,
                    "status": status,
                    "latency_ms": latency,
                    "payment_timestamp": timestamp.isoformat(),
                    "refund_amount": 0.0,
                })

            if final_status == "succeeded" and rng.random() < 0.018:
                payments.append({
                    "payment_id": payment_id_start + len(payments),
                    "order_id": order_id,
                    "gateway": gateway,
                    "attempt_number": attempts + 1,
                    "status": "refunded",
                    "latency_ms": 0.0,
                    "payment_timestamp": (timestamp + timedelta(days=rng.randint(1, 5))).isoformat(),
                    "refund_amount": amount,
                })

            orders.append(order_row)
        day += timedelta(days=1)

    if inject_quality_issues:
        if len(orders) >= 20:
            for index in rng.sample(range(20, len(orders)), 8):
                orders[index]["amount"] = round(rng.choice((0, -rng.uniform(1, 100))), 2)
        if len(orders) >= 100:
            for index in rng.sample(range(100, len(orders)), 6):
                orders[index]["order_timestamp"] = (HISTORICAL_END + timedelta(days=90)).isoformat()
        if orders:
            orders.append(orders[0].copy())

    order_fields = ("order_id", "customer_id", "product_id", "channel", "amount", "order_timestamp", "currency")
    payment_fields = ("payment_id", "order_id", "gateway", "attempt_number", "status", "latency_ms", "payment_timestamp", "refund_amount")
    order_files = multipart_csv(
        base_dir / "orders",
        orders,
        order_fields,
        file_prefix=file_prefix,
        clear_existing=clear_existing,
    )
    payment_files = multipart_csv(
        base_dir / "payments",
        payments,
        payment_fields,
        file_prefix=file_prefix,
        clear_existing=clear_existing,
    )
    return orders, payments, order_files + payment_files


def write_manifest(base_dir, row_counts, mode, start_day, end_day):
    manifest = (
        f"mode={mode}\n"
        f"start_day={start_day.isoformat()}\n"
        f"end_day={end_day.isoformat()}\n"
        f"outage_start={OUTAGE_START.isoformat()}\n"
        f"outage_end={OUTAGE_END.isoformat()}\n"
        + "".join(f"{name}_rows={count}\n" for name, count in row_counts.items())
    )
    (base_dir / "manifest.txt").write_text(manifest, encoding="utf-8")


def upload_to_volume(local_dir: Path, profile: str, files=None):
    destination = "dbfs:/Volumes/paygw/paygw_schema/landing"
    if files is None:
        command = [
            "databricks", "fs", "cp", "-r", str(local_dir), destination,
            "--overwrite", "--profile", profile,
        ]
        subprocess.run(command, check=True)
        return

    for path in files:
        remote_path = f"{destination}/{path.parent.name}/{path.name}"
        command = [
            "databricks", "fs", "cp", str(path), remote_path,
            "--profile", profile,
        ]
        subprocess.run(command, check=True)


def main():
    parser = argparse.ArgumentParser(description="Generate synthetic Payments Lakehouse source files")
    parser.add_argument("--mode", choices=("historical", "add-day"), default="historical")
    parser.add_argument("--day", type=str, help="YYYY-MM-DD for add-day mode")
    parser.add_argument("--seed", type=int, default=20260924)
    parser.add_argument("--output", type=Path, default=Path(".landing-local"))
    parser.add_argument("--profile", type=str, help="Databricks CLI profile for optional upload")
    args = parser.parse_args()

    if args.mode == "historical":
        rng = random.Random(args.seed)
        if args.output.exists():
            shutil.rmtree(args.output)
        args.output.mkdir(parents=True)
        products = generate_products(rng)
        multipart_csv(
            args.output / "products",
            products,
            ("product_id", "product_name", "category", "list_price"),
        )
        start_day = HISTORICAL_START
        end_day = HISTORICAL_END
        customer_rows, enterprise_ids, _ = generate_customers(rng, args.output)
        order_id_start = 1000001
        payment_id_start = 5000001
        file_prefix = "part"
        inject_quality_issues = True
        clear_existing = True
    else:
        if not args.day:
            parser.error("--day YYYY-MM-DD is required for add-day mode")
        start_day = datetime.strptime(args.day, "%Y-%m-%d")
        end_day = start_day
        if not (args.output / "customers").exists():
            parser.error("add-day mode requires existing historical data in --output")
        if not (args.output / "orders").exists() or not (args.output / "payments").exists():
            parser.error("add-day mode requires existing historical orders and payments in --output")

        day_prefix = start_day.strftime("part-%Y%m%d")
        for source in ("orders", "payments"):
            if list((args.output / source).glob(f"{day_prefix}-*.csv")):
                parser.error(
                    f"Files for {start_day.date()} already exist in {source}; refusing to duplicate the day"
                )

        enterprise_ids = set()
        customer_files = sorted((args.output / "customers").glob("part-*.csv"))
        if not customer_files:
            parser.error("No historical customer files found in --output")
        for customer_file in customer_files:
            with customer_file.open(newline="", encoding="utf-8") as handle:
                for row in csv.DictReader(handle):
                    if row["operation"] == "INSERT" and row["tier"] == "Enterprise":
                        enterprise_ids.add(int(row["customer_id"]))

        def max_source_id(source, field):
            maximum = 0
            for source_file in (args.output / source).glob("part-*.csv"):
                with source_file.open(newline="", encoding="utf-8") as handle:
                    for row in csv.DictReader(handle):
                        maximum = max(maximum, int(row[field]))
            return maximum

        order_id_start = max_source_id("orders", "order_id") + 1
        payment_id_start = max_source_id("payments", "payment_id") + 1
        file_prefix = day_prefix
        inject_quality_issues = False
        clear_existing = False
        customer_rows = []
        products = []
        rng = random.Random(args.seed + start_day.date().toordinal())

    orders, payments, generated_files = generate_orders_payments(
        rng,
        args.output,
        enterprise_ids,
        start_day,
        end_day,
        order_id_start=order_id_start,
        payment_id_start=payment_id_start,
        inject_quality_issues=inject_quality_issues,
        file_prefix=file_prefix,
        clear_existing=clear_existing,
    )
    if args.mode == "historical":
        write_manifest(
            args.output,
            {
                "products": len(products),
                "customers": len(customer_rows),
                "orders": len(orders),
                "payments": len(payments),
            },
            args.mode,
            start_day,
            end_day,
        )

    if args.profile:
        upload_to_volume(
            args.output,
            args.profile,
            files=generated_files if args.mode == "add-day" else None,
        )

    print(
        f"Generated {args.mode} data from {start_day.date()} through {end_day.date()}: "
        f"{len(products)} products, {len(customer_rows)} customer records, "
        f"{len(orders)} orders, {len(payments)} payment attempts."
    )


if __name__ == "__main__":
    sys.exit(main())
