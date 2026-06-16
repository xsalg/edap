package com.edap.offline.jobs

import org.apache.spark.sql.SparkSession

/**
 * 每日经营日报任务。
 *
 * 输入:
 * - real_time_category_pv: 实时品类PV结果。
 * - real_time_category_uv: 实时品类UV结果。
 * - real_time_hot_products: 实时热销商品结果。
 *
 * 输出:
 * - ads_daily_user_behavior: 每日用户行为报表。
 * - ads_daily_product_sales: 每日商品销售报表。
 *
 * 当前限制:
 * - 由于当前项目暂未落地原始用户行为明细表，跳出率、平均停留时长、平均访问页数先保留字段并置0。
 * - 后续接入 session_id、duration_seconds、page_url 明细后，再在本Job中补充真实计算。
 */
class DailyReportJob(spark: SparkSession) {

  private val url = OfflineJobJdbc.url
  private val properties = OfflineJobJdbc.properties

  def run(statDate: String): Unit = {
    println(s"Running DailyReportJob for: $statDate")
    processUserBehavior(statDate)
    processProductSales(statDate)
    println(s"DailyReportJob completed for: $statDate")
  }

  private def processUserBehavior(statDate: String): Unit = {
    val sql = s"""
      SELECT
        stat_date,
        SUM(session_pv) AS total_pv,
        COUNT(DISTINCT uv_user_id) AS total_uv,
        ROUND(
          COALESCE(
            SUM(CASE WHEN session_pages <= 2 THEN 1 ELSE 0 END) * 100.0 /
            NULLIF(COUNT(*), 0),
            0
          ),
          2
        ) AS bounce_rate,
        ROUND(COALESCE(AVG(session_duration), 0), 0) AS avg_duration_seconds,
        ROUND(COALESCE(AVG(session_pages), 0), 2) AS avg_pages_per_visit
      FROM (
        SELECT
          DATE(event_time) AS stat_date,
          session_id,
          MAX(user_id) AS uv_user_id,
          SUM(CASE WHEN action_type = 'pv' THEN 1 ELSE 0 END) AS session_pv,
          SUM(CASE WHEN action_type IN ('pv', 'click', 'add_cart', 'purchase', 'collect') THEN 1 ELSE 0 END) AS session_pages,
          SUM(duration_seconds) AS session_duration
        FROM dwd_user_behavior_detail
        WHERE DATE(event_time) = '$statDate'
        GROUP BY DATE(event_time), session_id
      ) detail
      GROUP BY stat_date
    """

    val df = spark.read.jdbc(url, s"($sql) AS t", properties)
    OfflineJobJdbc.deleteByDate("ads_daily_user_behavior", "stat_date", statDate)
    OfflineJobJdbc.append(df, "ads_daily_user_behavior")
    println(s"User behavior report written for: $statDate")
  }

  private def processProductSales(statDate: String): Unit = {
    val sql = s"""
      SELECT
        DATE(event_time) AS stat_date,
        product_id,
        COALESCE(MAX(product_name), CONCAT('Product_', product_id)) AS product_name,
        MAX(category_id) AS category_id,
        COALESCE(MAX(category_name), 'Unknown') AS category_name,
        SUM(quantity) AS sales_count,
        SUM(amount) AS sales_amount,
        SUM(CASE WHEN refund_amount > 0 THEN 1 ELSE 0 END) AS refund_count,
        ROUND(
          COALESCE(
            SUM(CASE WHEN refund_amount > 0 THEN 1 ELSE 0 END) * 100.0 /
            NULLIF(COUNT(*), 0),
            0
          ),
          2
        ) AS refund_rate
      FROM dwd_order_detail
      WHERE DATE(event_time) = '$statDate'
      GROUP BY DATE(event_time), product_id
    """

    val df = spark.read.jdbc(url, s"($sql) AS t", properties)
    OfflineJobJdbc.deleteByDate("ads_daily_product_sales", "stat_date", statDate)
    OfflineJobJdbc.append(df, "ads_daily_product_sales")
    println(s"Product sales report written for: $statDate")
  }
}
