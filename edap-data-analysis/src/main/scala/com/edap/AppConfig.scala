package com.edap

import com.typesafe.config.ConfigFactory
import scala.jdk.CollectionConverters._

object AppConfig {
  private val config = ConfigFactory.load()

  object Kafka {
    private val kafkaConfig = config.getConfig("kafka")
    val bootstrapServers = kafkaConfig.getString("bootstrap.servers")
    val groupId = kafkaConfig.getString("group.id")
    val topics = kafkaConfig.getConfigList("topics").asScala.map(_.getString("name")).toSet
  }

  object Spark {
    private val sparkConfig = config.getConfig("spark")
    val appName = sparkConfig.getString("app.name")
    val master = sparkConfig.getString("master")
    val checkpointDir = sparkConfig.getString("checkpoint.dir")
  }

  object MySQL {
    private val mysqlConfig = config.getConfig("mysql")
    val realtimeUrl = mysqlConfig.getString("realtime.url")
    val businessUrl = mysqlConfig.getString("business.url")
    val username = mysqlConfig.getString("username")
    val password = mysqlConfig.getString("password")
  }

  object HDFS {
    private val hdfsConfig = config.getConfig("hdfs")
    val warehousePath = hdfsConfig.getString("warehouse.path")
    val modelPath = hdfsConfig.getString("model.path")
  }
}
