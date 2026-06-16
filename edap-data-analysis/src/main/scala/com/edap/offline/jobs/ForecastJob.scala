package com.edap.offline.jobs

import org.apache.spark.sql.{DataFrame, SparkSession}
import org.apache.spark.sql.functions._

/**
 * 销售预测任务。
 *
 * 输入:
 * - real_time_sales_summary: 实时销售窗口汇总结果。
 *
 * 输出:
 * - ads_sales_forecast: 销售预测结果表。
 *
 * 当前口径:
 * - 读取最近1008个实时销售窗口作为历史样本。
 * - 使用简单均值和标准差生成未来3天预测值和上下界。
 * - 当前算法偏演示用途，适合说明“历史数据二次分析”链路。
 *
 * 后续增强:
 * - 可以替换为 Spark MLlib 回归模型、移动平均、指数平滑或 Prophet 类时间序列模型。
 */
class ForecastJob(spark: SparkSession) {

  import spark.implicits._

  private val url = OfflineJobJdbc.url
  private val properties = OfflineJobJdbc.properties

  def run(statDate: String): Unit = {
    println(s"Running ForecastJob for: $statDate")

    // 读取最近1008个窗口。
    // 如果窗口粒度为5分钟，1008个窗口约等于3.5天，用于本地演示已经足够。
    val salesHistorySql =
      """
        SELECT window_start, total_amount, total_orders
        FROM real_time_sales_summary
        ORDER BY window_start DESC
        LIMIT 1008
      """

    val salesHistoryDF = spark.read.jdbc(url, s"($salesHistorySql) AS t", properties)

    if (salesHistoryDF.isEmpty) {
      println("No historical sales data found for forecasting")
      return
    }

    val forecastDF = simpleForecast(salesHistoryDF, statDate)
    OfflineJobJdbc.deleteForecastWindow(statDate, 7)
    OfflineJobJdbc.append(forecastDF, "ads_sales_forecast")
    println(s"ForecastJob completed for: $statDate")
  }

  private def simpleForecast(historyDF: DataFrame, statDate: String): DataFrame = {
    // 简单预测算法:
    // - predicted_amount 基于历史平均销售额，并按天加入小幅增长系数。
    // - predicted_orders 基于历史平均订单数，并按天加入小幅增长系数。
    // - lower_bound/upper_bound 使用历史销售额标准差形成预测区间。
    val metrics = historyDF.agg(
      avg("total_amount").as("avg_amount"),
      avg("total_orders").as("avg_orders"),
      coalesce(stddev("total_amount"), lit(0.0)).as("stddev_amount")
    ).first()

    val avgAmount = Option(metrics.getAs[Number]("avg_amount")).map(_.doubleValue()).getOrElse(0.0)
    val avgOrders = Option(metrics.getAs[Number]("avg_orders")).map(_.doubleValue()).getOrElse(0.0)
    val stddevAmount = Option(metrics.getAs[Number]("stddev_amount")).map(_.doubleValue()).getOrElse(0.0)

    (0 until 7).map { days =>
      val growth = 1.0 + days * 0.02
      val orderGrowth = 1.0 + days * 0.01
      val predictedAmount = avgAmount * growth
      (
        java.sql.Date.valueOf(java.time.LocalDate.parse(statDate).plusDays(days.toLong)),
        BigDecimal(predictedAmount).setScale(2, BigDecimal.RoundingMode.HALF_UP).bigDecimal,
        Math.round(avgOrders * orderGrowth).toLong,
        BigDecimal(math.max(0.0, predictedAmount - stddevAmount)).setScale(2, BigDecimal.RoundingMode.HALF_UP).bigDecimal,
        BigDecimal(predictedAmount + stddevAmount).setScale(2, BigDecimal.RoundingMode.HALF_UP).bigDecimal
      )
    }.toDF("forecast_date", "predicted_amount", "predicted_orders", "lower_bound", "upper_bound")
  }
}
