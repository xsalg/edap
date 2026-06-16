# EDAP SQL 分析案例库

## 1. 目录目的

本目录用于沉淀 EDAP 项目的 SQL 分析案例，重点展示数据分析师实习岗位需要的业务理解、指标口径、SQL 编写和结论复盘能力。

所有 SQL 默认运行在 MySQL 8.x，默认数据库为 `realtime_db`。

## 2. 使用方式

1. 先执行主库初始化脚本：

```sql
SOURCE database/schema.sql;
```

2. 如需使用新增 ADS 表，执行扩展脚本：

```sql
SOURCE database/schema_analysis_extension.sql;
```

3. 进入 MySQL 后切换数据库：

```sql
USE realtime_db;
```

4. 按需执行本目录下的 SQL。

## 3. SQL 清单

| 文件 | 主题 | 主要能力 |
| --- | --- | --- |
| `01_gmv_trend_analysis.sql` | GMV 趋势分析 | 日期聚合、环比、窗口函数 |
| `02_category_sales_contribution.sql` | 品类销售贡献 | 分组聚合、占比、排名 |
| `03_user_retention_analysis.sql` | 用户留存分析 | cohort、日期差、自连接 |
| `04_conversion_funnel_analysis.sql` | 转化漏斗分析 | 条件聚合、漏斗转化 |
| `05_rfm_user_segment.sql` | RFM 用户分层 | 窗口函数、用户分层 |
| `06_repurchase_analysis.sql` | 复购分析 | 窗口函数、复购周期 |
| `07_refund_rate_analysis.sql` | 退款率分析 | 异常排序、商品质量 |
| `08_channel_quality_analysis.sql` | 渠道质量分析 | 渠道归因、多指标对比 |
| `09_price_band_analysis.sql` | 价格带分析 | CASE WHEN 分箱 |
| `10_data_quality_check.sql` | 数据质量检查 | 异常规则、UNION ALL |

## 4. 统一口径

- GMV 默认不扣退款。
- 净 GMV 使用 `amount - refund_amount`。
- 有效订单排除取消、关闭、失败状态。
- 日期口径默认使用 `DATE(event_time)`。
- 比例类指标以小数输出，例如 `0.1234` 表示 `12.34%`。
- 用户数指标默认使用 `COUNT(DISTINCT user_id)`。

## 5. 面试讲解建议

建议优先讲这 4 个 SQL：

1. `01_gmv_trend_analysis.sql`：证明能做经营趋势和环比。
2. `04_conversion_funnel_analysis.sql`：证明能定位转化流失。
3. `05_rfm_user_segment.sql`：证明懂用户价值分层。
4. `08_channel_quality_analysis.sql`：证明能从规模和质量两个角度评价渠道。

