#!/usr/bin/env python3
import argparse
import json
from datetime import datetime
from pathlib import Path

import pymysql


ROOT = Path(__file__).resolve().parent
DATA_DIR = ROOT / "data"


def parse_args():
    parser = argparse.ArgumentParser(description="Import generated JSONL files into DWD detail tables.")
    parser.add_argument("--truncate", action="store_true", help="truncate DWD tables before import")
    parser.add_argument("--batch-size", type=int, default=500, help="executemany batch size")
    return parser.parse_args()


def to_dt(ts_ms):
    return datetime.fromtimestamp(ts_ms / 1000.0).strftime("%Y-%m-%d %H:%M:%S")


def chunks(items, size):
    batch = []
    for item in items:
        batch.append(item)
        if len(batch) >= size:
            yield batch
            batch = []
    if batch:
        yield batch


def load_jsonl(path):
    with path.open("r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line:
                try:
                    yield json.loads(line)
                except json.JSONDecodeError as exc:
                    print("SKIP_BAD_JSON", path.name, exc)


def main():
    args = parse_args()
    user_action_file = DATA_DIR / "user_action.json"
    orders_file = DATA_DIR / "orders.json"

    conn = pymysql.connect(
        host="localhost",
        port=3306,
        user="root",
        password="123456",
        database="realtime_db",
        charset="utf8mb4",
        autocommit=False,
    )

    try:
        with conn.cursor() as cur:
            if args.truncate:
                cur.execute("TRUNCATE TABLE dwd_user_behavior_detail")
                cur.execute("TRUNCATE TABLE dwd_order_detail")
                print("TRUNCATED dwd tables")

            user_rows = (
                (
                    row["user_id"],
                    row.get("session_id") or f'{row["user_id"]}_{row["timestamp"]}',
                    row.get("product_id"),
                    row.get("category_id"),
                    row.get("category_name"),
                    "pv" if row.get("action_type") == "browse" else row.get("action_type"),
                    row.get("province_code"),
                    row.get("province_name"),
                    row.get("device_type") or "未知设备",
                    row.get("source_channel") or "未知渠道",
                    int(row.get("duration_seconds") or 0),
                    1 if row.get("is_new_user") else 0,
                    float(row.get("price") or 0),
                    row.get("page_url"),
                    to_dt(row["timestamp"]),
                )
                for row in load_jsonl(user_action_file)
            )

            user_sql = """
                INSERT INTO dwd_user_behavior_detail (
                    user_id, session_id, product_id, category_id, category_name, action_type,
                    province_code, province_name, device_type, source_channel, duration_seconds,
                    is_new_user, price, page_url, event_time
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
            """
            inserted_user = 0
            for batch in chunks(user_rows, args.batch_size):
                cur.executemany(user_sql, batch)
                inserted_user += cur.rowcount
            print("IMPORTED dwd_user_behavior_detail", inserted_user)

            order_rows = (
                (
                    row["order_id"],
                    row["user_id"],
                    row["product_id"],
                    row.get("product_name"),
                    row.get("category_id"),
                    row.get("category_name"),
                    float(row.get("amount") or 0),
                    float(row.get("gross_amount") or row.get("amount") or 0),
                    float(row.get("discount_amount") or 0),
                    float(row.get("shipping_fee") or 0),
                    int(row.get("quantity") or 0),
                    row.get("province_code"),
                    row.get("province_name"),
                    row.get("status"),
                    row.get("order_status") or row.get("status"),
                    row.get("payment_method"),
                    row.get("refund_status") or "none",
                    float(row.get("refund_amount") or 0),
                    row.get("coupon_id"),
                    row.get("created_at"),
                    row.get("pay_time"),
                    to_dt(row["created_at"]),
                )
                for row in load_jsonl(orders_file)
            )

            order_sql = """
                INSERT INTO dwd_order_detail (
                    order_id, user_id, product_id, product_name, category_id, category_name,
                    amount, gross_amount, discount_amount, shipping_fee, quantity, province_code,
                    province_name, status, order_status, payment_method, refund_status,
                    refund_amount, coupon_id, created_at_ts, pay_time_ts, event_time
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                ON DUPLICATE KEY UPDATE
                    user_id=VALUES(user_id),
                    product_id=VALUES(product_id),
                    product_name=VALUES(product_name),
                    category_id=VALUES(category_id),
                    category_name=VALUES(category_name),
                    amount=VALUES(amount),
                    gross_amount=VALUES(gross_amount),
                    discount_amount=VALUES(discount_amount),
                    shipping_fee=VALUES(shipping_fee),
                    quantity=VALUES(quantity),
                    province_code=VALUES(province_code),
                    province_name=VALUES(province_name),
                    status=VALUES(status),
                    order_status=VALUES(order_status),
                    payment_method=VALUES(payment_method),
                    refund_status=VALUES(refund_status),
                    refund_amount=VALUES(refund_amount),
                    coupon_id=VALUES(coupon_id),
                    created_at_ts=VALUES(created_at_ts),
                    pay_time_ts=VALUES(pay_time_ts),
                    event_time=VALUES(event_time)
            """
            inserted_order = 0
            for batch in chunks(order_rows, args.batch_size):
                cur.executemany(order_sql, batch)
                inserted_order += cur.rowcount
            print("IMPORTED dwd_order_detail", inserted_order)

        conn.commit()
    finally:
        conn.close()


if __name__ == "__main__":
    main()
