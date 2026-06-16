package com.edap.ml

import org.apache.spark.ml.evaluation.RegressionEvaluator
import org.apache.spark.ml.recommendation.ALSModel
import org.apache.spark.sql.{DataFrame, SparkSession}

class ModelEvaluator(spark: SparkSession) {

  import spark.implicits._

  def evaluateRegressionModel(model: ALSModel, testData: DataFrame): Unit = {
    val predictions = model.transform(testData)

    val evaluator = new RegressionEvaluator()
      .setMetricName("rmse")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    val rmse = evaluator.evaluate(predictions)
    println(s"Root Mean Squared Error (RMSE) = $rmse")

    val maeEvaluator = new RegressionEvaluator()
      .setMetricName("mae")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    val mae = maeEvaluator.evaluate(predictions)
    println(s"Mean Absolute Error (MAE) = $mae")
  }

  def evaluateModelRMSE(model: ALSModel, testData: DataFrame): Double = {
    val predictions = model.transform(testData)

    val evaluator = new RegressionEvaluator()
      .setMetricName("rmse")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    evaluator.evaluate(predictions)
  }

  def evaluateModelMAE(model: ALSModel, testData: DataFrame): Double = {
    val predictions = model.transform(testData)

    val evaluator = new RegressionEvaluator()
      .setMetricName("mae")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    evaluator.evaluate(predictions)
  }

  def evaluateModelMSE(model: ALSModel, testData: DataFrame): Double = {
    val predictions = model.transform(testData)

    val evaluator = new RegressionEvaluator()
      .setMetricName("mse")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    evaluator.evaluate(predictions)
  }

  def evaluateAllMetrics(model: ALSModel, testData: DataFrame): Map[String, Double] = {
    val predictions = model.transform(testData)

    val rmseEval = new RegressionEvaluator()
      .setMetricName("rmse")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    val maeEval = new RegressionEvaluator()
      .setMetricName("mae")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    val mseEval = new RegressionEvaluator()
      .setMetricName("mse")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    val r2Eval = new RegressionEvaluator()
      .setMetricName("r2")
      .setLabelCol("rating")
      .setPredictionCol("prediction")

    Map(
      "RMSE" -> rmseEval.evaluate(predictions),
      "MAE" -> maeEval.evaluate(predictions),
      "MSE" -> mseEval.evaluate(predictions),
      "R2" -> r2Eval.evaluate(predictions)
    )
  }
}

object ModelEvaluator {

  def apply(spark: SparkSession): ModelEvaluator = {
    new ModelEvaluator(spark)
  }
}
