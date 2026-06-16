package com.edap.util

import java.sql.{Connection, DriverManager, ResultSet}
import scala.collection.JavaConverters._

/**
 * MySQL工具类
 *
 * 功能说明:
 * 提供MySQL数据库连接的辅助方法
 */
object MySQLUtils {

  private val defaultUrl = "jdbc:mysql://node1:3306/realtime_db?useSSL=false&serverTimezone=UTC&allowPublicKeyRetrieval=true"
  private val defaultUser = "root"
  private val defaultPassword = "123456"

  /**
   * 获取MySQL连接
   */
  def getConnection(url: String = defaultUrl, user: String = defaultUser, password: String = defaultPassword): Connection = {
    DriverManager.getConnection(url, user, password)
  }

  /**
   * 执行查询并返回结果
   */
  def executeQuery(sql: String, url: String = defaultUrl, user: String = defaultUser, password: String = defaultPassword): ResultSet = {
    val conn = getConnection(url, user, password)
    val stmt = conn.createStatement()
    stmt.executeQuery(sql)
  }

  /**
   * 执行更新语句
   */
  def executeUpdate(sql: String, url: String = defaultUrl, user: String = defaultUser, password: String = defaultPassword): Int = {
    val conn = getConnection(url, user, password)
    val stmt = conn.createStatement()
    stmt.executeUpdate(sql)
  }

  /**
   * 测试连接是否可用
   */
  def testConnection(url: String = defaultUrl, user: String = defaultUser, password: String = defaultPassword): Boolean = {
    try {
      val conn = getConnection(url, user, password)
      conn.isValid(5)
    } catch {
      case _: Exception => false
    }
  }

  /**
   * 关闭连接
   */
  def close(connection: Connection): Unit = {
    if (connection != null && !connection.isClosed) {
      connection.close()
    }
  }
}
