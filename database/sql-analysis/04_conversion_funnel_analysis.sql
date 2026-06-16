/*
业务问题：
用户从浏览到支付的链路中，哪一步流失最多？

分析周期：
默认统计昨天，可修改 @stat_date。

使用表：
dwd_user_behavior_detail、dwd_order_detail

核心指标：
步骤用户数、相邻步骤转化率、整体转化率、流失人数、流失率。
*/

USE realtime_db;

SET @stat_date = DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY);

WITH step_users AS (
    SELECT 1 AS step_order, 'view' AS step_name,
           COUNT(DISTINCT user_id) AS user_count
    FROM dwd_user_behavior_detail
    WHERE DATE(event_time) = @stat_date
      AND LOWER(action_type) IN ('view', 'browse', 'pv')

    UNION ALL

    SELECT 2 AS step_order, 'click' AS step_name,
           COUNT(DISTINCT user_id) AS user_count
    FROM dwd_user_behavior_detail
    WHERE DATE(event_time) = @stat_date
      AND LOWER(action_type) IN ('click')

    UNION ALL

    SELECT 3 AS step_order, 'cart' AS step_name,
           COUNT(DISTINCT user_id) AS user_count
    FROM dwd_user_behavior_detail
    WHERE DATE(event_time) = @stat_date
      AND LOWER(action_type) IN ('cart', 'add_cart', 'add-to-cart')

    UNION ALL

    SELECT 4 AS step_order, 'order' AS step_name,
           COUNT(DISTINCT user_id) AS user_count
    FROM dwd_order_detail
    WHERE DATE(event_time) = @stat_date
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')

    UNION ALL

    SELECT 5 AS step_order, 'pay' AS step_name,
           COUNT(DISTINCT user_id) AS user_count
    FROM dwd_order_detail
    WHERE DATE(event_time) = @stat_date
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
),
funnel AS (
    SELECT
        step_order,
        step_name,
        user_count,
        LAG(user_count) OVER (ORDER BY step_order) AS previous_step_users,
        FIRST_VALUE(user_count) OVER (ORDER BY step_order) AS first_step_users
    FROM step_users
)
SELECT
    @stat_date AS stat_date,
    step_order,
    step_name,
    user_count,
    previous_step_users,
    ROUND(user_count / NULLIF(previous_step_users, 0), 4) AS step_conversion_rate,
    ROUND(user_count / NULLIF(first_step_users, 0), 4) AS overall_conversion_rate,
    GREATEST(COALESCE(previous_step_users, user_count) - user_count, 0) AS lost_users,
    ROUND(GREATEST(COALESCE(previous_step_users, user_count) - user_count, 0) / NULLIF(previous_step_users, 0), 4) AS lost_rate
FROM funnel
ORDER BY step_order;

