package com.edap.streaming.aggregator

import org.apache.spark.sql.{DataFrame, SparkSession, Column}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._
import org.apache.spark.sql.expressions.Window

/**
 * 商品聚合器
 *
 * 功能说明:
 * 对订单数据进行商品维度的统计分析
 *
 * 统计指标:
 * - 销量: 销售数量总和
 * - 销售额: 销售金额总和
 * - 订单数: 订单笔数
 * - 平均价格: 商品平均单价
 */
class ProductAggregator(spark: SparkSession) {

  import spark.implicits._

  /**
   * 计算商品销量和销售额
   */
  def aggregateProductSales(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec, $"product_id", $"product_name", $"category_id", $"category_name")
      .agg(
        sum("quantity").as("sales_count"),
        sum("amount").as("sales_amount"),
        count("order_id").as("order_count")
      )
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 计算商品平均价格
   */
  def calculateAveragePrice(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec, $"product_id", $"product_name")
      .agg(
        avg("amount").as("avg_price"),
        min("amount").as("min_price"),
        max("amount").as("max_price")
      )
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 获取热销商品排行
   */
  def getTopSellingProducts(df: DataFrame, windowSpec: Column, topN: Int = 20): DataFrame = {
    val rankWindow = Window.partitionBy("window_start").orderBy($"sales_count".desc)

    df.groupBy(windowSpec, $"product_id", $"product_name", $"category_id", $"category_name")
      .agg(
        sum("quantity").as("sales_count"),
        sum("amount").as("sales_amount")
      )
      .withColumn("window_start", $"window.start")
      .withColumn("rank", row_number().over(rankWindow))
      .filter($"rank" <= lit(topN))
      .drop("window")
  }

  /**
   * 计算商品销售趋势
   */
  def calculateSalesTrend(df: DataFrame, windowSpec: Column): DataFrame = {
    val productSales = aggregateProductSales(df, windowSpec)

    val windowForTrend = Window.partitionBy("product_id").orderBy("window_start")

    productSales
      .withColumn("prev_sales_count", lag("sales_count", 1).over(windowForTrend))
      .withColumn("sales_growth",
        when($"prev_sales_count" > 0,
          round(($"sales_count" - $"prev_sales_count") / $"prev_sales_count" * 100, 2))
          .otherwise(lit(0)))
  }
}
