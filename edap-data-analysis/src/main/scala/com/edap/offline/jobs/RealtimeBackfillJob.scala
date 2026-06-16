package com.edap.offline.jobs

import org.apache.spark.sql.SparkSession

class RealtimeBackfillJob(spark: SparkSession) {

  private val url = OfflineJobJdbc.url
  private val properties = OfflineJobJdbc.properties

  def run(statDate: String): Unit = {
    println(s"Running RealtimeBackfillJob for: $statDate")
    backfillSalesSummary(statDate)
    backfillHotProducts(statDate)
    backfillRegionSales(statDate)
    backfillCategoryStats(statDate)
    backfillConversionFunnel(statDate)
    backfillUserActivity(statDate)
    println(s"RealtimeBackfillJob completed for: $statDate")
  }

  private def backfillSalesSummary(statDate: String): Unit = {
    val sql = s"""
      SELECT
        TIMESTAMP('$statDate 20:55:00') AS window_start,
        TIMESTAMP('$statDate 21:00:00') AS window_end,
        5 AS window_duration,
        COALESCE(SUM(amount), 0) AS total_amount,
        COUNT(*) AS total_orders,
        ROUND(COALESCE(SUM(amount) / NULLIF(COUNT(*), 0), 0), 2) AS avg_order_amount
      FROM dwd_order_detail
      WHERE DATE(event_time) = '$statDate'
    """
    val df = spark.read.jdbc(url, s"($sql) AS t", properties)
    OfflineJobJdbc.deleteByDate("real_time_sales_summary", "window_start", s"$statDate 20:55:00")
    OfflineJobJdbc.append(df, "real_time_sales_summary")
  }

  private def backfillHotProducts(statDate: String): Unit = {
    val sql = s"""
      SELECT
        product_id,
        MAX(product_name) AS product_name,
        MAX(category_id) AS category_id,
        MAX(category_name) AS category_name,
        SUM(quantity) AS sales_count,
        SUM(amount) AS sales_amount,
        ROW_NUMBER() OVER (ORDER BY SUM(amount) DESC) AS rank_num,
        TIMESTAMP('$statDate 20:55:00') AS window_time
      FROM dwd_order_detail
      WHERE DATE(event_time) = '$statDate'
      GROUP BY product_id
      ORDER BY sales_amount DESC
      LIMIT 20
    """
    val df = spark.read.jdbc(url, s"($sql) AS t", properties)
    OfflineJobJdbc.deleteByDate("real_time_hot_products", "window_time", s"$statDate 20:55:00")
    OfflineJobJdbc.append(df, "real_time_hot_products")
  }

  private def backfillRegionSales(statDate: String): Unit = {
    val sql = s"""
      SELECT
        province_code,
        MAX(province_name) AS province_name,
        SUM(amount) AS sales_amount,
        COUNT(*) AS order_count,
        TIMESTAMP('$statDate 20:55:00') AS window_time
      FROM dwd_order_detail
      WHERE DATE(event_time) = '$statDate'
      GROUP BY province_code
    """
    val df = spark.read.jdbc(url, s"($sql) AS t", properties)
    OfflineJobJdbc.deleteByDate("real_time_region_sales", "window_time", s"$statDate 20:55:00")
    OfflineJobJdbc.append(df, "real_time_region_sales")
  }

  private def backfillCategoryStats(statDate: String): Unit = {
    val pvSql = s"""
      SELECT
        category_id,
        MAX(category_name) AS category_name,
        SUM(CASE WHEN action_type = 'pv' THEN 1 ELSE 0 END) AS pv_count,
        TIMESTAMP('$statDate 20:55:00') AS window_time
      FROM dwd_user_behavior_detail
      WHERE DATE(event_time) = '$statDate'
      GROUP BY category_id
    """
    val uvSql = s"""
      SELECT
        category_id,
        MAX(category_name) AS category_name,
        COUNT(DISTINCT CASE WHEN action_type = 'pv' THEN user_id END) AS uv_count,
        TIMESTAMP('$statDate 20:55:00') AS window_time
      FROM dwd_user_behavior_detail
      WHERE DATE(event_time) = '$statDate'
      GROUP BY category_id
    """
    val pvDf = spark.read.jdbc(url, s"($pvSql) AS t", properties)
    val uvDf = spark.read.jdbc(url, s"($uvSql) AS t", properties)
    OfflineJobJdbc.deleteByDate("real_time_category_pv", "window_time", s"$statDate 20:55:00")
    OfflineJobJdbc.deleteByDate("real_time_category_uv", "window_time", s"$statDate 20:55:00")
    OfflineJobJdbc.append(pvDf, "real_time_category_pv")
    OfflineJobJdbc.append(uvDf, "real_time_category_uv")
  }

  private def backfillConversionFunnel(statDate: String): Unit = {
    val sql = s"""
      SELECT
        step_name,
        step_order,
        user_count,
        ROUND(COALESCE(user_count * 100.0 / NULLIF(first_step_users, 0), 0), 2) AS conversion_rate,
        TIMESTAMP('$statDate 20:55:00') AS window_time
      FROM (
        SELECT
          action_type,
          CASE
            WHEN action_type = 'pv' THEN '浏览商品'
            WHEN action_type = 'click' THEN '点击商品'
            WHEN action_type = 'add_cart' THEN '加入购物车'
            WHEN action_type = 'purchase' THEN '提交订单'
          END AS step_name,
          CASE
            WHEN action_type = 'pv' THEN 1
            WHEN action_type = 'click' THEN 2
            WHEN action_type = 'add_cart' THEN 3
            WHEN action_type = 'purchase' THEN 4
          END AS step_order,
          COUNT(DISTINCT user_id) AS user_count,
          MAX(CASE WHEN action_type = 'pv' THEN COUNT(DISTINCT user_id) END) OVER () AS first_step_users
        FROM dwd_user_behavior_detail
        WHERE DATE(event_time) = '$statDate'
          AND action_type IN ('pv', 'click', 'add_cart', 'purchase')
        GROUP BY action_type
      ) t
      ORDER BY step_order
    """
    val df = spark.read.jdbc(url, s"($sql) AS t", properties)
    OfflineJobJdbc.deleteByDate("real_time_conversion_funnel", "window_time", s"$statDate 20:55:00")
    OfflineJobJdbc.append(df, "real_time_conversion_funnel")
  }

  private def backfillUserActivity(statDate: String): Unit = {
    val sql = s"""
      SELECT
        COUNT(DISTINCT user_id) AS active_users,
        COUNT(DISTINCT CASE WHEN is_new_user = 1 THEN user_id END) AS new_users,
        COUNT(DISTINCT CASE WHEN is_new_user = 0 THEN user_id END) AS returning_users,
        TIMESTAMP('$statDate 20:55:00') AS window_time
      FROM dwd_user_behavior_detail
      WHERE DATE(event_time) = '$statDate'
    """
    val df = spark.read.jdbc(url, s"($sql) AS t", properties)
    OfflineJobJdbc.deleteByDate("real_time_user_activity", "window_time", s"$statDate 20:55:00")
    OfflineJobJdbc.append(df, "real_time_user_activity")
  }
}
