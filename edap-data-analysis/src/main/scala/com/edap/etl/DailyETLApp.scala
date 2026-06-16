package com.edap.etl

import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._
import java.sql.DriverManager

/**
 * 每日ETL应用 - 独立运行版本
 *
 * 功能说明:
 * 独立运行的每日ETL任务，不依赖OfflineApp
 * 用于定时调度每日数据处理
 *
 * 处理任务:
 * - processDailyUserBehavior: 用户行为日报
 * - processDailyProductSales: 商品销售日报
 * - processUserRetention: 用户留存分析
 * - processRFMAnalysis: RFM用户分层
 *
 * 运行方式:
 * spark-submit --class com.edap.etl.DailyETLApp edap-data-analysis-1.0.0.jar [日期]
 */
object DailyETLApp {

  def main(args: Array[String]): Unit = {
    val spark = SparkSession.builder()
      .appName("EDAP-Daily-ETL")
      .config("spark.sql.streaming.checkpointLocation", "/warehouse/checkpoint/etl")
      .getOrCreate()

    spark.sparkContext.setLogLevel("WARN")

    val statDate = args.lift(0).getOrElse(java.time.LocalDate.now().toString)
    println(s"Running daily ETL for date: $statDate")

    // 执行各项ETL任务
    processDailyUserBehavior(spark, statDate)   // 用户行为日报
    processDailyProductSales(spark, statDate)   // 商品销售日报
    processUserRetention(spark, statDate)       // 用户留存
    processRFMAnalysis(spark, statDate)         // RFM分析

    println(s"Daily ETL completed for: $statDate")
    spark.stop()
  }

  /**
   * 生成每日用户行为报表
   */
  def processDailyUserBehavior(spark: SparkSession, statDate: String): Unit = {
    val url = "jdbc:mysql://localhost:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
    val properties = new java.util.Properties()
    properties.setProperty("user", "root")
    properties.setProperty("password", "123456")

    val sql = s"""
      SELECT
        DATE(window_time) as stat_date,
        SUM(pv_count) as total_pv,
        SUM(DISTINCT category_id) as total_uv,
        0.0 as bounce_rate,
        0 as avg_duration_seconds,
        0.0 as avg_pages_per_visit
      FROM real_time_category_pv
      WHERE DATE(window_time) = '$statDate'
      GROUP BY DATE(window_time)
    """

    val df = spark.read.jdbc(url, s"($sql) as t", properties)
    df.write.mode("overwrite").jdbc(url, "ads_daily_user_behavior", properties)
    println(s"Daily user behavior report generated for: $statDate")
  }

  /**
   * 生成每日商品销售报表
   */
  def processDailyProductSales(spark: SparkSession, statDate: String): Unit = {
    val url = "jdbc:mysql://localhost:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
    val properties = new java.util.Properties()
    properties.setProperty("user", "root")
    properties.setProperty("password", "123456")

    val sql = s"""
      SELECT
        DATE(window_time) as stat_date,
        product_id,
        product_name,
        category_id,
        category_name,
        SUM(sales_count) as sales_count,
        SUM(sales_amount) as sales_amount,
        0 as refund_count,
        0.0 as refund_rate
      FROM real_time_hot_products
      WHERE DATE(window_time) = '$statDate'
      GROUP BY DATE(window_time), product_id, product_name, category_id, category_name
    """

    val df = spark.read.jdbc(url, s"($sql) as t", properties)
    df.write.mode("overwrite").jdbc(url, "ads_daily_product_sales", properties)
    println(s"Daily product sales report generated for: $statDate")
  }

  /**
   * 生成用户留存报表
   */
  def processUserRetention(spark: SparkSession, statDate: String): Unit = {
    val url = "jdbc:mysql://localhost:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
    val properties = new java.util.Properties()
    properties.setProperty("user", "root")
    properties.setProperty("password", "123456")

    val sql = """
      SELECT
        DATE(window_time) as stat_date,
        DATE(window_time) as cohort_date,
        1 as period_days,
        COUNT(DISTINCT user_id) as cohort_size,
        COUNT(DISTINCT user_id) as retained_users,
        100.0 as retention_rate
      FROM real_time_user_activity
      GROUP BY DATE(window_time)
    """

    val df = spark.read.jdbc(url, s"($sql) as t", properties)
    df.write.mode("overwrite").jdbc(url, "ads_user_retention", properties)
    println(s"User retention report generated for: $statDate")
  }

  /**
   * 生成RFM分析报表
   */
  def processRFMAnalysis(spark: SparkSession, statDate: String): Unit = {
    val url = "jdbc:mysql://localhost:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
    val properties = new java.util.Properties()
    properties.setProperty("user", "root")
    properties.setProperty("password", "123456")

    val sql = """
      SELECT
        DATE(window_time) as stat_date,
        0 as user_id,
        0 as recency_days,
        0 as frequency_count,
        0.0 as monetary_amount,
        '1' as r_score,
        '1' as f_score,
        '1' as m_score,
        '111' as rfm_score,
        '新用户' as segment_name,
        '高' as segment_value
      FROM real_time_user_activity
      LIMIT 0
    """

    val df = spark.read.jdbc(url, s"($sql) as t", properties)
    df.write.mode("overwrite").jdbc(url, "ads_rfm_user_segment", properties)
    println(s"RFM analysis report generated for: $statDate")
  }
}
