package com.edap.offline.jobs

import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions._

/**
 * RFM分层分析任务。
 *
 * 输入:
 * - real_time_hot_products: 当前项目可用的商品销售窗口结果。
 *
 * 输出:
 * - ads_rfm_user_segment: RFM分层结果表。
 *
 * 当前口径:
  * - 当前基于订单明细按 user_id 计算最近消费、消费频率和消费金额。
  */
class RFMSegmentJob(spark: SparkSession) {

  import spark.implicits._

  private val url = OfflineJobJdbc.url
  private val properties = OfflineJobJdbc.properties

  def run(statDate: String): Unit = {
    println(s"Running RFMSegmentJob for: $statDate")

    val sql = s"""
      SELECT
        user_id,
        DATEDIFF('$statDate', MAX(DATE(event_time))) AS recency_days,
        COUNT(DISTINCT order_id) AS frequency_count,
        SUM(amount) AS monetary_amount
      FROM dwd_order_detail
      WHERE DATE(event_time) <= '$statDate'
        AND COALESCE(refund_status, 'none') <> 'full_refund'
      GROUP BY user_id
    """

    val sourceDF = spark.read.jdbc(url, s"($sql) AS t", properties)

    if (sourceDF.isEmpty) {
      println(s"No product sales data found before: $statDate")
      return
    }

    // R/F/M评分:
    // - R越高表示越近期仍有销售。
    // - F越高表示累计销量越高。
    // - M越高表示累计销售额越高。
    val scoredDF = sourceDF
      .withColumn("r_score",
        when($"recency_days" <= 1, 5)
          .when($"recency_days" <= 3, 4)
          .when($"recency_days" <= 7, 3)
          .when($"recency_days" <= 14, 2)
          .otherwise(1).cast("string")
      )
      .withColumn("f_score",
        when($"frequency_count" >= 100, 5)
          .when($"frequency_count" >= 50, 4)
          .when($"frequency_count" >= 20, 3)
          .when($"frequency_count" >= 10, 2)
          .otherwise(1).cast("string")
      )
      .withColumn("m_score",
        when($"monetary_amount" >= 100000, 5)
          .when($"monetary_amount" >= 50000, 4)
          .when($"monetary_amount" >= 20000, 3)
          .when($"monetary_amount" >= 10000, 2)
          .otherwise(1).cast("string")
      )
      .withColumn("rfm_score", concat($"r_score", $"f_score", $"m_score"))
      .withColumn("segment_name",
        when($"r_score" >= "4" && $"f_score" >= "4" && $"m_score" >= "4", "高价值商品")
          .when($"f_score" >= "4", "高频销售商品")
          .when($"m_score" >= "4", "高销售额商品")
          .when($"r_score" >= "4" && $"f_score" <= "2", "新品潜力商品")
          .when($"r_score" <= "2", "流失风险商品")
          .otherwise("普通商品")
      )
      .withColumn("segment_value",
        when($"r_score" >= "4" && $"f_score" >= "4" && $"m_score" >= "4", "高")
          .when($"r_score" >= "3" && $"f_score" >= "3" && $"m_score" >= "3", "中")
          .otherwise("低")
      )
      .withColumn("stat_date", lit(statDate))
      .select(
        $"stat_date",
        $"user_id",
        $"recency_days".cast("int"),
        $"frequency_count".cast("int"),
        $"monetary_amount",
        $"r_score",
        $"f_score",
        $"m_score",
        $"rfm_score",
        $"segment_name",
        $"segment_value"
      )

    // 写入策略:
    // - 先删除当前statDate的旧分层结果。
    // - 再追加新结果，保证重复运行不会产生重复行。
    OfflineJobJdbc.deleteByDate("ads_rfm_user_segment", "stat_date", statDate)
    OfflineJobJdbc.append(scoredDF, "ads_rfm_user_segment")
    println(s"RFMSegmentJob completed for: $statDate")
  }
}
