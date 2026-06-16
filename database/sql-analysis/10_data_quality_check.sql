/*
业务问题：
当前 DWD 明细数据是否存在缺失、重复、金额异常、时间异常等质量问题？

分析周期：
默认检查昨天的数据，可修改 @stat_date。

使用表：
dwd_user_behavior_detail、dwd_order_detail

核心指标：
规则编码、检查表、总记录数、异常记录数、异常率、处理建议。
*/

USE realtime_db;

SET @stat_date = DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY);

WITH rule_results AS (
    SELECT
        @stat_date AS stat_date,
        'dwd_user_behavior_detail' AS table_name,
        'USER_ID_NULL' AS rule_code,
        '用户ID为空' AS rule_name,
        COUNT(*) AS total_count,
        SUM(CASE WHEN user_id IS NULL THEN 1 ELSE 0 END) AS abnormal_count,
        'error' AS severity,
        '过滤异常记录，并回查采集链路' AS process_strategy
    FROM dwd_user_behavior_detail
    WHERE DATE(event_time) = @stat_date

    UNION ALL

    SELECT
        @stat_date,
        'dwd_user_behavior_detail',
        'SESSION_ID_NULL',
        '会话ID为空',
        COUNT(*),
        SUM(CASE WHEN session_id IS NULL OR session_id = '' THEN 1 ELSE 0 END),
        'warning',
        '影响跳出率和访问路径分析，需要补齐或剔除'
    FROM dwd_user_behavior_detail
    WHERE DATE(event_time) = @stat_date

    UNION ALL

    SELECT
        @stat_date,
        'dwd_user_behavior_detail',
        'ACTION_TYPE_INVALID',
        '行为类型不合法',
        COUNT(*),
        SUM(CASE WHEN LOWER(action_type) NOT IN ('view', 'browse', 'pv', 'click', 'cart', 'add_cart', 'add-to-cart', 'fav', 'search') THEN 1 ELSE 0 END),
        'warning',
        '统一 action_type 枚举映射后再进入分析'
    FROM dwd_user_behavior_detail
    WHERE DATE(event_time) = @stat_date

    UNION ALL

    SELECT
        @stat_date,
        'dwd_order_detail',
        'ORDER_ID_DUPLICATE',
        '订单ID重复',
        COUNT(*),
        COUNT(*) - COUNT(DISTINCT order_id),
        'error',
        '按 order_id 去重，保留最新事件'
    FROM dwd_order_detail
    WHERE DATE(event_time) = @stat_date

    UNION ALL

    SELECT
        @stat_date,
        'dwd_order_detail',
        'ORDER_AMOUNT_NEGATIVE',
        '订单金额小于0',
        COUNT(*),
        SUM(CASE WHEN amount < 0 THEN 1 ELSE 0 END),
        'error',
        '剔除异常金额并回查订单生成逻辑'
    FROM dwd_order_detail
    WHERE DATE(event_time) = @stat_date

    UNION ALL

    SELECT
        @stat_date,
        'dwd_order_detail',
        'REFUND_AMOUNT_INVALID',
        '退款金额大于订单金额',
        COUNT(*),
        SUM(CASE WHEN COALESCE(refund_amount, 0) > COALESCE(amount, 0) THEN 1 ELSE 0 END),
        'warning',
        '校验退款明细，避免净GMV为负'
    FROM dwd_order_detail
    WHERE DATE(event_time) = @stat_date

    UNION ALL

    SELECT
        @stat_date,
        'dwd_order_detail',
        'FUTURE_EVENT_TIME',
        '订单事件时间晚于当前时间',
        COUNT(*),
        SUM(CASE WHEN event_time > NOW() THEN 1 ELSE 0 END),
        'warning',
        '检查时区和数据生成时间'
    FROM dwd_order_detail
    WHERE DATE(event_time) = @stat_date
)
SELECT
    stat_date,
    table_name,
    rule_code,
    rule_name,
    total_count,
    abnormal_count,
    ROUND(abnormal_count / NULLIF(total_count, 0), 4) AS abnormal_rate,
    severity,
    process_strategy
FROM rule_results
ORDER BY severity DESC, abnormal_rate DESC;

