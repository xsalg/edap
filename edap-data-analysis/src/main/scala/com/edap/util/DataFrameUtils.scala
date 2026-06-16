package com.edap.util

import org.apache.spark.sql.{DataFrame, SparkSession}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._
import org.apache.spark.sql.expressions.Window

object DataFrameUtils {

  def showInfo(df: DataFrame, name: String = "DataFrame"): Unit = {
    println(s"=== $name Info ===")
    println("Schema:")
    df.printSchema()
    println("\nSample Data:")
    df.show(5, truncate = false)
  }

  def countRecords(df: DataFrame): Long = {
    df.count()
  }

  def checkNullRatio(df: DataFrame): DataFrame = {
    val total = df.count()
    df.columns.foldLeft(df.select())((acc, col) =>
      acc.withColumn(s"${col}_null_ratio",
        round(sum(when(df(col).isNull, 1).otherwise(0)) / total * 100, 2))
    )
  }

  def renameColumns(df: DataFrame, renameMap: Map[String, String]): DataFrame = {
    renameMap.foldLeft(df)((acc, pair) => acc.withColumnRenamed(pair._1, pair._2))
  }

  def addConstantColumn(df: DataFrame, colName: String, value: Any): DataFrame = {
    df.withColumn(colName, lit(value))
  }

  def windowRank(df: DataFrame, partitionCols: Seq[String], orderCol: String, rankColName: String = "rank"): DataFrame = {
    val windowSpec = Window.partitionBy(partitionCols.map(col): _*).orderBy(col(orderCol).desc)
    df.withColumn(rankColName, row_number().over(windowSpec))
  }

  def windowCumSum(df: DataFrame, partitionCols: Seq[String], orderCol: String, cumColName: String, sumCol: String): DataFrame = {
    val windowSpec = Window.partitionBy(partitionCols.map(col): _*).orderBy(col(orderCol).asc)
      .rowsBetween(Window.unboundedPreceding, Window.currentRow)
    df.withColumn(cumColName, sum(col(sumCol)).over(windowSpec))
  }
}
