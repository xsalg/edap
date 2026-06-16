package com.edap.streaming.sink

import org.apache.spark.sql.{DataFrame, SaveMode, SparkSession}
import java.util.Properties

/**
 * MySQL数据汇 - 数据写入组件
 *
 * 功能说明:
 * 提供写入MySQL数据库的功能
 * 支持普通写入、批量Upsert、重试机制
 *
 * 连接配置:
 * - 默认连接realtime_db
 * - 支持批量写入优化
 * - 内置重试机制提高可靠性
 */
class MySQLSink(spark: SparkSession) {

  private val url = "jdbc:mysql://node1:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
  private val properties = new Properties()
  properties.setProperty("user", "root")
  properties.setProperty("password", "123456")
  properties.setProperty("driver", "com.mysql.cj.jdbc.Driver")
  properties.setProperty("batchSize", "1000")
  properties.setProperty("rewriteBatchedStatements", "true")

  /**
   * 写入数据到MySQL表
   *
   * @param df 要写入的DataFrame
   * @param tableName 目标表名
   * @param mode 写入模式 (Append/Overwrite/Ignore/ErrorIfExists)
   */
  def writeToTable(df: DataFrame, tableName: String, mode: SaveMode = SaveMode.Append): Unit = {
    try {
      df.write
        .mode(mode)
        .jdbc(url, tableName, properties)
      println(s"Successfully wrote to $tableName")
    } catch {
      case e: Exception =>
        println(s"Failed to write to $tableName: ${e.getMessage}")
    }
  }

  /**
   * 批量Upsert写入
   * 当主键冲突时更新数据
   *
   * @param df 要写入的DataFrame
   * @param tableName 目标表名
   * @param keyColumn 主键列名
   */
  def batchUpsert(df: DataFrame, tableName: String, keyColumn: String): Unit = {
    df.createOrReplaceTempView(s"temp_$tableName")
    val columns = df.columns.filter(_ != keyColumn).mkString(", ")
    val placeholders = df.columns.filter(_ != keyColumn).map(_ => "?").mkString(", ")

    val sql = s"""
      INSERT INTO $tableName ($keyColumn, $columns)
      SELECT $keyColumn, $columns FROM temp_$tableName
      ON DUPLICATE KEY UPDATE $columns = VALUES($columns)
    """

    spark.sql(sql).write.mode(SaveMode.Ignore).jdbc(url, tableName, properties)
  }

  /**
   * 带重试的写入
   * 写入失败时自动重试
   *
   * @param df 要写入的DataFrame
   * @param tableName 目标表名
   * @param maxRetries 最大重试次数
   */
  def writeWithRetry(df: DataFrame, tableName: String, maxRetries: Int = 3): Unit = {
    var retries = 0
    var success = false

    while (!success && retries < maxRetries) {
      try {
        writeToTable(df, tableName)
        success = true
      } catch {
        case e: Exception =>
          retries += 1
          println(s"Write failed, retry $retries/$maxRetries: ${e.getMessage}")
          Thread.sleep(1000 * retries)
      }
    }

    if (!success) {
      println(s"Failed to write to $tableName after $maxRetries retries")
    }
  }
}
