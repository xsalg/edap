#!/usr/bin/env python3
"""
Send generated JSONL files to Kafka directly.

This script is for quick testing only. In the normal project flow, Flume reads
the same JSONL files from spool directories and writes them to Kafka.
"""

import argparse
import json
import time

from kafka import KafkaProducer
from kafka.errors import KafkaError


KAFKA_BOOTSTRAP_SERVERS = "node1:9092"
USER_ACTION_FILE = "/export/data/mock_data_BD2/user_action.json"
ORDERS_FILE = "/export/data/mock_data_BD2/orders.json"


def create_producer():
    try:
        producer = KafkaProducer(
            bootstrap_servers=KAFKA_BOOTSTRAP_SERVERS,
            value_serializer=lambda v: json.dumps(v, ensure_ascii=False).encode("utf-8"),
            acks="1",
            retries=3,
        )
        print(f"[OK] Kafka producer connected to {KAFKA_BOOTSTRAP_SERVERS}")
        return producer
    except Exception as exc:
        print(f"[ERROR] Kafka connection failed: {exc}")
        return None


def send_messages(producer, topic, file_path, batch_size=100):
    print(f"\n[INFO] Sending file to topic: {topic}")
    print(f"       source: {file_path}")

    try:
        with open(file_path, "r", encoding="utf-8") as f:
            lines = f.readlines()
    except FileNotFoundError:
        print(f"[ERROR] File not found: {file_path}")
        return 0, 0

    success_count = 0
    error_count = 0

    for i, line in enumerate(lines, start=1):
        try:
            payload = json.loads(line.strip())
            producer.send(topic, value=payload)
            success_count += 1

            if i % batch_size == 0:
                print(f"       progress: {i}/{len(lines)}")
        except json.JSONDecodeError as exc:
            print(f"       [WARN] JSON parse error at line {i}: {exc}")
            error_count += 1
        except KafkaError as exc:
            print(f"       [WARN] Kafka send error at line {i}: {exc}")
            error_count += 1

    producer.flush()
    print(f"[OK] Done. success={success_count}, failed={error_count}")
    return success_count, error_count


def send_once(producer):
    success1, error1 = send_messages(producer, "user_action", USER_ACTION_FILE)
    success2, error2 = send_messages(producer, "orders", ORDERS_FILE)
    print("\nSummary")
    print(f"  user_action: success={success1}, failed={error1}")
    print(f"  orders: success={success2}, failed={error2}")


def send_loop(producer, interval, rounds):
    for round_num in range(1, rounds + 1):
        print(f"\n[INFO] Round {round_num}/{rounds}")
        send_once(producer)
        if round_num < rounds:
            time.sleep(interval)


def main():
    parser = argparse.ArgumentParser(description="Send EDAP JSONL data to Kafka.")
    parser.add_argument("--loop", action="store_true", help="send repeatedly")
    parser.add_argument("--interval", type=int, default=5, help="seconds between rounds")
    parser.add_argument("--rounds", type=int, default=100, help="loop rounds")
    args = parser.parse_args()

    producer = create_producer()
    if producer is None:
        return

    try:
        if args.loop:
            send_loop(producer, args.interval, args.rounds)
        else:
            send_once(producer)
    except KeyboardInterrupt:
        print("\n[INFO] Stopped by user.")
    finally:
        producer.close()


if __name__ == "__main__":
    main()
