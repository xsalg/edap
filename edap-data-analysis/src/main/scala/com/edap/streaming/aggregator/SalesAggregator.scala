package com.edap.streaming.aggregator

import org.apache.spark.sql.{DataFrame, SparkSession, Column}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._
import org.apache.spark.sql.expressions.Window

/**
 * 销售聚合器
 *
 * 功能说明:
 * 对订单数据进行多维度销售统计
 *
 * 统计维度:
 * - 时间维度: 窗口时间
 * - 商品维度: product_id, product_name
 * - 品类维度: category_id, category_name
 * - 区域维度: province_code, province_name
 *
 * 统计指标:
 * - 销售额: sum(amount)
 * - 订单数: count(order_id)
 * - 客单价: avg(amount)
 * - 商品数: sum(quantity)
 */
class SalesAggregator(spark: SparkSession) {

  import spark.implicits._

  /**
   * 按时间窗口聚合销售数据
   */
  def aggregateByTime(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec)
      .agg(
        sum("amount").as("total_amount"),
        count("order_id").as("order_count"),
        avg("amount").as("avg_order_amount"),
        sum("quantity").as("total_quantity")
      )
      .withColumn("window_start", $"window.start")
      .withColumn("window_end", $"window.end")
      .drop("window")
  }

  /**
   * 按商品聚合销售数据
   */
  def aggregateByProduct(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec, $"product_id", $"product_name", $"category_id", $"category_name")
      .agg(
        sum("amount").as("sales_amount"),
        sum("quantity").as("sales_count"),
        count("order_id").as("order_count")
      )
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 按品类聚合销售数据
   */
  def aggregateByCategory(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec, $"category_id", $"category_name")
      .agg(
        sum("amount").as("category_amount"),
        sum("quantity").as("category_quantity"),
        countDistinct("user_id").as("buyer_count")
      )
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 按区域聚合销售数据
   */
  def aggregateByRegion(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec, $"province_code", $"province_name")
      .agg(
        sum("amount").as("region_amount"),
        count("order_id").as("region_orders")
      )
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 计算热销排行
   */
  def getHotProducts(df: DataFrame, windowSpec: Column, topN: Int = 20): DataFrame = {
    val windowForRank = Window.partitionBy("window_time").orderBy($"sales_count".desc)

    df.groupBy(windowSpec, $"product_id", $"product_name")
      .agg(
        sum("quantity").as("sales_count"),
        sum("amount").as("sales_amount")
      )
      .withColumn("window_time", $"window.start")
      .withColumn("rank_num", row_number().over(windowForRank))
      .filter($"rank_num" <= lit(topN))
      .drop("window")
  }
}
