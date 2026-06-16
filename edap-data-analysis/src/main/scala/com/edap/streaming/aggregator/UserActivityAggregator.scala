package com.edap.streaming.aggregator

import org.apache.spark.sql.{DataFrame, SparkSession, Column}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._

/**
 * 用户活跃聚合器
 *
 * 功能说明:
 * 统计分析用户行为和活跃度
 *
 * 统计指标:
 * - DAU (Daily Active Users): 日活跃用户数
 * - 新用户数: 注册用户数
 * - 会话数: session次数
 * - 人均点击数: 总点击/活跃用户
 */
class UserActivityAggregator(spark: SparkSession) {

  import spark.implicits._

  /**
   * 计算用户活跃度
   */
  def aggregateUserActivity(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec)
      .agg(
        countDistinct("user_id").as("active_users"),
        count("session_id").as("session_count"),
        count("*").as("total_actions")
      )
      .withColumn("window_start", $"window.start")
      .withColumn("avg_actions_per_user", round($"total_actions" / $"active_users", 2))
      .drop("window")
  }

  /**
   * 计算新用户数
   */
  def calculateNewUsers(df: DataFrame, windowSpec: Column): DataFrame = {
    df.filter($"action_type" === "register")
      .groupBy(windowSpec)
      .agg(
        countDistinct("user_id").as("new_users")
      )
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 计算用户行为分布
   */
  def calculateActionDistribution(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec, col("action_type"))
      .agg(count("*").as("action_count"))
      .withColumn("window_start", $"window.start")
      .drop("window")
  }

  /**
   * 计算用户留存
   */
  def calculateRetention(df: DataFrame, windowSpec: Column): DataFrame = {
    val currentWindow = df.groupBy(windowSpec, col("user_id"))
      .agg(count("*").as("action_count"))
      .withColumn("window_start", $"window.start")
      .drop("window")

    currentWindow
  }

  /**
   * 计算用户粘性指标
   */
  def calculateEngagementMetrics(df: DataFrame, windowSpec: Column): DataFrame = {
    df.groupBy(windowSpec)
      .agg(
        countDistinct("user_id").as("dau"),
        count("session_id").as("sessions"),
        count(when($"action_type" === "purchase", 1)).as("purchases"),
        count(when($"action_type" === "add_cart", 1)).as("add_carts")
      )
      .withColumn("window_start", $"window.start")
      .withColumn("purchase_rate",
        when($"dau" > 0, round($"purchases" / $"dau" * 100, 2))
          .otherwise(lit(0)))
      .withColumn("cart_rate",
        when($"dau" > 0, round($"add_carts" / $"dau" * 100, 2))
          .otherwise(lit(0)))
      .drop("window")
  }
}
