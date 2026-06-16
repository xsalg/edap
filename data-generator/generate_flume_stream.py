#!/usr/bin/env python3
import argparse
import json
import os
import random
import time


PRODUCTS = [
    (1001003, "华为Mate70", 1001, "手机数码", 7999.0),
    (1001004, "三星S24", 1001, "手机数码", 5299.0),
    (1001006, "华为Mate60", 1001, "手机数码", 6399.0),
    (1002011, "苹果MacBook Pro", 1002, "电脑办公", 12999.0),
    (1002022, "联想拯救者笔记本", 1002, "电脑办公", 8999.0),
    (1002033, "戴尔 XPS 15", 1002, "电脑办公", 10999.0),
    (1003035, "优衣库T恤", 1003, "服装鞋帽", 129.0),
    (1003087, "波司登羽绒服", 1003, "服装鞋帽", 1927.88),
    (1004071, "婴幼儿奶粉", 1004, "食品生鲜", 155.38),
    (1004093, "智利车厘子", 1004, "食品生鲜", 198.18),
    (1005056, "雅诗兰黛精华", 1005, "美妆护肤", 699.0),
    (1006073, "海尔冰箱", 1006, "家用电器", 3999.0),
]

PROVINCES = [
    ("110000", "北京"),
    ("310000", "上海"),
    ("320000", "江苏"),
    ("330000", "浙江"),
    ("370000", "山东"),
    ("420000", "湖北"),
    ("440000", "广东"),
    ("510000", "四川"),
    ("610000", "陕西"),
]

DEVICES = ["移动端", "PC端", "小程序", "平板"]
CHANNELS = ["站内推荐", "搜索引擎", "广告投放", "直播间", "会员短信", "自然访问"]
PAYMENTS = ["支付宝", "微信支付", "银行卡", "余额"]


def money(value):
    return round(float(value), 2)


def choose_product():
    product = random.choice(PRODUCTS)
    discount = random.uniform(0.82, 1.08)
    return (*product[:4], money(product[4] * discount))


def jittered_time(base_ms, max_seconds):
    return base_ms + random.randint(0, max_seconds) * 1000 + random.randint(0, 900)


def build_user_action(base_ms, index, batch_seconds):
    product_id, _, category_id, category_name, price = choose_product()
    province_code, province_name = random.choice(PROVINCES)
    user_id = random.randint(300000, 999999)

    return {
        "user_id": user_id,
        "session_id": "S{}{:04d}".format(base_ms, index),
        "product_id": product_id,
        "category_id": category_id,
        "category_name": category_name,
        "action_type": random.choices(
            ["browse", "click", "add_cart", "purchase", "collect"],
            weights=[52, 24, 12, 8, 4],
        )[0],
        "timestamp": jittered_time(base_ms, batch_seconds),
        "province_code": province_code,
        "province_name": province_name,
        "device_type": random.choice(DEVICES),
        "source_channel": random.choice(CHANNELS),
        "duration_seconds": random.randint(8, 240),
        "is_new_user": random.random() < 0.12,
        "price": price,
        "page_url": "/product/{}".format(product_id),
    }


def build_order(base_ms, index, batch_seconds):
    product_id, product_name, category_id, category_name, price = choose_product()
    province_code, province_name = random.choice(PROVINCES)
    quantity = random.choices([1, 2, 3, 4, 5], weights=[55, 22, 12, 7, 4])[0]
    gross_amount = money(price * quantity)
    discount_amount = money(gross_amount * random.choice([0, 0, 0, 0.03, 0.06, 0.1]))
    shipping_fee = random.choice([0, 0, 0, 6, 8, 10])
    amount = money(max(gross_amount - discount_amount + shipping_fee, 1))
    created_at = jittered_time(base_ms, batch_seconds)
    status = random.choices(["paid", "completed", "unpaid", "cancelled"], weights=[55, 30, 10, 5])[0]

    return {
        "order_id": int(time.time() * 1000) * 1000 + index,
        "user_id": random.randint(300000, 999999),
        "product_id": product_id,
        "product_name": product_name,
        "category_id": category_id,
        "category_name": category_name,
        "amount": amount,
        "gross_amount": gross_amount,
        "discount_amount": discount_amount,
        "shipping_fee": shipping_fee,
        "quantity": quantity,
        "province_code": province_code,
        "province_name": province_name,
        "status": status,
        "order_status": status,
        "payment_method": random.choice(PAYMENTS),
        "refund_status": "none",
        "refund_amount": 0.0,
        "created_at": created_at,
        "pay_time": created_at + random.randint(10, 180) * 1000 if status in ("paid", "completed") else None,
        "coupon_id": random.choice([None, None, "C{}".format(random.randint(1000, 9999))]),
    }


def write_jsonl(path, rows):
    tmp_path = path + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as file:
        for row in rows:
            file.write(json.dumps(row, ensure_ascii=False) + "\n")
    os.rename(tmp_path, path)


def emit_batch(args, batch_index):
    now_ms = int(time.time() * 1000)
    suffix = "{}_{}".format(now_ms, batch_index)

    user_actions = [
        build_user_action(now_ms, index, args.batch_seconds)
        for index in range(args.actions)
    ]
    orders = [
        build_order(now_ms, index, args.batch_seconds)
        for index in range(args.orders)
    ]

    os.makedirs(args.user_dir, exist_ok=True)
    os.makedirs(args.order_dir, exist_ok=True)

    user_file = os.path.join(args.user_dir, "user_action_{}.json".format(suffix))
    order_file = os.path.join(args.order_dir, "orders_{}.json".format(suffix))

    write_jsonl(user_file, user_actions)
    write_jsonl(order_file, orders)

    print(
        "emitted batch={} user_action={} orders={} time={}".format(
            batch_index,
            len(user_actions),
            len(orders),
            time.strftime("%Y-%m-%d %H:%M:%S"),
        )
    )


def parse_args():
    parser = argparse.ArgumentParser(description="Generate current-time JSONL files for Flume spooldir.")
    parser.add_argument("--base-dir", default="/export/data/mock_data_BD2")
    parser.add_argument("--actions", type=int, default=80)
    parser.add_argument("--orders", type=int, default=36)
    parser.add_argument("--interval", type=int, default=30, help="seconds between batches in loop mode")
    parser.add_argument("--batches", type=int, default=1, help="batch count, use 0 for infinite loop")
    parser.add_argument("--batch-seconds", type=int, default=20, help="event time spread inside each batch")
    parser.add_argument("--seed", type=int, default=None)
    args = parser.parse_args()
    args.user_dir = os.path.join(args.base_dir, "flume_user_action")
    args.order_dir = os.path.join(args.base_dir, "flume_orders")
    return args


def main():
    args = parse_args()
    if args.seed is not None:
        random.seed(args.seed)

    batch_index = 1
    while args.batches == 0 or batch_index <= args.batches:
        emit_batch(args, batch_index)
        batch_index += 1
        if args.batches == 0 or batch_index <= args.batches:
            time.sleep(args.interval)


if __name__ == "__main__":
    main()
