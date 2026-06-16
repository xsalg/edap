package com.edap.offline.jobs

import com.edap.AppConfig
import org.apache.spark.sql.{DataFrame, SaveMode}

import java.sql.DriverManager
import java.time.LocalDate
import java.util.Properties

/**
 * 离线任务JDBC工具。
 *
 * 功能:
 * - 统一读取 application.conf 中的 MySQL 连接配置。
 * - 提供按日期删除、留存结果删除、预测窗口删除、追加写入等公共方法。
 *
 * 设计原因:
 * - OfflineApp 支持重复运行同一天或同一时间段。
 * - 每个Job写入前先删除自己负责日期范围的旧结果，再追加新结果，避免重复运行产生重复数据。
 */
object OfflineJobJdbc {
  val url: String = AppConfig.MySQL.realtimeUrl

  val properties: Properties = {
    val props = new Properties()
    props.setProperty("user", AppConfig.MySQL.username)
    props.setProperty("password", AppConfig.MySQL.password)
    props
  }

  def deleteByDate(tableName: String, dateColumn: String, statDate: String): Unit = {
    // 通用日报类清理方法，只删除当前统计日期，不影响其他日期历史结果。
    executeUpdate(s"DELETE FROM $tableName WHERE $dateColumn = ?", statDate)
  }

  def deleteRetention(statDate: String): Unit = {
    // 留存表同时包含stat_date和cohort_date。
    // 重跑某一天时，两种日期角色下的旧结果都需要清理。
    executeUpdate(
      "DELETE FROM ads_user_retention WHERE stat_date = ? OR cohort_date = ?",
      statDate,
      statDate
    )
  }

  def deleteForecastWindow(statDate: String, days: Int): Unit = {
    // 销售预测会一次写入statDate起连续days天预测结果。
    // 重跑时只清理这段预测窗口，不清空整张预测表。
    val startDate = LocalDate.parse(statDate)
    val endDate = startDate.plusDays(days.toLong - 1L)
    executeUpdate(
      "DELETE FROM ads_sales_forecast WHERE forecast_date BETWEEN ? AND ?",
      startDate.toString,
      endDate.toString
    )
  }

  def deleteWindowTime(tableName: String, windowTime: String): Unit = {
    executeUpdate(s"DELETE FROM $tableName WHERE window_time = ?", windowTime)
  }

  def append(df: DataFrame, tableName: String): Unit = {
    // 离线结果统一使用Append写入。
    // 幂等性由各Job在append前的delete动作保证。
    df.write.mode(SaveMode.Append).jdbc(url, tableName, properties)
  }

  private def executeUpdate(sql: String, params: String*): Unit = {
    val connection = DriverManager.getConnection(url, properties)
    try {
      val statement = connection.prepareStatement(sql)
      try {
        params.zipWithIndex.foreach { case (param, index) =>
          statement.setString(index + 1, param)
        }
        statement.executeUpdate()
      } finally {
        statement.close()
      }
    } finally {
      connection.close()
    }
  }
}
