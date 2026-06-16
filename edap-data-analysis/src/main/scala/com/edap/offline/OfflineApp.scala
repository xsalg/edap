package com.edap.offline

import com.edap.AppConfig
import com.edap.offline.jobs.{AnalysisAdsJob, DailyReportJob, ForecastJob, RFMSegmentJob, RealtimeBackfillJob, RetentionJob}
import org.apache.spark.sql.SparkSession

/**
 * Spark SQL 历史分析入口。
 *
 * 当前执行的历史任务:
 * - DailyReportJob: 用户行为日报、商品销售日报。
 * - RetentionJob: 用户留存分析。
 * - RFMSegmentJob: RFM分层分析。
 * - ForecastJob: 销售预测。
 *
 * 日期参数:
 * - 不传参数: 分析当天。
 * - 传1个参数: 分析指定日期，例如 2026-05-14。
 * - 传2个参数: 分析日期范围，例如 2026-05-10 2026-05-14。
 *
 * 写入策略:
 * - 每个Job只删除当前统计日期相关结果，再追加新结果，避免重复运行造成重复数据。
 */
object OfflineApp {

  def main(args: Array[String]): Unit = {
    val spark = SparkSession.builder()
      .appName("EDAP-Offline-Processing")
      .master(AppConfig.Spark.master)
      .config("spark.sql.session.timeZone", "Asia/Shanghai")
      .getOrCreate()

    spark.sparkContext.setLogLevel("WARN")

    // 如需分析指定日期或时间段，修改 IDEA 运行配置里的 Program arguments。
    // 示例：
    //   2026-05-14
    //   2026-05-10 2026-05-14
    val statDates = OfflineDateUtils.resolveDates(args, java.time.LocalDate.now())

    statDates.foreach { statDate =>
      println(s"Starting offline processing for date: $statDate")

      new DailyReportJob(spark).run(statDate)
      new RetentionJob(spark).run(statDate)
      new RFMSegmentJob(spark).run(statDate)
      new AnalysisAdsJob(spark).run(statDate)
      new ForecastJob(spark).run(statDate)
      new RealtimeBackfillJob(spark).run(statDate)

      println(s"Offline processing completed for: $statDate")
    }
    spark.stop()
  }
}
