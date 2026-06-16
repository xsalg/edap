package com.edap.offline.jobs

import org.apache.spark.ml.fpm.FPGrowth
import org.apache.spark.sql.{DataFrame, SparkSession}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._

class AssociationAnalysisJob(spark: SparkSession) {

  import spark.implicits._

  private val url = "jdbc:mysql://localhost:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
  private val properties = new java.util.Properties()
  properties.setProperty("user", "root")
  properties.setProperty("password", "123456")

  def run(statDate: String): Unit = {
    println(s"Running AssociationAnalysisJob for: $statDate")

    try {
      val orderItemsDF = extractOrderItems()

      val frequentItemsetsDF = runFPGrowth(orderItemsDF)

      val associationRulesDF = generateAssociationRules(frequentItemsetsDF)

      saveResults(associationRulesDF)

      println(s"AssociationAnalysisJob completed for: $statDate")

    } catch {
      case e: Exception =>
        println(s"AssociationAnalysisJob failed: ${e.getMessage}")
        e.printStackTrace()
    }
  }

  private def extractOrderItems(): DataFrame = {
    val ordersSql = """
      SELECT order_id, product_id
      FROM real_time_sales_summary
      WHERE order_id IS NOT NULL AND product_id IS NOT NULL
    """

    spark.read.jdbc(url, s"($ordersSql) as t", properties)
      .groupBy("order_id")
      .agg(collect_list("product_id").as("items"))
      .filter(size($"items") >= 2)
  }

  private def runFPGrowth(orderItems: DataFrame): DataFrame = {
    val fpGrowth = new FPGrowth()
      .setItemsCol("items")
      .setMinSupport(0.001)
      .setMinConfidence(0.1)

    val model = fpGrowth.fit(orderItems)

    val frequentItemsets = model.freqItemsets
      .withColumnRenamed("freq", "frequency")
      .withColumnRenamed("items", "antecedent")

    frequentItemsets
  }

  private def generateAssociationRules(frequentItemsets: DataFrame): DataFrame = {
    val model = new FPGrowth()
      .setItemsCol("items")
      .setMinSupport(0.001)
      .setMinConfidence(0.1)

    val associationRules = frequentItemsets
      .filter(size($"antecedent") === 1)
      .select(
        $"antecedent".getItem(0).as("antecedent_product_id"),
        $"frequency"
      )

    associationRules
  }

  private def saveResults(associationRules: DataFrame): Unit = {
    val resultDF = associationRules
      .withColumnRenamed("frequency", "co_occurrence_count")
      .withColumn("stat_date", lit(java.time.LocalDate.now().toString))
      .select(
        "antecedent_product_id",
        "co_occurrence_count",
        "stat_date"
      )

    resultDF.write.mode("overwrite").jdbc(url, "ads_product_association", properties)
  }
}
