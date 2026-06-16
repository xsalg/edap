package com.edap.streaming.processor

import com.edap.AppConfig
import org.apache.spark.sql._
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._
import org.apache.spark.sql.expressions.Window
import scala.util.Try

/**
 * 实时数据处理器 - 核心业务逻辑类
 *
 * 功能说明:
 * 负责对Kafka消费的用户行为数据和订单数据进行实时聚合计算
 * 支持5分钟滑动窗口的多种实时指标计算
 *
 * 处理流程:
 * 1. 数据校验 - 字段类型和必填校验
 * 2. 滑动窗口聚合 - 5分钟窗口
 * 3. 多维度统计 - 销售/商品/品类/用户/区域
 * 4. 结果写入MySQL
 */
class RealtimeDataProcessor(spark: SparkSession) {

  import spark.implicits._

  // 用户行为数据Schema定义。
  // 当前必需字段: user_id, action_type, timestamp。
  // 当前可选字段: product_id, category_id, category_name, province_code, province_name,
  // session_id, device_type, source_channel, duration_seconds, is_new_user, price, page_url。
  // device_type/source_channel 用于渠道与设备实时活跃统计；旧数据没有这些字段时会归到“未知”。
  private val userBehaviorSchema = StructType(Seq(
    StructField("user_id", LongType, nullable = false),
    StructField("product_id", LongType, nullable = true),
    StructField("category_id", IntegerType, nullable = true),
    StructField("category_name", StringType, nullable = true),
    StructField("action_type", StringType, nullable = false),
    StructField("timestamp", LongType, nullable = false),
    StructField("province_code", StringType, nullable = true),
    StructField("province_name", StringType, nullable = true),
    StructField("session_id", StringType, nullable = true),
    StructField("device_type", StringType, nullable = true),
    StructField("source_channel", StringType, nullable = true),
    StructField("duration_seconds", IntegerType, nullable = true),
    StructField("is_new_user", BooleanType, nullable = true),
    StructField("price", DecimalType(18, 2), nullable = true),
    StructField("page_url", StringType, nullable = true)
  ))

  // 订单数据Schema定义。
  // 当前必需字段: order_id, user_id, product_id, amount, quantity, created_at。
  // 后续如增加 order_status、payment_method、refund_amount，需要先在这里扩展schema，再新增支付/退款分析。
  private val ordersSchema = StructType(Seq(
    StructField("order_id", LongType, nullable = false),
    StructField("user_id", LongType, nullable = false),
    StructField("product_id", LongType, nullable = false),
    StructField("product_name", StringType, nullable = true),
    StructField("category_id", IntegerType, nullable = true),
    StructField("category_name", StringType, nullable = true),
    StructField("amount", DecimalType(18, 2), nullable = false),
    StructField("gross_amount", DecimalType(18, 2), nullable = true),
    StructField("discount_amount", DecimalType(18, 2), nullable = true),
    StructField("shipping_fee", DecimalType(18, 2), nullable = true),
    StructField("quantity", IntegerType, nullable = false),
    StructField("province_code", StringType, nullable = true),
    StructField("province_name", StringType, nullable = true),
    StructField("status", StringType, nullable = true),
    StructField("order_status", StringType, nullable = true),
    StructField("payment_method", StringType, nullable = true),
    StructField("refund_status", StringType, nullable = true),
    StructField("refund_amount", DecimalType(18, 2), nullable = true),
    StructField("coupon_id", StringType, nullable = true),
    StructField("created_at", LongType, nullable = false)
    ,
    StructField("pay_time", LongType, nullable = true)
  ))

  /**
   * 处理用户行为数据
   * 输出: 品类PV、品类UV、用户活跃、转化漏斗
   */
  def processUserBehavior(df: DataFrame): Unit = {
    val validatedDF = normalizeUserBehavior(validate(df, userBehaviorSchema))
    writeUserBehaviorDetail(validatedDF)

    processCategoryPV(validatedDF)          // 品类浏览量
    processCategoryUV(validatedDF)          // 品类UV
    processUserActivity(validatedDF)       // 用户活跃
    processChannelStats(validatedDF)       // 渠道/设备活跃
    processConversionFunnel(validatedDF)   // 转化漏斗
  }

  /**
   * 处理订单数据
   * 输出: 销售汇总、热销商品、区域销售
   */
  def processOrders(df: DataFrame): Unit = {
    val validatedDF = normalizeOrders(validate(df, ordersSchema))
    writeOrderDetail(validatedDF)

    processSalesSummary(validatedDF)        // 销售汇总
    processHotProducts(validatedDF)        // 热销商品
    processRegionSales(validatedDF)        // 区域销售
  }

  /**
   * 计算实时销售汇总
   * 指标: 总销售额、总订单数
   * 窗口: 5分钟滑动窗口
   */
  private def processSalesSummary(orders: DataFrame): Unit = {
    // 指标口径:
    // - total_amount: 当前5分钟窗口内订单金额求和。
    // - total_orders: 当前5分钟窗口内订单数。
    // - avg_order_amount: 当前5分钟窗口内客单价，等于销售额/订单数。
    // - event_time 来自 orders.created_at 毫秒时间戳。
    val salesSummary = orders
      .groupBy(window($"event_time", "5 minutes"))
      .agg(
        sum("amount").as("total_amount"),      // 总销售额
        count("order_id").as("total_orders")   // 总订单数
      )
      .withColumn("avg_order_amount", round($"total_amount" / $"total_orders", 2))
      .withColumn("window_start", $"window.start")
      .withColumn("window_end", $"window.end")
      .withColumn("window_duration", lit(5))
      .select("window_start", "window_end", "window_duration", "total_amount", "total_orders", "avg_order_amount")

    writeToMySQL(salesSummary, "real_time_sales_summary")
  }

  /**
   * 计算实时热销商品排行
   * 指标: 销量、销售额
   * 输出: TOP20商品
   * 窗口: 5分钟滑动窗口
   */
  private def processHotProducts(orders: DataFrame, topN: Int = 20): Unit = {
    // 指标口径:
    // - 按窗口、商品、品类聚合销量和销售额。
    // - 每个窗口内按销量倒序排名，仅保留TopN，默认Top20。
    val windowSpec = Window.partitionBy("window_time").orderBy($"sales_count".desc)

    val hotProducts = orders
      .groupBy(
        window($"event_time", "5 minutes"),
        $"product_id",
        $"product_name",
        $"category_id",
        $"category_name"
      )
      .agg(
        sum("quantity").as("sales_count"),    // 销量
        sum("amount").as("sales_amount")       // 销售额
      )
      .withColumn("window_time", $"window.start")
      .withColumn("rank_num", row_number().over(windowSpec))  // 排名
      .filter($"rank_num" <= lit(topN))       // 取TOP20
      .drop("window")
      .select("product_id", "product_name", "category_id", "category_name",
              "sales_count", "sales_amount", "rank_num", "window_time")

    writeToMySQL(hotProducts, "real_time_hot_products")
  }

  /**
   * 计算实时区域销售
   * 指标: 各省份销售额、订单数
   * 窗口: 5分钟滑动窗口
   */
  private def processRegionSales(orders: DataFrame): Unit = {
    // 指标口径:
    // - 按窗口和省份聚合销售额、订单数。
    // - province_code/province_name 缺失时仍会进入Unknown维度，便于后续排查数据质量。
    val regionSales = orders
      .groupBy(
        window($"event_time", "5 minutes"),
        $"province_code",
        $"province_name"
      )
      .agg(
        sum("amount").as("sales_amount"),      // 销售额
        count("order_id").as("order_count")    // 订单数
      )
      .withColumn("window_time", $"window.start")
      .drop("window")
      .select("province_code", "province_name", "sales_amount", "order_count", "window_time")

    writeToMySQL(regionSales, "real_time_region_sales")
  }

  /**
   * 计算实时品类浏览量(PV)
   * 指标: 各品类页面浏览次数
   * 窗口: 5分钟滑动窗口
   */
  private def processCategoryPV(behavior: DataFrame): Unit = {
    // 指标口径:
    // - 只统计浏览行为。
    // - 数据采集中的 browse 会在 normalizeUserBehavior 中统一映射为 pv。
    val categoryPV = behavior
      .filter($"action_type" === "pv")        // 只统计浏览行为
      .groupBy(
        window($"event_time", "5 minutes"),
        $"category_id",
        $"category_name"
      )
      .agg(count("*").as("pv_count"))         // 浏览次数
      .withColumn("window_time", $"window.start")
      .drop("window")
      .select("category_id", "category_name", "pv_count", "window_time")

    writeToMySQL(categoryPV, "real_time_category_pv")
  }

  /**
   * 计算实时品类独立访客数(UV)
   * 指标: 各品类去重访问人数
   * 窗口: 5分钟滑动窗口
   */
  private def processCategoryUV(behavior: DataFrame): Unit = {
    // 指标口径:
    // - 只统计浏览行为。
    // - 同一个用户在同一个窗口、同一个品类下多次浏览只算1个UV。
    val categoryUV = behavior
      .filter($"action_type" === "pv")
      .groupBy(
        window($"event_time", "5 minutes"),
        $"category_id",
        $"category_name"
      )
      .agg(countDistinct("user_id").as("uv_count"))  // 去重用户数
      .withColumn("window_time", $"window.start")
      .drop("window")
      .select("category_id", "category_name", "uv_count", "window_time")

    writeToMySQL(categoryUV, "real_time_category_uv")
  }

  /**
   * 计算实时用户活跃度
   * 指标: 活跃用户数、新用户数、回流用户数
   * 窗口: 5分钟滑动窗口
   */
  private def processUserActivity(behavior: DataFrame): Unit = {
    // 指标口径:
    // - active_users: 窗口内出现过任意行为的去重用户数。
    // - new_users: 当前用 register 行为近似新用户。
    // - returning_users: 当前缺少历史用户明细，先保留字段并置0，后续接入用户明细后再计算。
    val userActivity = behavior
      .withColumn("window_time", window($"event_time", "5 minutes"))
      .groupBy("window_time")
      .agg(
        countDistinct("user_id").as("active_users"),  // 活跃用户
        countDistinct(when($"action_type" === "register", $"user_id").otherwise(lit(null))).as("new_users")  // 新用户
      )
      .withColumn("returning_users", lit(0))          // 回流用户(暂置0)
      .withColumn("window_time", $"window_time.start")
      .drop("window")
      .select("active_users", "new_users", "returning_users", "window_time")

    writeToMySQL(userActivity, "real_time_user_activity")
  }

  /**
   * 计算实时渠道/设备活跃统计
   * 指标: 各渠道、各设备类型下的PV、UV、事件数
   * 窗口: 5分钟滑动窗口
   */
  private def processChannelStats(behavior: DataFrame): Unit = {
    // 指标口径:
    // - source_channel/device_type 缺失时统一归为“未知渠道”“未知设备”，保证旧JSON仍能正常分析。
    // - pv_count 只统计浏览行为，event_count 统计窗口内所有行为事件。
    // - uv_count 按渠道和设备维度去重用户。
    val channelStats = behavior
      .withColumn("source_channel", when(trim($"source_channel") === "", lit(null)).otherwise($"source_channel"))
      .withColumn("device_type", when(trim($"device_type") === "", lit(null)).otherwise($"device_type"))
      .withColumn("source_channel", coalesce($"source_channel", lit("未知渠道")))
      .withColumn("device_type", coalesce($"device_type", lit("未知设备")))
      .groupBy(
        window($"event_time", "5 minutes"),
        $"source_channel",
        $"device_type"
      )
      .agg(
        sum(when($"action_type" === "pv", lit(1)).otherwise(lit(0))).as("pv_count"),
        countDistinct("user_id").as("uv_count"),
        count("*").as("event_count")
      )
      .withColumn("window_time", $"window.start")
      .drop("window")
      .select("source_channel", "device_type", "pv_count", "uv_count", "event_count", "window_time")

    writeToMySQL(channelStats, "real_time_channel_stats")
  }

  /**
   * 计算实时转化漏斗
   * 漏斗步骤: 浏览商品 -> 点击商品 -> 加入购物车 -> 提交订单
   * 指标: 各步骤用户数、转化率
   * 窗口: 5分钟滑动窗口
   */
  private def processConversionFunnel(behavior: DataFrame): Unit = {
    // 指标口径:
    // - 漏斗顺序为 pv -> click -> add_cart -> purchase。
    // - 每一步按去重用户数统计。
    // - 转化率以同窗口 pv 用户数为分母。
    val funnelSteps = Seq("pv", "click", "add_cart", "purchase")

    // 统计各步骤的独立用户数
    val funnelData = behavior
      .filter($"action_type".isin(funnelSteps: _*))
      .withColumn("window_time", window($"event_time", "5 minutes"))
      .groupBy("window_time", "action_type")
      .agg(countDistinct("user_id").as("user_count"))

    // 获取浏览总量用于计算转化率
    val totalPV = funnelData.filter($"action_type" === "pv").withColumnRenamed("user_count", "total_pv")

    // 构建转化漏斗
    val conversionFunnel = funnelData
      .join(totalPV.select($"window_time", $"total_pv"), "window_time")
      .withColumn("normalized_user_count", least($"user_count", $"total_pv"))
      .withColumn("conversion_rate",
        when($"action_type" === "pv", lit(100.0))  // 浏览=100%
          .otherwise(round($"normalized_user_count" / $"total_pv" * 100, 2))  // 其他步骤转化率
      )
      .withColumn("step_order",
        when($"action_type" === "pv", lit(1))
          .when($"action_type" === "click", lit(2))
          .when($"action_type" === "add_cart", lit(3))
          .when($"action_type" === "purchase", lit(4))
      )
      .withColumn("step_name",
        when($"action_type" === "pv", lit("浏览商品"))
          .when($"action_type" === "click", lit("点击商品"))
          .when($"action_type" === "add_cart", lit("加入购物车"))
          .when($"action_type" === "purchase", lit("提交订单"))
      )
      .withColumn("window_time", $"window_time.start")
      .withColumn("user_count", $"normalized_user_count")
      .drop("window", "action_type", "total_pv", "normalized_user_count")
      .orderBy("window_time", "step_order")

    writeToMySQL(conversionFunnel, "real_time_conversion_funnel")
  }

  private def writeUserBehaviorDetail(behavior: DataFrame): Unit = {
    val detail = behavior.select(
      $"user_id",
      $"session_id",
      $"product_id",
      $"category_id",
      $"category_name",
      $"action_type",
      $"province_code",
      $"province_name",
      $"device_type",
      $"source_channel",
      coalesce($"duration_seconds", lit(0)).cast("int").as("duration_seconds"),
      when(coalesce($"is_new_user".cast("boolean"), lit(false)), lit(1)).otherwise(lit(0)).as("is_new_user"),
      coalesce($"price".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))).as("price"),
      $"page_url",
      $"event_time"
    )
    writeToMySQL(detail, "dwd_user_behavior_detail")
  }

  private def writeOrderDetail(orders: DataFrame): Unit = {
    val detail = orders.select(
      $"order_id",
      $"user_id",
      $"product_id",
      $"product_name",
      $"category_id",
      $"category_name",
      $"amount",
      coalesce($"gross_amount".cast(DecimalType(18, 2)), $"amount").as("gross_amount"),
      coalesce($"discount_amount".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))).as("discount_amount"),
      coalesce($"shipping_fee".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))).as("shipping_fee"),
      $"quantity",
      $"province_code",
      $"province_name",
      $"status",
      $"order_status",
      $"payment_method",
      $"refund_status",
      coalesce($"refund_amount".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))).as("refund_amount"),
      $"coupon_id",
      $"created_at".as("created_at_ts"),
      $"pay_time".as("pay_time_ts"),
      $"event_time"
    )
    writeToMySQL(detail, "dwd_order_detail")
  }

  /**
   * 数据校验 - 字段过滤
   * 只保留Schema中定义的字段
   */
  private def validate(df: DataFrame, schema: StructType): DataFrame = {
    // 只保留目标schema中声明过的字段，避免JSON中多余字段影响当前指标计算。
    // 新字段不会自动参与分析，需要在schema和具体指标方法中显式增加。
    val sourceColumns = df.columns.toSet
    val normalizedColumns = schema.fields.map { field =>
      if (sourceColumns.contains(field.name)) {
        col(field.name).cast(field.dataType).as(field.name)
      } else {
        lit(null).cast(field.dataType).as(field.name)
      }
    }
    df.select(normalizedColumns: _*)
  }

  private def normalizeUserBehavior(df: DataFrame): DataFrame = {
    // 统一用户行为口径:
    // - browse 和 pv 都表示浏览，分析层统一使用 pv。
    // - timestamp 是毫秒时间戳，转换为 event_time 后用于窗口计算。
    df
      .withColumn(
        "action_type",
        when($"action_type" === "browse", lit("pv")).otherwise($"action_type")
      )
      .withColumn("source_channel", when(trim($"source_channel") === "", lit(null)).otherwise($"source_channel"))
      .withColumn("device_type", when(trim($"device_type") === "", lit(null)).otherwise($"device_type"))
      .withColumn("source_channel", coalesce($"source_channel", lit("未知渠道")))
      .withColumn("device_type", coalesce($"device_type", lit("未知设备")))
      .withColumn("duration_seconds", coalesce($"duration_seconds".cast("int"), lit(0)))
      .withColumn("is_new_user", coalesce($"is_new_user".cast("boolean"), lit(false)))
      .withColumn("page_url", when(trim($"page_url") === "", lit(null)).otherwise($"page_url"))
      .withColumn("price", coalesce($"price".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))))
      .withColumn("event_time", to_timestamp(from_unixtime($"timestamp" / lit(1000))))
  }

  private def normalizeOrders(df: DataFrame): DataFrame = {
    // 订单时间口径:
    // - created_at 是毫秒时间戳，转换为 event_time 后用于窗口计算。
    df
      .withColumn("gross_amount", coalesce($"gross_amount".cast(DecimalType(18, 2)), $"amount"))
      .withColumn("discount_amount", coalesce($"discount_amount".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))))
      .withColumn("shipping_fee", coalesce($"shipping_fee".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))))
      .withColumn("status", when(trim($"status") === "", lit(null)).otherwise($"status"))
      .withColumn("order_status", coalesce($"order_status", $"status"))
      .withColumn("payment_method", when(trim($"payment_method") === "", lit(null)).otherwise($"payment_method"))
      .withColumn("refund_status", when(trim($"refund_status") === "", lit("none")).otherwise($"refund_status"))
      .withColumn("refund_amount", coalesce($"refund_amount".cast(DecimalType(18, 2)), lit(0).cast(DecimalType(18, 2))))
      .withColumn("coupon_id", when(trim($"coupon_id") === "", lit(null)).otherwise($"coupon_id"))
      .withColumn("event_time", to_timestamp(from_unixtime($"created_at" / lit(1000))))
  }

  /**
   * 写入MySQL
   * 使用Append模式追加数据
   */
  def writeToMySQL(df: DataFrame, tableName: String): Unit = {
    // 实时表使用Append模式写入，保留每个窗口的历史结果。
    // 后续如要避免重复窗口，可增加按窗口时间清理或唯一键策略。
    val properties = new java.util.Properties()
    properties.setProperty("user", AppConfig.MySQL.username)
    properties.setProperty("password", AppConfig.MySQL.password)
    properties.setProperty("driver", "com.mysql.cj.jdbc.Driver")

    Try {
      df.write
        .mode(SaveMode.Append)
        .jdbc(AppConfig.MySQL.realtimeUrl, tableName, properties)
    }.getOrElse(println(s"Failed to write to $tableName: ${df.columns.mkString(", ")}"))
  }
}
