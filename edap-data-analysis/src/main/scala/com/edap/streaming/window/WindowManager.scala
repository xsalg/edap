package com.edap.streaming.window

import org.apache.spark.sql.Column
import org.apache.spark.sql.functions.{window, col}

object WindowManager {

  def getSlidingWindow(windowDuration: String = "5 minutes"): Column = {
    window(col("timestamp").cast("timestamp"), windowDuration)
  }

  def get1MinuteWindow(): Column = {
    window(col("timestamp").cast("timestamp"), "1 minute")
  }

  def get15MinuteWindow(): Column = {
    window(col("timestamp").cast("timestamp"), "15 minutes")
  }

  def get1HourWindow(): Column = {
    window(col("timestamp").cast("timestamp"), "1 hour")
  }

  def getSessionWindow(gapDuration: String = "10 minutes"): Column = {
    window(col("timestamp").cast("timestamp"), gapDuration, gapDuration)
  }
}
