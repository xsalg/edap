package com.edap.offline

import java.time.LocalDate

/**
 * 离线分析日期解析工具。
 *
 * 用途:
 * - OfflineApp 只负责执行任务，具体分析哪一天由本工具根据程序实参解析。
 * - 支持默认日期、指定单日、指定日期范围三种运行方式。
 *
 * 注意:
 * - 日期格式必须是 yyyy-MM-dd。
 * - 日期范围包含开始日期和结束日期。
 */
object OfflineDateUtils {

  /*
   * 如需修改离线分析日期，在 IDEA 的运行配置中修改 Program arguments。
   *
   * 支持三种写法：
   * 1. 不填参数：
   *    OfflineApp 默认分析今天。
   *    YesterdayOfflineApp 默认分析昨天。
   *
   * 2. 分析指定单日：
   *    2026-05-14
   *
   * 3. 分析指定时间段：
   *    2026-05-10 2026-05-14
   *    会从开始日期到结束日期逐天执行，包含开始和结束日期。
   *
   * 一般不需要为了分析日期修改 application.conf。
   * application.conf 只负责 Spark、Kafka、MySQL 等连接配置。
   */
  def resolveDates(args: Array[String], defaultDate: LocalDate): Seq[String] = {
    args.length match {
      case 0 =>
        Seq(defaultDate.toString)
      case 1 =>
        Seq(LocalDate.parse(args(0)).toString)
      case _ =>
        val start = LocalDate.parse(args(0))
        val end = LocalDate.parse(args(1))
        if (end.isBefore(start)) {
          throw new IllegalArgumentException(s"End date $end must not be before start date $start")
        }

        Iterator.iterate(start)(_.plusDays(1))
          .takeWhile(!_.isAfter(end))
          .map(_.toString)
          .toSeq
    }
  }
}
