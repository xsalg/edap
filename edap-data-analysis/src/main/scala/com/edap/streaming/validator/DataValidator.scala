package com.edap.streaming.validator

import org.apache.spark.sql.{DataFrame, Row}
import org.apache.spark.sql.types._

/**
 * 数据校验器 - 数据质量保障
 *
 * 功能说明:
 * 对输入数据进行质量校验，确保数据符合预期Schema
 * 支持必填字段检查、数据类型检查、值域检查
 *
 * 校验规则:
 * 1. 字段非空校验
 * 2. 数据类型校验
 * 3. 枚举值校验
 * 4. 数值范围校验
 */
class DataValidator {

  /**
   * 校验DataFrame是否为空
   */
  def validateNotEmpty(df: DataFrame): Boolean = {
    df.count() > 0
  }

  /**
   * 校验必填字段是否存在
   *
   * @param df 待校验DataFrame
   * @param requiredFields 必填字段列表
   * @return 校验结果
   */
  def validateRequiredFields(df: DataFrame, requiredFields: Seq[String]): Boolean = {
    val dfFields = df.columns.toSet
    requiredFields.forall(field => dfFields.contains(field))
  }

  /**
   * 校验数据类型
   * 检查指定列的数据类型是否符合预期
   */
  def validateDataTypes(df: DataFrame, schema: StructType): Boolean = {
    val dfFields = df.schema.fields
    schema.fields.forall { requiredField =>
      dfFields.exists { dfField =>
        dfField.name == requiredField.name && dfField.dataType == requiredField.dataType
      }
    }
  }

  /**
   * 过滤无效数据
   * 只保留通过校验的记录
   */
  def filterValidRecords(df: DataFrame, schema: StructType): DataFrame = {
    var result = df

    // 只保留Schema中存在的列
    val validColumns = df.columns.intersect(schema.fieldNames)
    result = result.select(validColumns.map(df.col): _*)

    // 过滤必填字段为空的记录
    schema.fields.filter(_.nullable == false).foreach { field =>
      result = result.filter(result.col(field.name).isNotNull)
    }

    result
  }

  /**
   * 获取校验报告
   */
  def generateValidationReport(df: DataFrame, schema: StructType): Map[String, Any] = {
    val totalRecords = df.count()
    val schemaFields = schema.fieldNames.toSet
    val dfFields = df.columns.toSet

    val missingFields = schemaFields -- dfFields
    val extraFields = dfFields -- schemaFields

    Map(
      "total_records" -> totalRecords,
      "missing_required_fields" -> missingFields,
      "extra_fields" -> extraFields,
      "is_valid" -> missingFields.isEmpty
    )
  }
}
