package com.edap.streaming.aggregator

import org.apache.spark.sql.{DataFrame, SparkSession, Column}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._

/**
 * 品类聚合器
 *
 * 功能说明:
 * 对用户行为数据进行品类维度的统计分析
 *
 * 统计指标:
 * - PV (Page View): 页面浏览次数
 * - UV (Unique Visitor): 独立访客数
 * - 点击次数: click行为统计
 * - 加购次数: add_cart行为统计
 * - 购买次数: purchase行为统计
 */
class CategoryAggregator(spark: SparkSession) {

  import spark.implicits._

  /**
   * 计算品类PV
   */
  def calculatePV(df: DataFrame, windowSpec: Column): DataFrame = {
    df.filter($"action_type" === "pv")
      .groupBy(windowSpec, $"category_id", $"category_name")
      .agg(count("*").as("pv_count"))
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 计算品类UV
   */
  def calculateUV(df: DataFrame, windowSpec: Column): DataFrame = {
    df.filter($"action_type" === "pv")
      .groupBy(windowSpec, $"category_id", $"category_name")
      .agg(countDistinct("user_id").as("uv_count"))
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 计算品类各行为统计
   */
  def calculateActionStats(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec, $"category_id", $"category_name", $"action_type")
      .agg(count("*").as("action_count"))
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 计算品类转化率
   */
  def calculateConversionRate(df: DataFrame, windowSpec: Column): DataFrame = {
    val actionStats = calculateActionStats(df, windowSpec)

    val pvData = actionStats.filter($"action_type" === "pv")
      .withColumnRenamed("action_count", "pv_count")

    val purchaseData = actionStats.filter($"action_type" === "purchase")
      .withColumnRenamed("action_count", "purchase_count")

    pvData.join(purchaseData.drop("category_id", "category_name", "window_start"),
      Seq("window_start"), "left")
      .na.fill(0, Seq("purchase_count"))
      .withColumn("conversion_rate",
        when($"pv_count" > 0, round($"purchase_count" / $"pv_count" * 100, 2))
          .otherwise(lit(0)))
  }
}
