package com.edap.streaming

import com.edap.AppConfig
import com.edap.streaming.processor.RealtimeDataProcessor
import org.apache.kafka.common.serialization.StringDeserializer
import org.apache.spark.sql.SparkSession
import org.apache.spark.streaming._
import org.apache.spark.streaming.kafka010._

/**
 * Spark Streaming 实时分析入口。
 *
 * 输入:
 * - Kafka topic `user_action`: 用户行为事件，每行是一条 JSON。
 * - Kafka topic `orders`: 订单事件，每行是一条 JSON。
 *
 * 处理策略:
 * - 每 60 秒拉取一批 Kafka 数据。
 * - 先按 topic 拆分，再分别按用户行为 schema、订单 schema 解析，避免两类 JSON 混在一起导致字段丢失。
 * - 具体指标计算交给 RealtimeDataProcessor。
 *
 * 输出:
 * - MySQL realtime_db.real_time_* 实时结果表。
 *
 * 配置来源:
 * - Kafka、Spark、MySQL 参数统一读取 src/main/resources/application.conf。
 */
object StreamingApp {

  def main(args: Array[String]): Unit = {
    val spark = SparkSession.builder()
      .appName(AppConfig.Spark.appName)
      .master(AppConfig.Spark.master)
      .config("spark.sql.streaming.checkpointLocation", AppConfig.Spark.checkpointDir)
      .config("spark.sql.session.timeZone", "Asia/Shanghai")
      .getOrCreate()

    // 微批间隔为60秒。每分钟处理一次Kafka新增数据，适合课堂演示和本地开发。
    val ssc = new StreamingContext(spark.sparkContext, Seconds(60))

    val kafkaParams = Map(
      "bootstrap.servers" -> AppConfig.Kafka.bootstrapServers,
      "group.id" -> AppConfig.Kafka.groupId,
      "auto.offset.reset" -> "latest",
      "enable.auto.commit" -> "false",
      "key.deserializer" -> classOf[StringDeserializer].getName,
      "value.deserializer" -> classOf[StringDeserializer].getName
    )

    val topics = AppConfig.Kafka.topics.toSeq

    val kafkaStream = KafkaUtils.createDirectStream[String, String](
      ssc,
      LocationStrategies.PreferConsistent,
      ConsumerStrategies.Subscribe[String, String](topics, kafkaParams)
    )

    val processor = new RealtimeDataProcessor(spark)

    kafkaStream
      .map(record => (record.topic(), record.value()))
      .filter(_._2 != null)
      .foreachRDD { rdd =>
        if (!rdd.isEmpty()) {
          val sparkSession = spark
          import sparkSession.implicits._

          // 同一批次内可能同时包含 user_action 和 orders。
          // 这里按 topic 二次过滤后分别 read.json，确保用户行为字段和订单字段不会互相污染。
          rdd.map(_._1).distinct().collect().foreach {
            case "user_action" =>
              val topicRDD = rdd.filter(_._1 == "user_action").map(_._2)
              val df = sparkSession.read.json(topicRDD)
              processor.processUserBehavior(df)
            case "orders" =>
              val topicRDD = rdd.filter(_._1 == "orders").map(_._2)
              val df = sparkSession.read.json(topicRDD)
              processor.processOrders(df)
            case topic =>
              println(s"Unknown topic: $topic")
          }
        }
      }

    ssc.start()
    ssc.awaitTermination()
  }
}
