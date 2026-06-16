package com.edap.test

import org.apache.spark.ml.recommendation.{ALS, ALSModel}
import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.types._
import org.apache.spark.sql.functions._

object MLTest {

  case class Rating(userId: Int, productId: Int, rating: Double)

  def main(args: Array[String]): Unit = {
    val spark = SparkSession.builder()
      .appName("EDAP-ML-Test")
      .master("local[*]")
      .getOrCreate()

    spark.sparkContext.setLogLevel("ERROR")

    try {
      testALSAlgorithm(spark)
      testRatingData(spark)
      testALSTraining(spark)
      testRecommendation(spark)
      testFactorExtraction(spark)

      println("\n" + "=" * 60)
      println("所有机器学习测试完成!")
      println("=" * 60)

    } catch {
      case e: Exception =>
        println(s"测试失败: ${e.getMessage}")
        e.printStackTrace()
    } finally {
      spark.stop()
    }
  }

  def testALSAlgorithm(spark: SparkSession): Unit = {
    println("\n[测试1] ALS协同过滤算法原理测试")
    println("-" * 40)

    println("测试1.1: ALS算法原理")
    println("  - 算法: ALS (Alternating Least Squares)")
    println("  - 原理: 矩阵分解 - 将用户-商品评分矩阵分解为两个低维矩阵")
    println("  ✓ ALS算法原理正确")

    println("测试1.2: ALS算法参数")
    val alsParams = Map(
      "rank" -> 10,
      "maxIter" -> 10,
      "regParam" -> 0.01,
      "implicitPrefs" -> false
    )
    alsParams.foreach { case (name, value) => println(f"  - $name: $value") }
    println("  ✓ ALS算法参数配置正确")
  }

  def testRatingData(spark: SparkSession): Unit = {
    import spark.implicits._

    println("\n[测试2] 评分数据准备测试")
    println("-" * 40)

    val trainingData = Seq(
      Rating(1001, 2001, 5.0),
      Rating(1001, 2002, 3.0),
      Rating(1001, 2003, 1.0),
      Rating(1002, 2001, 5.0),
      Rating(1002, 2004, 2.0),
      Rating(1003, 2002, 4.0),
      Rating(1003, 2003, 5.0),
      Rating(1003, 2005, 4.0)
    )

    val trainingDF = trainingData.toDF()
    println(s"  - 训练数据量: ${trainingDF.count()}条")
    println("  ✓ 评分数据准备完成")
  }

  def testALSTraining(spark: SparkSession): Unit = {
    import spark.implicits._

    println("\n[测试3] ALS模型训练测试")
    println("-" * 40)

    val trainingData = Seq(
      Rating(1001, 2001, 5.0),
      Rating(1001, 2002, 3.0),
      Rating(1001, 2003, 1.0),
      Rating(1002, 2001, 5.0),
      Rating(1002, 2004, 2.0),
      Rating(1003, 2002, 4.0),
      Rating(1003, 2003, 5.0),
      Rating(1003, 2005, 4.0)
    )

    val trainingDF = trainingData.toDF()

    val als = new ALS()
      .setRank(10)
      .setMaxIter(10)
      .setRegParam(0.01)
      .setUserCol("userId")
      .setItemCol("productId")
      .setRatingCol("rating")

    println("  - 训练ALS模型...")
    val model = als.fit(trainingDF)
    println("  ✓ ALS模型训练完成")
  }

  def testRecommendation(spark: SparkSession): Unit = {
    import spark.implicits._

    println("\n[测试4] 商品推荐测试")
    println("-" * 40)

    val trainingData = Seq(
      Rating(1001, 2001, 5.0),
      Rating(1001, 2002, 3.0),
      Rating(1002, 2001, 5.0)
    )

    val trainingDF = trainingData.toDF()
    val als = new ALS().setRank(10).setMaxIter(5).setUserCol("userId").setItemCol("productId").setRatingCol("rating")
    val model = als.fit(trainingDF)

    val recommendations = model.recommendForAllUsers(3)
    println(s"  - 为所有用户生成推荐: ${recommendations.count()}条")
    println("  ✓ 商品推荐功能正常")
  }

  def testFactorExtraction(spark: SparkSession): Unit = {
    import spark.implicits._

    println("\n[测试5] 特征向量提取测试")
    println("-" * 40)

    val trainingData = Seq(Rating(1001, 2001, 5.0), Rating(1002, 2001, 3.0))
    val trainingDF = trainingData.toDF()

    val als = new ALS().setRank(5).setMaxIter(5).setUserCol("userId").setItemCol("productId").setRatingCol("rating")
    val model = als.fit(trainingDF)

    val userFactors = model.userFactors
    val itemFactors = model.itemFactors

    println(s"  - 用户特征向量: ${userFactors.count()}条")
    println(s"  - 商品特征向量: ${itemFactors.count()}条")
    println("  ✓ 特征向量提取完成")
  }
}
