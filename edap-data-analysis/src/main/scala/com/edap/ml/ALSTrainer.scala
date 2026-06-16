package com.edap.ml

import org.apache.spark.ml.recommendation.{ALS, ALSModel}
import org.apache.spark.sql.{DataFrame, SparkSession}
import org.apache.spark.sql.functions._
import org.apache.spark.sql.types._

/**
 * ALS协同过滤推荐训练器
 *
 * 功能说明:
 * 使用ALS (Alternating Least Squares) 矩阵分解算法训练推荐模型
 * 基于用户-商品评分矩阵，预测用户对未评分商品的偏好
 *
 * 算法原理:
 * ALS通过交替优化两个矩阵 (用户矩阵和商品矩阵) 来近似原始评分矩阵
 * 适合大规模稀疏矩阵的协同过滤推荐
 *
 * 输入数据:
 * - user_id: 用户ID
 * - product_id: 商品ID
 * - rating: 评分 (1-5分，或0/1表示交互与否)
 *
 * 输出:
 * - 推荐模型 (ALSModel)
 * - 用户推荐向量 (存储到MySQL)
 * - 商品特征向量 (存储到MySQL)
 */
class ALSTrainer(spark: SparkSession) {

  import spark.implicits._

  private val url = "jdbc:mysql://localhost:3306/embedding_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
  private val properties = new java.util.Properties()
  properties.setProperty("user", "root")
  properties.setProperty("password", "123456")

  /**
   * 训练ALS推荐模型
   *
   * @param trainingData 训练数据 (用户-商品-评分)
   * @param rank 隐因子数量 (默认10)
   * @param numIterations 迭代次数 (默认10)
   * @param lambda 正则化参数 (默认0.01)
   * @return 训练好的ALSModel
   */
  def train(
    trainingData: DataFrame,
    rank: Int = 10,
    numIterations: Int = 10,
    lambda: Double = 0.01
  ): ALSModel = {
    val als = new ALS()
      .setRank(rank)                    // 隐向量维度
      .setMaxIter(numIterations)       // 最大迭代次数
      .setRegParam(lambda)              // 正则化参数，防止过拟合
      .setUserCol("userId")            // 用户ID列名
      .setItemCol("productId")         // 商品ID列名
      .setRatingCol("rating")          // 评分列名
      .setImplicitPrefs(false)          // 显式评分模式

    println(s"Training ALS model with rank=$rank, iterations=$numIterations, lambda=$lambda")
    val model = als.fit(trainingData)
    println("ALS model training completed")
    model
  }

  /**
   * 为所有用户生成推荐
   *
   * @param model 训练好的ALS模型
   * @param n 推荐数量 (默认10)
   * @return 用户推荐列表DataFrame
   */
  def generateUserRecommendations(model: ALSModel, n: Int = 10): DataFrame = {
    val userRecs = model.recommendForAllUsers(n)
      .withColumnRenamed("userId", "user_id")
      .withColumnRenamed("recommendations", "recommend_list")

    userRecs
  }

  /**
   * 为指定用户生成推荐
   *
   * @param model 训练好的ALS模型
   * @param userId 用户ID
   * @param n 推荐数量
   * @return 该用户的推荐列表
   */
  def recommendForUser(model: ALSModel, userId: Long, n: Int = 10): DataFrame = {
    val user_df = spark.createDataset(Seq(userId)).toDF("userId")
    model.recommendForUserSubset(user_df, n)
  }

  /**
   * 提取用户特征向量
   * 用于用户相似度计算
   *
   * @param model 训练好的ALS模型
   * @return 用户特征向量DataFrame
   */
  def extractUserFactors(model: ALSModel): DataFrame = {
    model.userFactors
      .withColumnRenamed("id", "user_id")
      .withColumn("user_vector", concat_ws(",", $"features"))
  }

  /**
   * 提取商品特征向量
   * 用于商品相似度计算
   *
   * @param model 训练好的ALS模型
   * @return 商品特征向量DataFrame
   */
  def extractItemFactors(model: ALSModel): DataFrame = {
    model.itemFactors
      .withColumnRenamed("id", "product_id")
      .withColumn("product_vector", concat_ws(",", $"features"))
  }

  /**
   * 保存用户推荐向量到MySQL
   *
   * @param userRecs 用户推荐DataFrame
   */
  def saveUserRecommendations(userRecs: DataFrame): Unit = {
    userRecs.write.mode("overwrite").jdbc(url, "user_recommendations", properties)
    println("User recommendations saved to MySQL")
  }

  /**
   * 保存商品特征向量到MySQL
   *
   * @param itemFactors 商品特征向量DataFrame
   */
  def saveProductVectors(itemFactors: DataFrame): Unit = {
    itemFactors.write.mode("overwrite").jdbc(url, "product_vectors", properties)
    println("Product vectors saved to MySQL")
  }

  /**
   * 加载历史评分数据用于训练
   * 从MySQL读取用户行为评分数据
   *
   * @return 评分数据DataFrame (userId, productId, rating)
   */
  def loadRatingData(): DataFrame = {
    val sql = """
      SELECT user_id, product_id,
             CASE WHEN action_type = 'purchase' THEN 5.0
                  WHEN action_type = 'add_cart' THEN 3.0
                  WHEN action_type = 'click' THEN 1.0
                  ELSE 0.5 END as rating
      FROM user_behavior_log
      WHERE action_type IN ('purchase', 'add_cart', 'click')
    """

    spark.read.jdbc(url, s"($sql) as t", properties)
  }
}
