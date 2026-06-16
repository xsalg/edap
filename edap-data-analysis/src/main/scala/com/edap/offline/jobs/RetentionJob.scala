package com.edap.offline.jobs

import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions._

/**
 * 用户留存分析任务。
 *
 * 输入:
 * - real_time_user_activity: 实时活跃用户窗口结果。
 *
 * 输出:
 * - ads_user_retention: 用户留存分析表。
 *
 * 当前口径:
 * - 由于当前项目暂未保存用户级活跃明细，当前留存使用每日活跃用户总量近似计算。
 * - cohort_size 使用 statDate 当天活跃用户数。
 * - retained_users 使用目标日期活跃用户数与 cohort_size 的较小值近似。
 *
 * 后续增强:
 * - 接入 DWD 用户行为明细后，应按 user_id 精确计算次日/7日/30日留存。
 */
class RetentionJob(spark: SparkSession) {

  import spark.implicits._

  private val url = OfflineJobJdbc.url
  private val properties = OfflineJobJdbc.properties

  def run(statDate: String): Unit = {
    println(s"Running RetentionJob for: $statDate")
    val baseDate = java.time.LocalDate.parse(statDate)
    val periods = Seq(1, 7, 30)

    val cohortSql = s"""
      SELECT DISTINCT user_id
      FROM dwd_user_behavior_detail
      WHERE DATE(event_time) = '$statDate'
    """
    val cohortDF = spark.read.jdbc(url, s"($cohortSql) AS cohort_users", properties)

    if (cohortDF.isEmpty) {
      println(s"No user behavior detail found for date: $statDate")
      return
    }

    val cohortSize = cohortDF.select(countDistinct($"user_id").as("cnt")).first().getAs[Long]("cnt")
    if (cohortSize == 0L) {
      println(s"Cohort size is zero for date: $statDate")
      return
    }

    val resultRows = periods.map { period =>
      val targetDate = baseDate.plusDays(period.toLong).toString
      val retainedSql = s"""
        SELECT COUNT(DISTINCT c.user_id) AS retained_users
        FROM ($cohortSql) c
        INNER JOIN (
          SELECT DISTINCT user_id
          FROM dwd_user_behavior_detail
          WHERE DATE(event_time) = '$targetDate'
        ) t
          ON c.user_id = t.user_id
      """
      val retainedDF = spark.read.jdbc(url, s"($retainedSql) AS retained", properties)
      val retainedUsers = if (retainedDF.isEmpty) 0L else retainedDF.first().getAs[Long]("retained_users")
      val retentionRate = BigDecimal(retainedUsers.toDouble * 100.0 / cohortSize).setScale(2, BigDecimal.RoundingMode.HALF_UP).toDouble
      (java.sql.Date.valueOf(statDate), java.sql.Date.valueOf(statDate), period, cohortSize, retainedUsers, retentionRate)
    }

    val resultDF = resultRows.toDF("stat_date", "cohort_date", "period_days", "cohort_size", "retained_users", "retention_rate")

    OfflineJobJdbc.deleteRetention(statDate)
    OfflineJobJdbc.append(resultDF, "ads_user_retention")
    println(s"RetentionJob completed for: $statDate")
  }
}
