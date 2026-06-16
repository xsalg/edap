package com.edap.streaming

import java.{util => ju}
import scala.jdk.CollectionConverters._
import org.apache.kafka.clients.consumer.ConsumerConfig
import org.apache.kafka.clients.producer.{KafkaProducer, ProducerConfig}
import org.apache.kafka.common.serialization.{StringDeserializer, StringSerializer}
import org.apache.spark.streaming.kafka010._
import org.apache.spark.streaming.StreamingContext

class KafkaConnector(
  bootstrapServers: String,
  groupId: String,
  topics: Seq[String]
) {

  private val kafkaParams: ju.Map[String, Object] = new ju.HashMap()
  kafkaParams.put(ConsumerConfig.BOOTSTRAP_SERVERS_CONFIG, bootstrapServers)
  kafkaParams.put(ConsumerConfig.GROUP_ID_CONFIG, groupId)
  kafkaParams.put(ConsumerConfig.KEY_DESERIALIZER_CLASS_CONFIG, classOf[StringDeserializer].getName)
  kafkaParams.put(ConsumerConfig.VALUE_DESERIALIZER_CLASS_CONFIG, classOf[StringDeserializer].getName)
  kafkaParams.put(ConsumerConfig.AUTO_OFFSET_RESET_CONFIG, "latest")
  kafkaParams.put(ConsumerConfig.ENABLE_AUTO_COMMIT_CONFIG, "false")

  def getKafkaParams: ju.Map[String, Object] = kafkaParams

  def getTopicsAsJava: ju.Collection[String] = topics.asJava

  def getTopicsAsScala: Seq[String] = topics
}

object KafkaConnector {

  def apply(
    bootstrapServers: String,
    groupId: String,
    topics: Seq[String]
  ): KafkaConnector = {
    new KafkaConnector(bootstrapServers, groupId, topics)
  }

  def createProducer(bootstrapServers: String): KafkaProducer[String, String] = {
    val props = new ju.Properties()
    props.put(ProducerConfig.BOOTSTRAP_SERVERS_CONFIG, bootstrapServers)
    props.put(ProducerConfig.KEY_SERIALIZER_CLASS_CONFIG, classOf[StringSerializer].getName)
    props.put(ProducerConfig.VALUE_SERIALIZER_CLASS_CONFIG, classOf[StringSerializer].getName)
    props.put(ProducerConfig.ACKS_CONFIG, "all")
    props.put(ProducerConfig.RETRIES_CONFIG, "3")
    new KafkaProducer(props)
  }

  def createDirectStream(
    ssc: StreamingContext,
    kafkaConnector: KafkaConnector
  ) = {
    KafkaUtils.createDirectStream(
      ssc,
      LocationStrategies.PreferConsistent,
      ConsumerStrategies.Subscribe[String, String](
        kafkaConnector.getTopicsAsJava,
        kafkaConnector.getKafkaParams
      )
    )
  }
}
