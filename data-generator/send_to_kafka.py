#!/usr/bin/env python3
"""
Send local JSONL files to Kafka directly.

This script is useful for quick debugging when you do not want to go through
Flume. Normal project runs should still use Flume.
"""

import json
import time
import argparse
from pathlib import Path

from kafka import KafkaProducer
from kafka.errors import KafkaError


KAFKA_BOOTSTRAP_SERVERS = "node1:9092"
BASE_DIR = Path(__file__).resolve().parent
USER_ACTION_FILE = BASE_DIR / "data" / "user_action.json"
ORDERS_FILE = BASE_DIR / "data" / "orders.json"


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


def send_messages(producer, topic, file_path, batch_size=200, pause_ms=0):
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

    inflight = []
    for i, line in enumerate(lines, start=1):
        try:
            payload = json.loads(line.strip())
            future = producer.send(topic, value=payload)
            inflight.append((i, future))

            if i % batch_size == 0:
                for line_no, item in inflight:
                    item.get(timeout=15)
                    success_count += 1
                inflight = []
                producer.flush()
                print(f"       progress: {i}/{len(lines)}")
                if pause_ms > 0:
                    time.sleep(pause_ms / 1000.0)
        except json.JSONDecodeError as exc:
            print(f"       [WARN] JSON parse error at line {i}: {exc}")
            error_count += 1
        except KafkaError as exc:
            print(f"       [WARN] Kafka send error at line {i}: {exc}")
            error_count += 1
        except Exception as exc:
            print(f"       [WARN] Unexpected send error at line {i}: {exc}")
            error_count += 1

    if inflight:
        for line_no, item in inflight:
            try:
                item.get(timeout=15)
                success_count += 1
            except Exception as exc:
                print(f"       [WARN] Unexpected send error at line {line_no}: {exc}")
                error_count += 1

    producer.flush()
    print(f"[OK] Done. success={success_count}, failed={error_count}")
    return success_count, error_count


def parse_args():
    parser = argparse.ArgumentParser(description="Send local JSONL files to Kafka.")
    parser.add_argument("--batch-size", type=int, default=200, help="send ack batch size")
    parser.add_argument("--pause-ms", type=int, default=0, help="pause between flush batches")
    return parser.parse_args()


def main():
    args = parse_args()
    producer = create_producer()
    if producer is None:
        return

    try:
        success1, error1 = send_messages(producer, "user_action", USER_ACTION_FILE, batch_size=args.batch_size, pause_ms=args.pause_ms)
        success2, error2 = send_messages(producer, "orders", ORDERS_FILE, batch_size=args.batch_size, pause_ms=args.pause_ms)
    finally:
        producer.close()

    print("\nSummary")
    print(f"  user_action: success={success1}, failed={error1}")
    print(f"  orders: success={success2}, failed={error2}")


if __name__ == "__main__":
    main()
