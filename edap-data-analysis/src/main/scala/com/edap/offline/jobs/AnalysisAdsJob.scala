package com.edap.offline.jobs

import org.apache.spark.sql.expressions.Window
import org.apache.spark.sql.functions._
import org.apache.spark.sql.{DataFrame, SparkSession}

/**
 * Business-analysis ADS job.
 *
 * This job upgrades the previous manual SQL backfill into the normal offline
 * pipeline. It writes the ADS tables used by /api/v1/analysis and the Vue
 * "Business Analysis" dashboard.
 */
class AnalysisAdsJob(spark: SparkSession) {

  private val url = OfflineJobJdbc.url
  private val properties = OfflineJobJdbc.properties

  def run(statDate: String): Unit = {
    println(s"Running AnalysisAdsJob for: $statDate")
    processBusinessOverview(statDate)
    processCategoryAnalysis(statDate)
    processChannelAnalysis(statDate)
    processConversionFunnel(statDate)
    processRepurchase(statDate)
    processUserSegmentSummary(statDate)
    processDataQuality(statDate)
    processABTest(statDate)
    println(s"AnalysisAdsJob completed for: $statDate")
  }

  private def readSql(sql: String, alias: String): DataFrame = {
    spark.read.jdbc(url, s"($sql) AS $alias", properties)
  }

  private def replaceByDate(df: DataFrame, tableName: String, statDate: String): Unit = {
    OfflineJobJdbc.deleteByDate(tableName, "stat_date", statDate)
    OfflineJobJdbc.append(df, tableName)
  }

  private def validStatusExpr(alias: String = ""): String = {
    val prefix = if (alias.nonEmpty) s"$alias." else ""
    s"LOWER(COALESCE(${prefix}order_status, ${prefix}status, 'paid')) IN ('paid', 'completed', 'refunded')"
  }

  private def processBusinessOverview(statDate: String): Unit = {
    val sql =
      s"""
        SELECT
          DATE('$statDate') AS stat_date,
          COALESCE((SELECT SUM(COALESCE(amount, 0)) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) AS gmv,
          COALESCE((SELECT SUM(COALESCE(amount, 0) - COALESCE(refund_amount, 0)) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) AS net_gmv,
          COALESCE((SELECT SUM(COALESCE(gross_amount, amount, 0)) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) AS gross_gmv,
          COALESCE((SELECT COUNT(DISTINCT order_id) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) AS order_count,
          COALESCE((SELECT COUNT(DISTINCT user_id) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) AS pay_user_count,
          COALESCE((SELECT COUNT(DISTINCT user_id) FROM dwd_user_behavior_detail WHERE DATE(event_time) = '$statDate'), 0) AS active_user_count,
          COALESCE((SELECT COUNT(DISTINCT CASE WHEN is_new_user = 1 THEN user_id END) FROM dwd_user_behavior_detail WHERE DATE(event_time) = '$statDate'), 0) AS new_user_count,
          ROUND(
            COALESCE((SELECT SUM(COALESCE(amount, 0)) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) /
            NULLIF((SELECT COUNT(DISTINCT order_id) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0),
            2
          ) AS avg_order_value,
          ROUND(
            COALESCE((SELECT SUM(COALESCE(amount, 0)) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) /
            NULLIF((SELECT COUNT(DISTINCT user_id) FROM dwd_user_behavior_detail WHERE DATE(event_time) = '$statDate'), 0),
            2
          ) AS arpu,
          ROUND(
            COALESCE((SELECT SUM(COALESCE(amount, 0)) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) /
            NULLIF((SELECT COUNT(DISTINCT user_id) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0),
            2
          ) AS arppu,
          ROUND(
            COALESCE((SELECT COUNT(DISTINCT user_id) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) /
            NULLIF((SELECT COUNT(DISTINCT user_id) FROM dwd_user_behavior_detail WHERE DATE(event_time) = '$statDate'), 0),
            4
          ) AS pay_conversion_rate,
          COALESCE((SELECT SUM(COALESCE(refund_amount, 0)) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0) AS refund_amount,
          COALESCE((
            SELECT COUNT(DISTINCT CASE
              WHEN COALESCE(refund_amount, 0) > 0 OR LOWER(COALESCE(refund_status, order_status, status, '')) = 'refunded' THEN order_id
            END)
            FROM dwd_order_detail
            WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}
          ), 0) AS refund_order_count,
          ROUND(
            COALESCE((
              SELECT COUNT(DISTINCT CASE
                WHEN COALESCE(refund_amount, 0) > 0 OR LOWER(COALESCE(refund_status, order_status, status, '')) = 'refunded' THEN order_id
              END)
              FROM dwd_order_detail
              WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}
            ), 0) /
            NULLIF((SELECT COUNT(DISTINCT order_id) FROM dwd_order_detail WHERE DATE(event_time) = '$statDate' AND ${validStatusExpr()}), 0),
            4
          ) AS refund_rate
      """

    replaceByDate(readSql(sql, "business_overview"), "ads_business_overview", statDate)
  }

  private def processCategoryAnalysis(statDate: String): Unit = {
    val sql =
      s"""
        SELECT
          o.stat_date,
          o.category_id,
          o.category_name,
          COALESCE(b.pv_count, 0) AS pv_count,
          COALESCE(b.uv_count, 0) AS uv_count,
          COALESCE(b.active_user_count, 0) AS active_user_count,
          o.order_count,
          o.pay_user_count,
          o.sales_count,
          o.sales_amount,
          o.refund_amount,
          o.refund_order_count,
          ROUND(o.refund_order_count / NULLIF(o.order_count, 0), 4) AS refund_rate,
          ROUND(o.pay_user_count / NULLIF(b.active_user_count, 0), 4) AS conversion_rate,
          ROUND(o.sales_amount / NULLIF(SUM(o.sales_amount) OVER (), 0), 4) AS sales_share
        FROM (
          SELECT
            DATE(event_time) AS stat_date,
            COALESCE(category_id, -1) AS category_id,
            COALESCE(category_name, '未知品类') AS category_name,
            COUNT(DISTINCT order_id) AS order_count,
            COUNT(DISTINCT user_id) AS pay_user_count,
            SUM(COALESCE(quantity, 1)) AS sales_count,
            SUM(COALESCE(amount, 0)) AS sales_amount,
            SUM(COALESCE(refund_amount, 0)) AS refund_amount,
            COUNT(DISTINCT CASE
              WHEN COALESCE(refund_amount, 0) > 0 OR LOWER(COALESCE(refund_status, order_status, status, '')) = 'refunded' THEN order_id
            END) AS refund_order_count
          FROM dwd_order_detail
          WHERE DATE(event_time) = '$statDate'
            AND ${validStatusExpr()}
          GROUP BY DATE(event_time), COALESCE(category_id, -1), COALESCE(category_name, '未知品类')
        ) o
        LEFT JOIN (
          SELECT
            DATE(event_time) AS stat_date,
            COALESCE(category_id, -1) AS category_id,
            SUM(CASE WHEN LOWER(action_type) IN ('pv', 'view', 'browse') THEN 1 ELSE 0 END) AS pv_count,
            COUNT(DISTINCT user_id) AS uv_count,
            COUNT(DISTINCT user_id) AS active_user_count
          FROM dwd_user_behavior_detail
          WHERE DATE(event_time) = '$statDate'
          GROUP BY DATE(event_time), COALESCE(category_id, -1)
        ) b
          ON o.stat_date = b.stat_date
         AND o.category_id = b.category_id
      """

    replaceByDate(readSql(sql, "category_analysis"), "ads_category_analysis", statDate)
  }

  private def processChannelAnalysis(statDate: String): Unit = {
    val sql =
      s"""
        SELECT
          b.stat_date,
          b.source_channel,
          b.device_type,
          b.pv_count,
          b.uv_count,
          b.active_user_count,
          b.new_user_count,
          COALESCE(o.order_count, 0) AS order_count,
          COALESCE(o.pay_user_count, 0) AS pay_user_count,
          COALESCE(o.sales_amount, 0) AS sales_amount,
          ROUND(COALESCE(o.sales_amount, 0) / NULLIF(o.order_count, 0), 2) AS avg_order_value,
          ROUND(COALESCE(o.pay_user_count, 0) / NULLIF(b.active_user_count, 0), 4) AS pay_conversion_rate,
          ROUND(COALESCE(o.refund_order_count, 0) / NULLIF(o.order_count, 0), 4) AS refund_rate
        FROM (
          SELECT
            DATE(event_time) AS stat_date,
            COALESCE(source_channel, 'unknown') AS source_channel,
            COALESCE(device_type, 'unknown') AS device_type,
            SUM(CASE WHEN LOWER(action_type) IN ('pv', 'view', 'browse') THEN 1 ELSE 0 END) AS pv_count,
            COUNT(DISTINCT user_id) AS uv_count,
            COUNT(DISTINCT user_id) AS active_user_count,
            COUNT(DISTINCT CASE WHEN is_new_user = 1 THEN user_id END) AS new_user_count
          FROM dwd_user_behavior_detail
          WHERE DATE(event_time) = '$statDate'
          GROUP BY DATE(event_time), COALESCE(source_channel, 'unknown'), COALESCE(device_type, 'unknown')
        ) b
        LEFT JOIN (
          SELECT
            c.stat_date,
            c.source_channel,
            c.device_type,
            COUNT(DISTINCT o.order_id) AS order_count,
            COUNT(DISTINCT o.user_id) AS pay_user_count,
            SUM(COALESCE(o.amount, 0)) AS sales_amount,
            COUNT(DISTINCT CASE
              WHEN COALESCE(o.refund_amount, 0) > 0 OR LOWER(COALESCE(o.refund_status, o.order_status, o.status, '')) = 'refunded' THEN o.order_id
            END) AS refund_order_count
          FROM (
            SELECT stat_date, user_id, source_channel, device_type
            FROM (
              SELECT
                DATE(event_time) AS stat_date,
                user_id,
                COALESCE(source_channel, 'unknown') AS source_channel,
                COALESCE(device_type, 'unknown') AS device_type,
                ROW_NUMBER() OVER (PARTITION BY DATE(event_time), user_id ORDER BY event_time) AS rn
              FROM dwd_user_behavior_detail
              WHERE DATE(event_time) = '$statDate'
            ) first_channel
            WHERE rn = 1
          ) c
          JOIN dwd_order_detail o
            ON c.user_id = o.user_id
           AND c.stat_date = DATE(o.event_time)
          WHERE ${validStatusExpr("o")}
          GROUP BY c.stat_date, c.source_channel, c.device_type
        ) o
          ON b.stat_date = o.stat_date
         AND b.source_channel = o.source_channel
         AND b.device_type = o.device_type
      """

    replaceByDate(readSql(sql, "channel_analysis"), "ads_channel_analysis", statDate)
  }

  private def processConversionFunnel(statDate: String): Unit = {
    import spark.implicits._

    val sql =
      s"""
        SELECT DATE('$statDate') AS stat_date, 1 AS step_order, '浏览' AS step_name,
               COUNT(DISTINCT user_id) AS user_count
        FROM dwd_user_behavior_detail
        WHERE DATE(event_time) = '$statDate'
          AND LOWER(action_type) IN ('pv', 'view', 'browse')
        UNION ALL
        SELECT DATE('$statDate'), 2, '点击', COUNT(DISTINCT user_id)
        FROM dwd_user_behavior_detail
        WHERE DATE(event_time) = '$statDate'
          AND LOWER(action_type) = 'click'
        UNION ALL
        SELECT DATE('$statDate'), 3, '加购', COUNT(DISTINCT user_id)
        FROM dwd_user_behavior_detail
        WHERE DATE(event_time) = '$statDate'
          AND LOWER(action_type) IN ('add_cart', 'cart', 'add-to-cart')
        UNION ALL
        SELECT DATE('$statDate'), 4, '下单', COUNT(DISTINCT user_id)
        FROM dwd_order_detail
        WHERE DATE(event_time) = '$statDate'
          AND LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded', 'unpaid')
        UNION ALL
        SELECT DATE('$statDate'), 5, '支付', COUNT(DISTINCT user_id)
        FROM dwd_order_detail
        WHERE DATE(event_time) = '$statDate'
          AND ${validStatusExpr()}
      """

    val rawDF = readSql(sql, "funnel_steps")
      .withColumn("dimension_type", lit("overall"))
      .withColumn("dimension_value", lit("all"))
      .withColumn("raw_user_count", col("user_count").cast("long"))
      .withColumn("user_count", col("user_count").cast("long"))

    val window = Window.partitionBy($"stat_date", $"dimension_type", $"dimension_value").orderBy($"step_order")
    val fullWindow = window.rowsBetween(Window.unboundedPreceding, Window.unboundedFollowing)
    val resultDF = rawDF
      .withColumn("previous_step_users", coalesce(lag($"user_count", 1).over(window), lit(0L)))
      .withColumn("first_step_users", first($"user_count").over(fullWindow))
      .withColumn("step_conversion_rate",
        when($"previous_step_users" === 0L, lit(1.0))
          .otherwise(round($"user_count" / $"previous_step_users", 4))
      )
      .withColumn("overall_conversion_rate", round($"user_count" / $"first_step_users", 4))
      .withColumn("lost_users", greatest($"previous_step_users" - $"user_count", lit(0L)))
      .withColumn("lost_rate",
        when($"previous_step_users" === 0L, lit(0.0))
          .otherwise(round($"lost_users" / $"previous_step_users", 4))
      )
      .select(
        $"stat_date",
        $"dimension_type",
        $"dimension_value",
        $"step_name",
        $"step_order",
        $"raw_user_count",
        $"user_count",
        $"previous_step_users",
        $"step_conversion_rate",
        $"overall_conversion_rate",
        $"lost_users",
        $"lost_rate"
      )

    replaceByDate(resultDF, "ads_conversion_funnel_analysis", statDate)
  }

  private def processRepurchase(statDate: String): Unit = {
    val sql =
      s"""
        SELECT
          DATE('$statDate') AS stat_date,
          30 AS window_days,
          'overall' AS dimension_type,
          'all' AS dimension_value,
          COUNT(*) AS buyer_count,
          SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) AS repurchase_user_count,
          ROUND(SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 4) AS repurchase_rate,
          ROUND(AVG(order_count), 2) AS avg_purchase_times,
          ROUND(AVG(avg_cycle_days), 2) AS avg_repurchase_cycle_days,
          SUM(sales_amount) AS sales_amount
        FROM (
          SELECT
            user_id,
            COUNT(DISTINCT order_id) AS order_count,
            SUM(COALESCE(amount, 0)) AS sales_amount,
            AVG(CASE
              WHEN previous_order_date IS NOT NULL THEN DATEDIFF(order_date, previous_order_date)
            END) AS avg_cycle_days
          FROM (
            SELECT
              user_id,
              order_id,
              DATE(event_time) AS order_date,
              amount,
              LAG(DATE(event_time)) OVER (PARTITION BY user_id ORDER BY event_time) AS previous_order_date
            FROM dwd_order_detail
            WHERE DATE(event_time) BETWEEN DATE_SUB('$statDate', INTERVAL 30 DAY) AND '$statDate'
              AND ${validStatusExpr()}
          ) valid_orders
          GROUP BY user_id
        ) user_stats
      """

    replaceByDate(readSql(sql, "repurchase_summary"), "ads_repurchase_summary", statDate)
  }

  private def processUserSegmentSummary(statDate: String): Unit = {
    val sql =
      s"""
        SELECT
          b.stat_date,
          b.segment_name,
          b.segment_value,
          b.user_count,
          ROUND(b.user_count / NULLIF(t.total_users, 0), 4) AS user_share,
          COALESCE(s.sales_amount, 0) AS sales_amount,
          ROUND(COALESCE(s.sales_amount, 0) / NULLIF(st.total_sales_amount, 0), 4) AS sales_share,
          ROUND(COALESCE(s.sales_amount, 0) / NULLIF(s.order_count, 0), 2) AS avg_order_value,
          ROUND(COALESCE(s.repurchase_user_count, 0) / NULLIF(s.pay_user_count, 0), 4) AS repurchase_rate,
          CASE
            WHEN b.segment_name LIKE '%高价值%' THEN '提供会员权益、专属优惠和新品优先推荐'
            WHEN b.segment_name LIKE '%潜力%' THEN '通过个性化推荐和满减券推动复购'
            WHEN b.segment_name LIKE '%召回%' OR b.segment_name LIKE '%沉睡%' OR b.segment_name LIKE '%流失%' THEN '使用限时优惠券和短信召回'
            ELSE '保持常规触达，观察后续行为变化'
          END AS operation_suggestion
        FROM (
          SELECT
            stat_date,
            COALESCE(segment_name, '未分群') AS segment_name,
            MAX(COALESCE(segment_value, 'unknown')) AS segment_value,
            COUNT(DISTINCT user_id) AS user_count
          FROM ads_rfm_user_segment
          WHERE stat_date = '$statDate'
          GROUP BY stat_date, COALESCE(segment_name, '未分群')
        ) b
        LEFT JOIN (
          SELECT
            r.stat_date,
            COALESCE(r.segment_name, '未分群') AS segment_name,
            SUM(COALESCE(o.amount, 0)) AS sales_amount,
            COUNT(DISTINCT o.order_id) AS order_count,
            COUNT(DISTINCT o.user_id) AS pay_user_count,
            COUNT(DISTINCT CASE WHEN uo.order_count >= 2 THEN r.user_id END) AS repurchase_user_count
          FROM ads_rfm_user_segment r
          LEFT JOIN dwd_order_detail o
            ON r.user_id = o.user_id
           AND r.stat_date = DATE(o.event_time)
           AND ${validStatusExpr("o")}
          LEFT JOIN (
            SELECT DATE(event_time) AS stat_date, user_id, COUNT(DISTINCT order_id) AS order_count
            FROM dwd_order_detail
            WHERE DATE(event_time) = '$statDate'
              AND ${validStatusExpr()}
            GROUP BY DATE(event_time), user_id
          ) uo
            ON r.stat_date = uo.stat_date
           AND r.user_id = uo.user_id
          WHERE r.stat_date = '$statDate'
          GROUP BY r.stat_date, COALESCE(r.segment_name, '未分群')
        ) s
          ON b.stat_date = s.stat_date
         AND b.segment_name = s.segment_name
        LEFT JOIN (
          SELECT stat_date, COUNT(DISTINCT user_id) AS total_users
          FROM ads_rfm_user_segment
          WHERE stat_date = '$statDate'
          GROUP BY stat_date
        ) t
          ON b.stat_date = t.stat_date
        LEFT JOIN (
          SELECT DATE(event_time) AS stat_date, SUM(COALESCE(amount, 0)) AS total_sales_amount
          FROM dwd_order_detail
          WHERE DATE(event_time) = '$statDate'
            AND ${validStatusExpr()}
          GROUP BY DATE(event_time)
        ) st
          ON b.stat_date = st.stat_date
      """

    replaceByDate(readSql(sql, "user_segment_summary"), "ads_user_segment_summary", statDate)
  }

  private def processDataQuality(statDate: String): Unit = {
    val sql =
      s"""
        SELECT
          stat_date,
          table_name,
          rule_code,
          rule_name,
          total_count,
          abnormal_count,
          ROUND(abnormal_count / NULLIF(total_count, 0), 4) AS abnormal_rate,
          severity,
          sample_ids,
          process_strategy
        FROM (
          SELECT DATE('$statDate') AS stat_date, 'dwd_user_behavior_detail' AS table_name,
                 'SESSION_ID_NULL' AS rule_code, '会话ID为空' AS rule_name,
                 COUNT(*) AS total_count,
                 SUM(CASE WHEN session_id IS NULL OR session_id = '' THEN 1 ELSE 0 END) AS abnormal_count,
                 'warning' AS severity, NULL AS sample_ids,
                 '影响跳出率和访问路径分析，需要补齐或剔除' AS process_strategy
          FROM dwd_user_behavior_detail
          WHERE DATE(event_time) = '$statDate'
          UNION ALL
          SELECT DATE('$statDate'), 'dwd_user_behavior_detail',
                 'ACTION_TYPE_INVALID', '行为类型不合法',
                 COUNT(*),
                 SUM(CASE WHEN LOWER(action_type) NOT IN ('pv', 'view', 'browse', 'click', 'add_cart', 'cart', 'add-to-cart', 'purchase', 'collect', 'fav', 'search') THEN 1 ELSE 0 END),
                 'warning', NULL,
                 '统一 action_type 枚举映射后再进入分析'
          FROM dwd_user_behavior_detail
          WHERE DATE(event_time) = '$statDate'
          UNION ALL
          SELECT DATE('$statDate'), 'dwd_order_detail',
                 'ORDER_ID_DUPLICATE', '订单ID重复',
                 COUNT(*),
                 COUNT(*) - COUNT(DISTINCT order_id),
                 'error', NULL,
                 '按 order_id 去重，保留最新事件'
          FROM dwd_order_detail
          WHERE DATE(event_time) = '$statDate'
          UNION ALL
          SELECT DATE('$statDate'), 'dwd_order_detail',
                 'ORDER_AMOUNT_NEGATIVE', '订单金额小于0',
                 COUNT(*),
                 SUM(CASE WHEN amount < 0 THEN 1 ELSE 0 END),
                 'error', NULL,
                 '剔除异常金额并回查订单生成逻辑'
          FROM dwd_order_detail
          WHERE DATE(event_time) = '$statDate'
          UNION ALL
          SELECT DATE('$statDate'), 'dwd_order_detail',
                 'REFUND_AMOUNT_INVALID', '退款金额大于订单金额',
                 COUNT(*),
                 SUM(CASE WHEN COALESCE(refund_amount, 0) > COALESCE(amount, 0) THEN 1 ELSE 0 END),
                 'warning', NULL,
                 '校验退款明细，避免净GMV为负'
          FROM dwd_order_detail
          WHERE DATE(event_time) = '$statDate'
        ) rules
      """

    replaceByDate(readSql(sql, "data_quality_report"), "ads_data_quality_report", statDate)
  }

  private def processABTest(statDate: String): Unit = {
    val sql =
      s"""
        SELECT
          result.experiment_id,
          result.experiment_name,
          result.stat_date,
          result.group_type,
          result.sample_users,
          result.click_users,
          result.order_users,
          result.pay_users,
          result.pay_amount,
          result.click_rate,
          result.order_rate,
          result.pay_rate,
          result.avg_order_value,
          CASE
            WHEN result.group_type = 'treatment' AND result.control_pay_rate > 0
              THEN ROUND((result.pay_rate - result.control_pay_rate) / result.control_pay_rate, 4)
            ELSE 0
          END AS lift_rate,
          CASE
            WHEN result.group_type = 'control' THEN '对照组基准数据'
            WHEN result.control_pay_rate IS NULL OR result.control_pay_rate = 0 THEN '对照组支付转化率为0，暂不能计算提升率'
            WHEN (result.pay_rate - result.control_pay_rate) / result.control_pay_rate > 0.02 THEN '实验组支付转化率高于对照组，建议继续扩大样本验证'
            WHEN (result.pay_rate - result.control_pay_rate) / result.control_pay_rate < -0.02 THEN '实验组支付转化率低于对照组，建议暂停策略并排查原因'
            ELSE '实验组与对照组差异较小，建议延长实验周期或扩大样本'
          END AS conclusion
        FROM (
          SELECT
            metrics.*,
            MAX(CASE WHEN metrics.group_type = 'control' THEN metrics.pay_rate END) OVER () AS control_pay_rate
          FROM (
            SELECT
              'exp_home_recommend_001' AS experiment_id,
              '首页推荐策略模拟实验' AS experiment_name,
              DATE('$statDate') AS stat_date,
              group_stats.group_type,
              group_stats.sample_users,
              group_stats.click_users,
              group_stats.order_users,
              group_stats.pay_users,
              group_stats.pay_amount,
              ROUND(group_stats.click_users / NULLIF(group_stats.sample_users, 0), 4) AS click_rate,
              ROUND(group_stats.order_users / NULLIF(group_stats.sample_users, 0), 4) AS order_rate,
              ROUND(group_stats.pay_users / NULLIF(group_stats.sample_users, 0), 4) AS pay_rate,
              ROUND(group_stats.pay_amount / NULLIF(group_stats.pay_users, 0), 2) AS avg_order_value
            FROM (
              SELECT
                g.group_type,
                COUNT(DISTINCT g.user_id) AS sample_users,
                COUNT(DISTINCT CASE WHEN g.click_flag = 1 THEN g.user_id END) AS click_users,
                COUNT(DISTINCT CASE WHEN COALESCE(o.order_count, 0) > 0 THEN g.user_id END) AS order_users,
                COUNT(DISTINCT CASE WHEN COALESCE(o.order_count, 0) > 0 THEN g.user_id END) AS pay_users,
                SUM(COALESCE(o.pay_amount, 0)) AS pay_amount
              FROM (
                SELECT
                  user_id,
                  CASE WHEN MOD(user_id, 2) = 0 THEN 'control' ELSE 'treatment' END AS group_type,
                  MAX(CASE WHEN LOWER(action_type) = 'click' THEN 1 ELSE 0 END) AS click_flag
                FROM dwd_user_behavior_detail
                WHERE DATE(event_time) = '$statDate'
                GROUP BY user_id, CASE WHEN MOD(user_id, 2) = 0 THEN 'control' ELSE 'treatment' END
              ) g
              LEFT JOIN (
                SELECT user_id, COUNT(DISTINCT order_id) AS order_count, SUM(COALESCE(amount, 0)) AS pay_amount
                FROM dwd_order_detail
                WHERE DATE(event_time) = '$statDate'
                  AND ${validStatusExpr()}
                GROUP BY user_id
              ) o
                ON g.user_id = o.user_id
              GROUP BY g.group_type
            ) group_stats
          ) metrics
        ) result
      """

    replaceByDate(readSql(sql, "ab_test_result"), "ads_ab_test_result", statDate)
  }
}
