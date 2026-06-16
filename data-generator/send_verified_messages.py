#!/usr/bin/env python3
import argparse
import json
import random
import time

from kafka import KafkaProducer


DEFAULT_BOOTSTRAP = "node1:9092"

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


def now_window_base_ms():
    now = int(time.time())
    window_start = now - (now % 300)
    return window_start * 1000


def jittered_time(base_ms, max_seconds=260):
    return base_ms + random.randint(5, max_seconds) * 1000 + random.randint(0, 900)


def money(value):
    return round(float(value), 2)


def choose_product():
    product = random.choice(PRODUCTS)
    discount = random.uniform(0.82, 1.08)
    return (*product[:4], money(product[4] * discount))


def build_user_action(base_ms, user_id, session_id, action_type):
    product_id, product_name, category_id, category_name, price = choose_product()
    province_code, province_name = random.choice(PROVINCES)
    event_time = jittered_time(base_ms)

    return {
        "user_id": user_id,
        "session_id": session_id,
        "product_id": product_id,
        "category_id": category_id,
        "category_name": category_name,
        "action_type": action_type,
        "timestamp": event_time,
        "province_code": province_code,
        "province_name": province_name,
        "device_type": random.choice(DEVICES),
        "source_channel": random.choice(CHANNELS),
        "duration_seconds": random.randint(8, 240),
        "is_new_user": random.random() < 0.12,
        "price": price,
        "page_url": f"/product/{product_id}",
    }


def build_order(base_ms, sequence):
    product_id, product_name, category_id, category_name, price = choose_product()
    province_code, province_name = random.choice(PROVINCES)
    quantity = random.choices([1, 2, 3, 4, 5], weights=[55, 22, 12, 7, 4])[0]
    gross_amount = money(price * quantity)
    discount_amount = money(gross_amount * random.choice([0, 0, 0, 0.03, 0.06, 0.1]))
    shipping_fee = random.choice([0, 0, 0, 6, 8, 10])
    amount = money(max(gross_amount - discount_amount + shipping_fee, 1))
    created_at = jittered_time(base_ms)
    status = random.choices(
        ["paid", "completed", "unpaid", "cancelled"],
        weights=[55, 30, 10, 5],
    )[0]

    return {
        "order_id": int(time.time() * 1000) * 1000 + sequence,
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
        "pay_time": created_at + random.randint(10, 180) * 1000 if status in {"paid", "completed"} else None,
        "coupon_id": random.choice([None, None, f"C{random.randint(1000, 9999)}"]),
    }


def build_records(action_count, order_count):
    base_ms = now_window_base_ms()
    records = []

    for index in range(action_count):
        user_id = random.randint(300000, 999999)
        session_id = f"S{base_ms}{index:04d}"
        action_type = random.choices(
            ["browse", "click", "add_cart", "purchase", "collect"],
            weights=[52, 24, 12, 8, 4],
        )[0]
        records.append(("user_action", build_user_action(base_ms, user_id, session_id, action_type)))

    for index in range(order_count):
        records.append(("orders", build_order(base_ms, index)))

    random.shuffle(records)
    return records


def parse_args():
    parser = argparse.ArgumentParser(description="Send current-window demo data to EDAP Kafka topics.")
    parser.add_argument("--bootstrap", default=DEFAULT_BOOTSTRAP, help="Kafka bootstrap server, default: node1:9092")
    parser.add_argument("--actions", type=int, default=80, help="user_action message count, default: 80")
    parser.add_argument("--orders", type=int, default=36, help="orders message count, default: 36")
    parser.add_argument("--seed", type=int, default=None, help="optional random seed")
    return parser.parse_args()


def main():
    args = parse_args()
    if args.seed is not None:
        random.seed(args.seed)

    producer = KafkaProducer(
        bootstrap_servers=args.bootstrap,
        value_serializer=lambda v: json.dumps(v, ensure_ascii=False).encode("utf-8"),
        acks="all",
        retries=3,
    )

    topic_counts = {"user_action": 0, "orders": 0}
    latest_offsets = {}

    for topic, payload in build_records(args.actions, args.orders):
        meta = producer.send(topic, payload).get(timeout=15)
        topic_counts[topic] += 1
        latest_offsets[topic] = meta.offset

    producer.flush()
    producer.close()

    print(
        "sent "
        f"user_action={topic_counts['user_action']} "
        f"orders={topic_counts['orders']} "
        f"bootstrap={args.bootstrap}"
    )
    for topic, offset in latest_offsets.items():
        print(f"latest {topic} offset={offset}")


if __name__ == "__main__":
    main()
