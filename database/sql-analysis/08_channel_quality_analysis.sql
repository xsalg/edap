/*
业务问题：
哪个渠道不仅带来流量，也能带来高质量转化和成交？

分析周期：
默认最近 30 天。

使用表：
dwd_user_behavior_detail、dwd_order_detail

核心指标：
渠道 UV、新用户数、订单数、GMV、支付用户数、支付转化率、客单价。

说明：
当前订单明细没有 source_channel，第一版按用户当日首次访问渠道做近似归因。
*/

USE realtime_db;

WITH user_daily_channel AS (
    SELECT
        stat_date,
        user_id,
        source_channel,
        device_type
    FROM (
        SELECT
            DATE(event_time) AS stat_date,
            user_id,
            COALESCE(source_channel, 'unknown') AS source_channel,
            COALESCE(device_type, 'unknown') AS device_type,
            ROW_NUMBER() OVER (PARTITION BY DATE(event_time), user_id ORDER BY event_time) AS rn
        FROM dwd_user_behavior_detail
        WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
    ) t
    WHERE rn = 1
),
channel_traffic AS (
    SELECT
        DATE(event_time) AS stat_date,
        COALESCE(source_channel, 'unknown') AS source_channel,
        COUNT(*) AS event_count,
        COUNT(DISTINCT user_id) AS active_user_count,
        COUNT(DISTINCT CASE WHEN is_new_user = 1 THEN user_id END) AS new_user_count
    FROM dwd_user_behavior_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
    GROUP BY DATE(event_time), COALESCE(source_channel, 'unknown')
),
channel_order AS (
    SELECT
        c.stat_date,
        c.source_channel,
        COUNT(DISTINCT o.order_id) AS order_count,
        COUNT(DISTINCT o.user_id) AS pay_user_count,
        SUM(COALESCE(o.amount, 0)) AS sales_amount
    FROM user_daily_channel c
    JOIN dwd_order_detail o
        ON c.user_id = o.user_id
       AND c.stat_date = DATE(o.event_time)
    WHERE LOWER(COALESCE(o.order_status, o.status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
    GROUP BY c.stat_date, c.source_channel
)
SELECT
    t.source_channel,
    SUM(t.event_count) AS event_count,
    SUM(t.active_user_count) AS active_user_count,
    SUM(t.new_user_count) AS new_user_count,
    COALESCE(SUM(o.order_count), 0) AS order_count,
    COALESCE(SUM(o.pay_user_count), 0) AS pay_user_count,
    COALESCE(SUM(o.sales_amount), 0) AS sales_amount,
    ROUND(COALESCE(SUM(o.pay_user_count), 0) / NULLIF(SUM(t.active_user_count), 0), 4) AS pay_conversion_rate,
    ROUND(COALESCE(SUM(o.sales_amount), 0) / NULLIF(COALESCE(SUM(o.order_count), 0), 0), 2) AS avg_order_value
FROM channel_traffic t
LEFT JOIN channel_order o
    ON t.stat_date = o.stat_date
   AND t.source_channel = o.source_channel
GROUP BY t.source_channel
ORDER BY sales_amount DESC;

