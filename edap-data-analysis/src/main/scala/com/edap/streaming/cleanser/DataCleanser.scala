package com.edap.streaming.cleanser

import org.apache.spark.sql.{DataFrame, SparkSession}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._

/**
 * 数据清洗器 - 数据质量提升
 *
 * 功能说明:
 * 对原始数据进行清洗和标准化处理
 *
 * 清洗策略:
 * 1. 空值处理: 填充默认值或过滤
 * 2. 异常值处理: 识别和处理离群点
 * 3. 数据标准化: 统一格式和单位
 * 4. 去重处理: 消除重复记录
 */
class DataCleanser(spark: SparkSession) {

  import spark.implicits._

  /**
   * 通用数据清洗
   * 包含去重、空值处理、异常值过滤
   */
  def cleanse(df: DataFrame): DataFrame = {
    var result = df

    // 1. 去重处理
    result = result.dropDuplicates()

    // 2. 空值处理
    result = handleNullValues(result)

    // 3. 异常值过滤
    result = filterOutliers(result)

    result
  }

  /**
   * 处理空值
   * - 数值型字段用0填充
   * - 字符串型字段用空字符串填充
   */
  private def handleNullValues(df: DataFrame): DataFrame = {
    df.na.fill(0, df.columns.filter(col => df.schema(col).dataType.isInstanceOf[NumericType]))
      .na.fill("", df.columns.filter(col => df.schema(col).dataType == StringType))
  }

  /**
   * 过滤异常值
   * - 金额为负数设为0
   * - 数量为负数设为0
   * - 时间戳异常过滤
   */
  private def filterOutliers(df: DataFrame): DataFrame = {
    var result = df

    // 过滤金额为负的记录
    if (df.columns.contains("amount")) {
      result = result.filter($"amount" >= 0)
    }

    // 过滤数量为负的记录
    if (df.columns.contains("quantity")) {
      result = result.filter($"quantity" >= 0)
    }

    // 过滤时间戳为负或过大的记录 (只保留合理范围)
    if (df.columns.contains("timestamp")) {
      val currentTime = System.currentTimeMillis()
      result = result.filter($"timestamp" > 0 && $"timestamp" <= currentTime)
    }

    result
  }

  /**
   * 清洗用户行为数据
   * 补充和标准化字段
   */
  def cleanseUserBehavior(df: DataFrame): DataFrame = {
    df.withColumn("action_type", lower($"action_type"))
      .withColumn("province_code",
        when($"province_code".isNull || $"province_code" === "", "UNKNOWN")
          .otherwise($"province_code"))
      .withColumn("session_id",
        when($"session_id".isNull, concat($"user_id", lit("_"), $"timestamp"))
          .otherwise($"session_id"))
  }

  /**
   * 清洗订单数据
   * 金额保留2位小数
   */
  def cleanseOrders(df: DataFrame): DataFrame = {
    df.withColumn("amount", round($"amount", 2))
      .withColumn("product_name",
        when($"product_name".isNull || $"product_name" === "", concat(lit("Product_"), $"product_id"))
          .otherwise($"product_name"))
      .withColumn("province_name",
        when($"province_name".isNull || $"province_name" === "", "Unknown")
          .otherwise($"province_name"))
  }

  /**
   * 字符串字段trim
   */
  def trimStrings(df: DataFrame): DataFrame = {
    val stringColumns = df.columns.filter(df.schema(_).dataType == StringType)
    stringColumns.foldLeft(df)((df, colName) => df.withColumn(colName, trim(df(colName))))
  }
}
