# Data Generator

该目录存放项目演示和测试用的数据生成脚本。

## generate_flume_stream.py

推荐用于每天演示实时大屏和生成当天离线报表的前置数据。

脚本会生成当前日期、当前时间窗口内的用户行为和订单 JSONL 文件，并写入 Linux 虚拟机的 Flume 监听目录：

```text
/export/data/mock_data_BD2/flume_user_action
/export/data/mock_data_BD2/flume_orders
```

在虚拟机启动 Kafka、Flume、StreamingApp 后运行：

```bash
cd /export/data/mock_data_BD2
python3 generate_flume_stream.py --actions 120 --orders 50 --interval 30 --batches 0
```

停止生成数据时按 `Ctrl + C`。

生成的 `timestamp`、`created_at`、`pay_time` 都使用运行脚本时的当前毫秒时间戳。实时窗口最终由 `StreamingApp` 按事件时间聚合，Spark SQL 时区固定为 `Asia/Shanghai`。

## send_verified_messages.py

直接向 Kafka 发送当前时间窗口内的随机数据，适合快速验证 Kafka 和 StreamingApp 是否连通。

该脚本需要安装 `kafka-python`：

```bash
python3 -m pip install kafka-python
```

示例：

```bash
python3 send_verified_messages.py --bootstrap node1:9092 --actions 200 --orders 80
```

## 旧 JSON 文件复制方式

反复复制旧的 `user_action.json` 和 `orders.json` 只能回放旧日期数据。实时大屏和离线报表都按 JSON 内部的 `timestamp`、`created_at` 统计，不按文件复制时间统计。
