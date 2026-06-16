/*
业务问题：
最近 30 天平台 GMV、订单数、客单价是否存在明显波动？哪几天环比变化最大？

分析周期：
默认最近 30 天。

使用表：
dwd_order_detail

核心指标：
GMV、净 GMV、订单数、支付用户数、客单价、退款率、GMV 环比。
*/

USE realtime_db;

WITH daily_orders AS (
    SELECT
        DATE(event_time) AS stat_date,
        SUM(COALESCE(amount, 0)) AS gmv,
        SUM(COALESCE(amount, 0) - COALESCE(refund_amount, 0)) AS net_gmv,
        COUNT(DISTINCT order_id) AS order_count,
        COUNT(DISTINCT user_id) AS pay_user_count,
        COUNT(DISTINCT CASE
            WHEN COALESCE(refund_amount, 0) > 0
              OR LOWER(COALESCE(refund_status, '')) IN ('refunded', 'refund', 'success')
            THEN order_id
        END) AS refund_order_count,
        SUM(COALESCE(refund_amount, 0)) AS refund_amount
    FROM dwd_order_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
    GROUP BY DATE(event_time)
),
daily_with_lag AS (
    SELECT
        stat_date,
        gmv,
        net_gmv,
        order_count,
        pay_user_count,
        ROUND(gmv / NULLIF(order_count, 0), 2) AS avg_order_value,
        ROUND(refund_order_count / NULLIF(order_count, 0), 4) AS refund_rate,
        LAG(gmv) OVER (ORDER BY stat_date) AS previous_gmv
    FROM daily_orders
)
SELECT
    stat_date,
    gmv,
    net_gmv,
    order_count,
    pay_user_count,
    avg_order_value,
    refund_rate,
    previous_gmv,
    ROUND((gmv - previous_gmv) / NULLIF(previous_gmv, 0), 4) AS gmv_mom_rate
FROM daily_with_lag
ORDER BY stat_date;

