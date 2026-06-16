/*
业务问题：
最近 30 天用户复购率如何？平均复购周期是多少？

分析周期：
默认最近 30 天。

使用表：
dwd_order_detail

核心指标：
购买用户数、复购用户数、复购率、平均购买次数、平均复购周期。
*/

USE realtime_db;

SET @end_date = CURRENT_DATE;
SET @start_date = DATE_SUB(@end_date, INTERVAL 30 DAY);

WITH valid_orders AS (
    SELECT
        user_id,
        order_id,
        DATE(event_time) AS order_date,
        amount,
        LAG(DATE(event_time)) OVER (PARTITION BY user_id ORDER BY event_time) AS previous_order_date
    FROM dwd_order_detail
    WHERE DATE(event_time) BETWEEN @start_date AND @end_date
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
),
user_stats AS (
    SELECT
        user_id,
        COUNT(DISTINCT order_id) AS order_count,
        SUM(amount) AS sales_amount,
        AVG(CASE
            WHEN previous_order_date IS NOT NULL
            THEN DATEDIFF(order_date, previous_order_date)
        END) AS avg_cycle_days
    FROM valid_orders
    GROUP BY user_id
)
SELECT
    @start_date AS start_date,
    @end_date AS end_date,
    COUNT(*) AS buyer_count,
    SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) AS repurchase_user_count,
    ROUND(SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 4) AS repurchase_rate,
    ROUND(AVG(order_count), 2) AS avg_purchase_times,
    ROUND(AVG(avg_cycle_days), 2) AS avg_repurchase_cycle_days,
    ROUND(SUM(sales_amount), 2) AS sales_amount
FROM user_stats;

