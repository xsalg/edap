#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
EDAP mock data generator.

Outputs JSON Lines files:
  user_action.json
  orders.json
"""

from __future__ import annotations

import argparse
import io
import json
import os
import random
import time
from collections import Counter
from datetime import datetime, timedelta


DEFAULT_OUTPUT_DIR = "/export/data/mock_data_BD2"
DEFAULT_USER_COUNT = 10000
DEFAULT_ORDER_COUNT = 10000
DEFAULT_DAYS_RANGE = 14
DEFAULT_USER_POOL_SIZE = 900
DEFAULT_REFERENCE_DATE = datetime(2026, 5, 18)


ACTION_WEIGHTS = {
    "browse": 60,
    "click": 20,
    "add_cart": 10,
    "purchase": 8,
    "collect": 2,
}

DEVICE_WEIGHTS = {
    "移动端": 62,
    "PC": 26,
    "平板": 8,
    "小程序": 4,
}

CHANNEL_WEIGHTS = {
    "自然流量": 34,
    "搜索引擎": 22,
    "站内推荐": 18,
    "广告投放": 14,
    "社交媒体": 8,
    "短信召回": 4,
}

PAYMENT_WEIGHTS = {
    "支付宝": 42,
    "微信支付": 38,
    "银行卡": 12,
    "余额": 8,
}

ORDER_STATUS_WEIGHTS = {
    "paid": 48,
    "completed": 32,
    "unpaid": 10,
    "cancelled": 6,
    "refunded": 4,
}

CATEGORIES = [
    {"id": 1001, "name": "手机数码", "price_range": (999, 9999)},
    {"id": 1002, "name": "电脑办公", "price_range": (1999, 19999)},
    {"id": 1003, "name": "服装鞋帽", "price_range": (99, 1999)},
    {"id": 1004, "name": "食品生鲜", "price_range": (9.9, 299)},
    {"id": 1005, "name": "美妆护肤", "price_range": (49, 999)},
    {"id": 1006, "name": "家用电器", "price_range": (299, 9999)},
    {"id": 1007, "name": "母婴玩具", "price_range": (39, 1999)},
    {"id": 1008, "name": "图书音像", "price_range": (19, 299)},
]

PROVINCES = [
    {"code": "110000", "name": "北京"},
    {"code": "310000", "name": "上海"},
    {"code": "440000", "name": "广东"},
    {"code": "330000", "name": "浙江"},
    {"code": "320000", "name": "江苏"},
    {"code": "510000", "name": "四川"},
    {"code": "420000", "name": "湖北"},
    {"code": "610000", "name": "陕西"},
    {"code": "370000", "name": "山东"},
    {"code": "410000", "name": "河南"},
]

PRODUCT_NAMES = {
    1001: ["iPhone 15 Pro", "小米14 Ultra", "华为Mate60", "三星S24", "OPPO Find X7"],
    1002: ["联想拯救者笔记本", "戴尔 XPS 15", "华为MateBook", "苹果MacBook Pro", "华硕天选"],
    1003: ["Nike运动鞋", "Adidas卫衣", "优衣库T恤", "波司登羽绒服", "杰克琼斯牛仔外套"],
    1004: ["阳澄湖大闸蟹", "智利车厘子", "有机蔬菜礼盒", "进口红酒", "婴幼儿奶粉"],
    1005: ["兰蔻小黑瓶", "雅诗兰黛精华", "SK-II神仙水", "迪奥口红", "香奈儿香水"],
    1006: ["海尔冰箱", "美的空调", "小米扫地机器人", "戴森吸尘器", "九阳破壁机"],
    1007: ["乐高积木", "费雪健身架", "贝亲奶瓶", "好奇纸尿裤", "小猪佩奇玩具"],
    1008: ["三体全集", "人类简史", "活着", "百年孤独", "解忧杂货店"],
}


def weighted_choice(weights):
    items = list(weights.items())
    total = sum(weight for _, weight in items)
    threshold = random.uniform(0, total)
    current = 0
    for value, weight in items:
        current += weight
        if current >= threshold:
            return value
    return items[-1][0]


def random_timestamp(base_time, days_range):
    random_seconds = random.randint(0, days_range * 24 * 3600)
    return int((base_time - timedelta(seconds=random_seconds)).timestamp() * 1000)


def timestamp_after(start_ms, min_seconds=5, max_seconds=1800):
    return start_ms + random.randint(min_seconds, max_seconds) * 1000


def generate_session_id(user_id, seq):
    return f"S{user_id}{seq:06d}"


def random_duration_seconds(action_type):
    if action_type == "browse":
        return random.randint(8, 600)
    if action_type == "click":
        return random.randint(3, 180)
    if action_type == "add_cart":
        return random.randint(20, 420)
    if action_type == "purchase":
        return random.randint(30, 900)
    return random.randint(10, 300)


def random_page_url(action_type, category_id, product_id):
    if action_type in {"browse", "click", "collect", "add_cart", "purchase"}:
        return f"/product/{product_id}"
    return f"/category/{category_id}"


def build_product_catalog():
    products = []
    product_lookup = {}
    category_products = {}
    for category in CATEGORIES:
        cat_id = category["id"]
        cat_name = category["name"]
        low, high = category["price_range"]
        category_products[cat_id] = []
        for idx in range(1, 100):
            product_name = PRODUCT_NAMES[cat_id][(idx - 1) % len(PRODUCT_NAMES[cat_id])]
            price = round(random.uniform(low, high), 2)
            product = {
                "product_id": cat_id * 1000 + idx,
                "category_id": cat_id,
                "category_name": cat_name,
                "product_name": product_name,
                "unit_price": price,
            }
            products.append(product)
            product_lookup[product["product_id"]] = product
            category_products[cat_id].append(product)
    return products, product_lookup, category_products


def build_user_pool():
    user_pool = []
    for user_id in range(100001, 100001 + DEFAULT_USER_POOL_SIZE):
        province = random.choice(PROVINCES)
        favorite_categories = random.sample([category["id"] for category in CATEGORIES], k=random.randint(1, 3))
        user_pool.append({
            "user_id": user_id,
            "province_code": province["code"],
            "province_name": province["name"],
            "device_type": weighted_choice(DEVICE_WEIGHTS),
            "source_channel": weighted_choice(CHANNEL_WEIGHTS),
            "is_new_user": random.random() < 0.12,
            "retention_level": weighted_choice({
                "high": 28,
                "medium": 47,
                "low": 25,
            }),
            "favorite_categories": favorite_categories,
        })
    return user_pool


def build_active_dates(base_date, days_range, retention_level):
    all_dates = [base_date - timedelta(days=offset) for offset in range(days_range)]
    if retention_level == "high":
        streak_len = random.randint(7, min(days_range, 12))
        start = base_date - timedelta(days=streak_len - 1)
        active_dates = [start + timedelta(days=offset) for offset in range(streak_len)]
        extras = random.sample(all_dates, k=min(2, len(all_dates)))
        return sorted(set(active_dates + extras))
    elif retention_level == "medium":
        streak_len = random.randint(4, min(days_range, 7))
        end_offset = random.randint(0, 3)
        end_date = base_date - timedelta(days=end_offset)
        start = end_date - timedelta(days=streak_len - 1)
        active_dates = [start + timedelta(days=offset) for offset in range(streak_len)]
        extras = random.sample(all_dates, k=min(2, len(all_dates)))
        return sorted(set(active_dates + extras))
    else:
        chosen = sorted(random.sample(all_dates, min(random.randint(1, 3), len(all_dates))))
        return chosen


def build_user_profiles(days_range):
    base_date = DEFAULT_REFERENCE_DATE.date()
    profiles = []
    for user in build_user_pool():
        active_dates = build_active_dates(base_date, days_range, user["retention_level"])
        if base_date in active_dates and (base_date - timedelta(days=1)) not in active_dates and random.random() < 0.85:
            active_dates.append(base_date - timedelta(days=1))
        active_dates = sorted(set(active_dates))
        profiles.append({**user, "active_dates": active_dates})
    return profiles


def weighted_category():
    weights = [15, 20, 25, 10, 12, 8, 5, 5]
    threshold = random.uniform(0, sum(weights))
    current = 0
    for category, weight in zip(CATEGORIES, weights):
        current += weight
        if current >= threshold:
            return category
    return CATEGORIES[-1]


def weighted_choice_from_items(items):
    total_weight = sum(weight for _, weight in items)
    threshold = random.uniform(0, total_weight)
    current = 0
    for item, weight in items:
        current += weight
        if current >= threshold:
            return item
    return items[-1][0]


def pick_user_by_date(user_profiles, target_date):
    active = []
    fallback = []
    for user in user_profiles:
        if target_date in user["active_dates"]:
            if user["retention_level"] == "high":
                weight = 5
            elif user["retention_level"] == "medium":
                weight = 3
            else:
                weight = 1
            active.append((user, weight))
        fallback.append((user, 1))
    source = active or fallback
    return weighted_choice_from_items(source)


def pick_product_for_user(category_products, user):
    category_id = random.choice(user["favorite_categories"]) if random.random() < 0.7 else weighted_category()["id"]
    return random.choice(category_products[category_id])


def random_timestamp_for_date(target_date):
    hour = random.randint(8, 23)
    minute = random.randint(0, 59)
    second = random.randint(0, 59)
    dt = datetime(target_date.year, target_date.month, target_date.day, hour, minute, second)
    return int(dt.timestamp() * 1000)


def build_session_actions():
    return weighted_choice_from_items([
        (["browse"], 5),
        (["browse", "browse"], 10),
        (["browse", "browse", "click"], 15),
        (["browse", "browse", "browse", "click"], 15),
        (["browse", "browse", "click", "browse", "add_cart"], 15),
        (["browse", "browse", "click", "browse", "add_cart", "purchase"], 20),
        (["browse", "browse", "browse", "click", "browse", "purchase"], 10),
        (["browse", "collect"], 5),
        (["browse", "browse", "collect"], 5),
    ])


def generate_user_behavior(count=DEFAULT_USER_COUNT, days_range=DEFAULT_DAYS_RANGE, user_profiles=None, category_products=None):
    print(f"Generating {count} user_action records...")
    behaviors = []
    base_date = DEFAULT_REFERENCE_DATE.date()
    user_profiles = user_profiles or build_user_profiles(days_range)
    if category_products is None:
        _, _, category_products = build_product_catalog()
    candidate_dates = [base_date - timedelta(days=offset) for offset in range(days_range)]

    session_seq = 1
    while len(behaviors) < count:
        target_date = weighted_choice_from_items([
            (candidate_dates[0], 9),
            (candidate_dates[1], 9),
            (candidate_dates[2], 8),
            (candidate_dates[3], 8),
            (candidate_dates[4], 7),
            (candidate_dates[5], 7),
            (candidate_dates[6], 6),
            (candidate_dates[7], 5),
            (candidate_dates[8], 4),
            (candidate_dates[9], 3),
            (candidate_dates[10], 2),
            (candidate_dates[11], 2),
            (candidate_dates[12], 1),
            (candidate_dates[13], 1),
        ])
        user = pick_user_by_date(user_profiles, target_date)
        product = pick_product_for_user(category_products, user)
        session_actions = build_session_actions()
        session_id = generate_session_id(user["user_id"], session_seq)
        event_ts = random_timestamp_for_date(target_date)

        for action_type in session_actions:
            behavior = {
                "user_id": user["user_id"],
                "session_id": session_id,
                "product_id": product["product_id"],
                "category_id": product["category_id"],
                "category_name": product["category_name"],
                "action_type": action_type,
                "timestamp": event_ts,
                "province_code": user["province_code"],
                "province_name": user["province_name"],
                "device_type": user["device_type"],
                "source_channel": user["source_channel"],
                "duration_seconds": random_duration_seconds(action_type),
                "is_new_user": user["is_new_user"],
                "price": product["unit_price"],
                "page_url": random_page_url(action_type, product["category_id"], product["product_id"]),
            }
            behaviors.append(behavior)
            event_ts += random.randint(5, 90) * 1000
            if len(behaviors) >= count:
                break
        session_seq += 1

        if len(behaviors) % 2000 == 0:
            print(f"  generated {len(behaviors)}/{count}")

    return behaviors


def generate_orders(count=DEFAULT_ORDER_COUNT, days_range=DEFAULT_DAYS_RANGE, user_profiles=None, category_products=None):
    print(f"Generating {count} orders records...")
    orders = []
    base_date = DEFAULT_REFERENCE_DATE.date()
    user_profiles = user_profiles or build_user_profiles(days_range)
    if category_products is None:
        _, _, category_products = build_product_catalog()
    candidate_dates = [base_date - timedelta(days=offset) for offset in range(days_range)]

    order_id_base = int(time.time() * 1000)
    for i in range(count):
        target_date = weighted_choice_from_items([
            (candidate_dates[0], 9),
            (candidate_dates[1], 9),
            (candidate_dates[2], 8),
            (candidate_dates[3], 8),
            (candidate_dates[4], 7),
            (candidate_dates[5], 7),
            (candidate_dates[6], 6),
            (candidate_dates[7], 5),
            (candidate_dates[8], 4),
            (candidate_dates[9], 3),
            (candidate_dates[10], 2),
            (candidate_dates[11], 2),
            (candidate_dates[12], 1),
            (candidate_dates[13], 1),
        ])
        user = pick_user_by_date(user_profiles, target_date)
        product = pick_product_for_user(category_products, user)

        quantity = random.randint(1, 5)
        gross_amount = round(product["unit_price"] * quantity, 2)
        discount_amount = round(gross_amount * random.choice([0, 0, 0, 0.03, 0.05, 0.08, 0.10]), 2)
        shipping_fee = random.choice([0, 0, 0, 6, 8, 10, 12])
        amount = round(max(gross_amount - discount_amount + shipping_fee, 0.01), 2)

        status = weighted_choice(ORDER_STATUS_WEIGHTS)
        created_at = random_timestamp_for_date(target_date)
        pay_time = timestamp_after(created_at) if status in {"paid", "completed", "refunded"} else None

        if status == "refunded" or (target_date >= base_date - timedelta(days=6) and random.random() < 0.12) or random.random() < 0.03:
            refund_status = random.choice(["partial_refund", "full_refund"])
            refund_amount = amount if refund_status == "full_refund" else round(amount * random.uniform(0.15, 0.75), 2)
            status = "refunded"
        else:
            refund_status = "none"
            refund_amount = 0.0

        order = {
            "order_id": order_id_base + i + 1,
            "user_id": user["user_id"],
            "product_id": product["product_id"],
            "product_name": product["product_name"],
            "category_id": product["category_id"],
            "category_name": product["category_name"],
            "amount": amount,
            "gross_amount": gross_amount,
            "discount_amount": discount_amount,
            "shipping_fee": shipping_fee,
            "quantity": quantity,
            "province_code": user["province_code"],
            "province_name": user["province_name"],
            "status": status,
            "order_status": status,
            "payment_method": weighted_choice(PAYMENT_WEIGHTS),
            "refund_status": refund_status,
            "refund_amount": round(refund_amount, 2),
            "created_at": created_at,
            "pay_time": pay_time,
            "coupon_id": f"C{random.randint(1000, 9999)}" if discount_amount > 0 else None,
        }
        orders.append(order)

        if (i + 1) % 2000 == 0:
            print(f"  generated {i + 1}/{count}")

    return orders


def save_to_jsonl(data, filename):
    output_dir = os.path.dirname(filename)
    if output_dir and not os.path.exists(output_dir):
        os.makedirs(output_dir)
    with io.open(filename, "w", encoding="utf-8") as f:
        for item in data:
            f.write(json.dumps(item, ensure_ascii=False) + "\n")
    print(f"Saved {len(data)} records to {filename}")


def print_counter(title, values):
    print(title)
    for key, value in Counter(values).most_common():
        print(f"  {key}: {value}")


def parse_args():
    parser = argparse.ArgumentParser(description="Generate EDAP JSONL mock data.")
    parser.add_argument("--user-count", type=int, default=DEFAULT_USER_COUNT, help="user_action record count")
    parser.add_argument("--order-count", type=int, default=DEFAULT_ORDER_COUNT, help="orders record count")
    parser.add_argument("--all-count", type=int, help="set both user_action and orders record counts")
    parser.add_argument("--output", type=str, default=DEFAULT_OUTPUT_DIR, help="output directory")
    parser.add_argument("--seed", type=int, default=42, help="random seed")
    parser.add_argument("--days-range", type=int, default=DEFAULT_DAYS_RANGE, help="random timestamp day range")
    return parser.parse_args()


def main():
    args = parse_args()
    random.seed(args.seed)

    user_count = args.all_count if args.all_count is not None else args.user_count
    order_count = args.all_count if args.all_count is not None else args.order_count

    output_dir = args.output
    user_action_file = os.path.join(output_dir, "user_action.json")
    orders_file = os.path.join(output_dir, "orders.json")

    print("=" * 72)
    print("EDAP mock data generator")
    print("=" * 72)
    print(f"Output directory: {output_dir}")
    print(f"user_action records: {user_count}")
    print(f"orders records: {order_count}")

    user_profiles = build_user_profiles(args.days_range)
    _, _, category_products = build_product_catalog()

    user_actions = generate_user_behavior(user_count, days_range=args.days_range, user_profiles=user_profiles, category_products=category_products)
    orders = generate_orders(order_count, days_range=args.days_range, user_profiles=user_profiles, category_products=category_products)

    save_to_jsonl(user_actions, user_action_file)
    save_to_jsonl(orders, orders_file)

    print_counter("Action distribution:", [row["action_type"] for row in user_actions])
    print_counter("Channel distribution:", [row["source_channel"] for row in user_actions])
    print_counter("Device distribution:", [row["device_type"] for row in user_actions])
    print_counter("Order status distribution:", [row["status"] for row in orders])
    print_counter("Payment distribution:", [row["payment_method"] for row in orders])

    print("=" * 72)
    print("Done. Upload user_action.json and orders.json to /export/data/mock_data_BD2.")


if __name__ == "__main__":
    main()
