package com.edap.ml

import org.apache.spark.ml.linalg.Vectors
import org.apache.spark.ml.recommendation.ALSModel
import org.apache.spark.sql.{DataFrame, Row, SparkSession}
import org.apache.spark.sql.functions._

class VectorExporter(spark: SparkSession) {

  import spark.implicits._

  private val url = "jdbc:mysql://localhost:3306/embedding_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
  private val properties = new java.util.Properties()
  properties.setProperty("user", "root")
  properties.setProperty("password", "123456")

  def exportUserFactors(model: ALSModel): Unit = {
    val userFactors = model.userFactors
      .select(
        col("id").as("user_id"),
        col("features").as("user_embedding")
      )

    saveToTable(userFactors, "user_factors")
  }

  def exportProductFactors(model: ALSModel): Unit = {
    val productFactors = model.itemFactors
      .select(
        col("id").as("product_id"),
        col("features").as("product_embedding")
      )

    saveToTable(productFactors, "product_factors")
  }

  def exportAllVectors(model: ALSModel): Unit = {
    exportUserFactors(model)
    exportProductFactors(model)
  }

  private def saveToTable(df: DataFrame, tableName: String): Unit = {
    val count = df.count()
    println(s"Saving ${count} records to $tableName")

    df.write
      .mode("overwrite")
      .jdbc(url, tableName, properties)

    println(s"Successfully exported to $tableName")
  }

  def loadUserFactors(): DataFrame = {
    spark.read.jdbc(url, "user_factors", properties)
  }

  def loadProductFactors(): DataFrame = {
    spark.read.jdbc(url, "product_factors", properties)
  }
}

object VectorExporter {

  def apply(spark: SparkSession): VectorExporter = {
    new VectorExporter(spark)
  }

  def vectorsToString(features: org.apache.spark.ml.linalg.Vector): String = {
    features.toArray.mkString(",")
  }

  def stringToVectors(str: String): org.apache.spark.ml.linalg.Vector = {
    val values = str.split(",").map(_.toDouble)
    Vectors.dense(values)
  }
}
