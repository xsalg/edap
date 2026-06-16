package com.edap.offline.pipeline

import org.apache.spark.sql.{DataFrame, SparkSession}
import org.apache.spark.sql.expressions.Window
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._

/**
 * ETL数据管道 - 离线数据处理核心类
 *
 * 功能说明:
 * 1. 从MySQL和HDFS读取原始数据
 * 2. 执行ODS/DWD/DWS/ADS分层处理
 * 3. 将结果写回MySQL和HDFS
 *
 * 数据分层:
 * - ODS层: 原始数据层，保持数据原貌
 * - DWD层: 明细数据层，数据清洗标准化
 * - DWS层: 汇总数据层，按主题聚合
 * - ADS层: 应用数据层，直接可用的报表数据
 */
class ETLPipeline(spark: SparkSession) {

  import spark.implicits._

  /**
   * 从MySQL读取数据
   * @param sql 查询SQL语句
   * @return DataFrame
   */
  def readFromMySQL(sql: String): DataFrame = {
    val url = "jdbc:mysql://localhost:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
    val properties = new java.util.Properties()
    properties.setProperty("user", "root")
    properties.setProperty("password", "123456")

    spark.read.jdbc(url, s"($sql) as t", properties)
  }

  /**
   * 从HDFS读取数据
   * @param path HDFS路径
   * @param format 文件格式 (parquet/orc/json等)
   */
  def readFromHDFS(path: String, format: String = "parquet"): DataFrame = {
    spark.read.format(format).load(path)
  }

  /**
   * 写入HDFS
   * @param df 要写入的DataFrame
   * @param path 目标路径
   * @param format 文件格式
   */
  def writeToHDFS(df: DataFrame, path: String, format: String = "parquet"): Unit = {
    df.write.mode("overwrite").format(format).save(path)
  }

  /**
   * 写入MySQL
   * @param df 要写入的DataFrame
   * @param table 目标表名
   */
  def writeToMySQL(df: DataFrame, table: String): Unit = {
    val url = "jdbc:mysql://localhost:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
    val properties = new java.util.Properties()
    properties.setProperty("user", "root")
    properties.setProperty("password", "123456")

    df.write.mode("overwrite").jdbc(url, table, properties)
  }

  /**
   * ODS层处理 - 读取原始数据
   * 从MySQL实时库读取数据作为ODS层
   */
  def processODS(): DataFrame = {
    val ordersSql = "SELECT * FROM real_time_sales_summary"
    val behaviorSql = "SELECT * FROM real_time_category_pv"

    val ordersDF = readFromMySQL(ordersSql)
    val behaviorDF = readFromMySQL(behaviorSql)

    ordersDF.createOrReplaceTempView("ods_orders")
    behaviorDF.createOrReplaceTempView("ods_behavior")

    spark.sql("SELECT * FROM ods_orders")
  }

  /**
   * DWD层处理 - 数据清洗和标准化
   * 添加ETL时间和数据日期标识
   */
  def processDWD(df: DataFrame): DataFrame = {
    df.withColumn("etl_time", current_timestamp())
       .withColumn("data_date", lit(java.time.LocalDate.now().toString))
  }

  /**
   * DWS层处理 - 数据汇总
   * 按日期聚合计算汇总指标
   */
  def processDWS(df: DataFrame): DataFrame = {
    df.groupBy("data_date")
      .agg(
        sum("total_amount").as("daily_amount"),
        sum("total_orders").as("daily_orders"),
        avg("total_amount").as("avg_daily_amount")
      )
  }

  /**
   * ADS层处理 - 应用数据准备
   * 添加报表日期字段
   */
  def processADS(df: DataFrame): DataFrame = {
    df.withColumn("report_date", current_date())
  }
}
