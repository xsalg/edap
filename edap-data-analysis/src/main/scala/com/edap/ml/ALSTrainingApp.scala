package com.edap.ml

import org.apache.spark.ml.recommendation.ALSModel
import org.apache.spark.sql.SparkSession

/**
 * ALS模型训练主程序入口
 *
 * 功能说明:
 * 1. 加载历史用户-商品交互数据
 * 2. 训练ALS推荐模型
 * 3. 生成用户推荐列表
 * 4. 导出商品特征向量到MySQL
 *
 * 输出表:
 * - user_recommendations: 用户推荐列表
 * - product_vectors: 商品特征向量
 *
 * 运行方式:
 * spark-submit --class com.edap.ml.ALSTrainingApp edap-data-analysis-1.0.0.jar
 */
object ALSTrainingApp {

  def main(args: Array[String]): Unit = {
    // 创建SparkSession，启用ML特性
    val spark = SparkSession.builder()
      .appName("EDAP-ALS-Training")
      .config("spark.sql.shuffle.partitions", "10")
      .getOrCreate()

    spark.sparkContext.setLogLevel("WARN")

    // 初始化ALS训练器
    val trainer = new ALSTrainer(spark)

    // 加载训练数据
    println("Loading rating data...")
    val ratingData = trainer.loadRatingData()
    println(s"Loaded ${ratingData.count()} rating records")

    // 训练ALS模型
    println("Training ALS model...")
    val model = trainer.train(ratingData, rank = 10, numIterations = 10, lambda = 0.01)

    // 为所有用户生成Top10推荐
    println("Generating user recommendations...")
    val userRecs = trainer.generateUserRecommendations(model, n = 10)

    // 提取商品特征向量
    println("Extracting product vectors...")
    val productVectors = trainer.extractItemFactors(model)

    // 保存结果到MySQL
    trainer.saveUserRecommendations(userRecs)
    trainer.saveProductVectors(productVectors)

    println("ALS training completed successfully")
    spark.stop()
  }
}
