-- ============================================================
-- EDAP 数据分析师实习岗位补充功能 - ADS 回填脚本
-- 说明:
-- 1. 从已有 DWD/ADS 表聚合生成新增分析 ADS 表数据。
-- 2. 执行前请先执行 database/schema_analysis_extension.sql。
-- 3. 本脚本会清空并重写新增扩展 ADS 表，不影响原有 DWD 表。
-- ============================================================

USE realtime_db;

SET @valid_order_status = 'paid,completed,refunded';

-- ------------------------------------------------------------
-- 1. 清空新增 ADS 扩展表
-- ------------------------------------------------------------
DELETE FROM ads_ab_test_result;
DELETE FROM ads_data_quality_report;
DELETE FROM ads_user_segment_summary;
DELETE FROM ads_repurchase_summary;
DELETE FROM ads_conversion_funnel_analysis;
DELETE FROM ads_channel_analysis;
DELETE FROM ads_category_analysis;
DELETE FROM ads_business_overview;

-- ------------------------------------------------------------
-- 2. 经营总览回填
-- ------------------------------------------------------------
INSERT INTO ads_business_overview (
    stat_date,
    gmv,
    net_gmv,
    gross_gmv,
    order_count,
    pay_user_count,
    active_user_count,
    new_user_count,
    avg_order_value,
    arpu,
    arppu,
    pay_conversion_rate,
    refund_amount,
    refund_order_count,
    refund_rate
)
WITH behavior_daily AS (
    SELECT
        DATE(event_time) AS stat_date,
        COUNT(DISTINCT user_id) AS active_user_count,
        COUNT(DISTINCT CASE WHEN is_new_user = 1 THEN user_id END) AS new_user_count
    FROM dwd_user_behavior_detail
    GROUP BY DATE(event_time)
),
order_daily AS (
    SELECT
        DATE(event_time) AS stat_date,
        SUM(COALESCE(amount, 0)) AS gmv,
        SUM(COALESCE(amount, 0) - COALESCE(refund_amount, 0)) AS net_gmv,
        SUM(COALESCE(gross_amount, amount, 0)) AS gross_gmv,
        COUNT(DISTINCT order_id) AS order_count,
        COUNT(DISTINCT user_id) AS pay_user_count,
        SUM(COALESCE(refund_amount, 0)) AS refund_amount,
        COUNT(DISTINCT CASE
            WHEN COALESCE(refund_amount, 0) > 0
              OR LOWER(COALESCE(refund_status, order_status, status, '')) = 'refunded'
            THEN order_id
        END) AS refund_order_count
    FROM dwd_order_detail
    WHERE LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded')
    GROUP BY DATE(event_time)
),
all_dates AS (
    SELECT stat_date FROM behavior_daily
    UNION
    SELECT stat_date FROM order_daily
)
SELECT
    d.stat_date,
    COALESCE(o.gmv, 0) AS gmv,
    COALESCE(o.net_gmv, 0) AS net_gmv,
    COALESCE(o.gross_gmv, 0) AS gross_gmv,
    COALESCE(o.order_count, 0) AS order_count,
    COALESCE(o.pay_user_count, 0) AS pay_user_count,
    COALESCE(b.active_user_count, 0) AS active_user_count,
    COALESCE(b.new_user_count, 0) AS new_user_count,
    ROUND(COALESCE(o.gmv, 0) / NULLIF(o.order_count, 0), 2) AS avg_order_value,
    ROUND(COALESCE(o.gmv, 0) / NULLIF(b.active_user_count, 0), 2) AS arpu,
    ROUND(COALESCE(o.gmv, 0) / NULLIF(o.pay_user_count, 0), 2) AS arppu,
    ROUND(COALESCE(o.pay_user_count, 0) / NULLIF(b.active_user_count, 0), 4) AS pay_conversion_rate,
    COALESCE(o.refund_amount, 0) AS refund_amount,
    COALESCE(o.refund_order_count, 0) AS refund_order_count,
    ROUND(COALESCE(o.refund_order_count, 0) / NULLIF(o.order_count, 0), 4) AS refund_rate
FROM all_dates d
LEFT JOIN behavior_daily b ON d.stat_date = b.stat_date
LEFT JOIN order_daily o ON d.stat_date = o.stat_date;

-- ------------------------------------------------------------
-- 3. 品类分析回填
-- ------------------------------------------------------------
INSERT INTO ads_category_analysis (
    stat_date,
    category_id,
    category_name,
    pv_count,
    uv_count,
    active_user_count,
    order_count,
    pay_user_count,
    sales_count,
    sales_amount,
    refund_amount,
    refund_order_count,
    refund_rate,
    conversion_rate,
    sales_share
)
WITH behavior_category AS (
    SELECT
        DATE(event_time) AS stat_date,
        COALESCE(category_id, -1) AS category_id,
        COALESCE(category_name, '未知品类') AS category_name,
        SUM(CASE WHEN LOWER(action_type) IN ('pv', 'view', 'browse') THEN 1 ELSE 0 END) AS pv_count,
        COUNT(DISTINCT user_id) AS uv_count,
        COUNT(DISTINCT user_id) AS active_user_count
    FROM dwd_user_behavior_detail
    GROUP BY DATE(event_time), COALESCE(category_id, -1), COALESCE(category_name, '未知品类')
),
order_category AS (
    SELECT
        DATE(event_time) AS stat_date,
        COALESCE(category_id, -1) AS category_id,
        COALESCE(category_name, '未知品类') AS category_name,
        COUNT(DISTINCT order_id) AS order_count,
        COUNT(DISTINCT user_id) AS pay_user_count,
        SUM(COALESCE(quantity, 1)) AS sales_count,
        SUM(COALESCE(amount, 0)) AS sales_amount,
        SUM(COALESCE(refund_amount, 0)) AS refund_amount,
        COUNT(DISTINCT CASE
            WHEN COALESCE(refund_amount, 0) > 0
              OR LOWER(COALESCE(refund_status, order_status, status, '')) = 'refunded'
            THEN order_id
        END) AS refund_order_count
    FROM dwd_order_detail
    WHERE LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded')
    GROUP BY DATE(event_time), COALESCE(category_id, -1), COALESCE(category_name, '未知品类')
),
category_keys AS (
    SELECT stat_date, category_id, category_name FROM behavior_category
    UNION
    SELECT stat_date, category_id, category_name FROM order_category
),
daily_total AS (
    SELECT stat_date, SUM(sales_amount) AS total_sales_amount
    FROM order_category
    GROUP BY stat_date
)
SELECT
    k.stat_date,
    k.category_id,
    k.category_name,
    COALESCE(b.pv_count, 0) AS pv_count,
    COALESCE(b.uv_count, 0) AS uv_count,
    COALESCE(b.active_user_count, 0) AS active_user_count,
    COALESCE(o.order_count, 0) AS order_count,
    COALESCE(o.pay_user_count, 0) AS pay_user_count,
    COALESCE(o.sales_count, 0) AS sales_count,
    COALESCE(o.sales_amount, 0) AS sales_amount,
    COALESCE(o.refund_amount, 0) AS refund_amount,
    COALESCE(o.refund_order_count, 0) AS refund_order_count,
    ROUND(COALESCE(o.refund_order_count, 0) / NULLIF(o.order_count, 0), 4) AS refund_rate,
    ROUND(COALESCE(o.pay_user_count, 0) / NULLIF(b.active_user_count, 0), 4) AS conversion_rate,
    ROUND(COALESCE(o.sales_amount, 0) / NULLIF(t.total_sales_amount, 0), 4) AS sales_share
FROM category_keys k
LEFT JOIN behavior_category b
    ON k.stat_date = b.stat_date AND k.category_id = b.category_id
LEFT JOIN order_category o
    ON k.stat_date = o.stat_date AND k.category_id = o.category_id
LEFT JOIN daily_total t
    ON k.stat_date = t.stat_date;

-- ------------------------------------------------------------
-- 4. 渠道设备分析回填
-- 当前订单表没有 source_channel，按用户当日首次访问渠道近似归因。
-- ------------------------------------------------------------
INSERT INTO ads_channel_analysis (
    stat_date,
    source_channel,
    device_type,
    pv_count,
    uv_count,
    active_user_count,
    new_user_count,
    order_count,
    pay_user_count,
    sales_amount,
    avg_order_value,
    pay_conversion_rate,
    refund_rate
)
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
    ) t
    WHERE rn = 1
),
channel_behavior AS (
    SELECT
        DATE(event_time) AS stat_date,
        COALESCE(source_channel, 'unknown') AS source_channel,
        COALESCE(device_type, 'unknown') AS device_type,
        SUM(CASE WHEN LOWER(action_type) IN ('pv', 'view', 'browse') THEN 1 ELSE 0 END) AS pv_count,
        COUNT(DISTINCT user_id) AS uv_count,
        COUNT(DISTINCT user_id) AS active_user_count,
        COUNT(DISTINCT CASE WHEN is_new_user = 1 THEN user_id END) AS new_user_count
    FROM dwd_user_behavior_detail
    GROUP BY DATE(event_time), COALESCE(source_channel, 'unknown'), COALESCE(device_type, 'unknown')
),
channel_order AS (
    SELECT
        c.stat_date,
        c.source_channel,
        c.device_type,
        COUNT(DISTINCT o.order_id) AS order_count,
        COUNT(DISTINCT o.user_id) AS pay_user_count,
        SUM(COALESCE(o.amount, 0)) AS sales_amount,
        COUNT(DISTINCT CASE
            WHEN COALESCE(o.refund_amount, 0) > 0
              OR LOWER(COALESCE(o.refund_status, o.order_status, o.status, '')) = 'refunded'
            THEN o.order_id
        END) AS refund_order_count
    FROM user_daily_channel c
    JOIN dwd_order_detail o
        ON c.user_id = o.user_id
       AND c.stat_date = DATE(o.event_time)
    WHERE LOWER(COALESCE(o.order_status, o.status, 'paid')) IN ('paid', 'completed', 'refunded')
    GROUP BY c.stat_date, c.source_channel, c.device_type
),
channel_keys AS (
    SELECT stat_date, source_channel, device_type FROM channel_behavior
    UNION
    SELECT stat_date, source_channel, device_type FROM channel_order
)
SELECT
    k.stat_date,
    k.source_channel,
    k.device_type,
    COALESCE(b.pv_count, 0) AS pv_count,
    COALESCE(b.uv_count, 0) AS uv_count,
    COALESCE(b.active_user_count, 0) AS active_user_count,
    COALESCE(b.new_user_count, 0) AS new_user_count,
    COALESCE(o.order_count, 0) AS order_count,
    COALESCE(o.pay_user_count, 0) AS pay_user_count,
    COALESCE(o.sales_amount, 0) AS sales_amount,
    ROUND(COALESCE(o.sales_amount, 0) / NULLIF(o.order_count, 0), 2) AS avg_order_value,
    ROUND(COALESCE(o.pay_user_count, 0) / NULLIF(b.active_user_count, 0), 4) AS pay_conversion_rate,
    ROUND(COALESCE(o.refund_order_count, 0) / NULLIF(o.order_count, 0), 4) AS refund_rate
FROM channel_keys k
LEFT JOIN channel_behavior b
    ON k.stat_date = b.stat_date
   AND k.source_channel = b.source_channel
   AND k.device_type = b.device_type
LEFT JOIN channel_order o
    ON k.stat_date = o.stat_date
   AND k.source_channel = o.source_channel
   AND k.device_type = o.device_type;

-- ------------------------------------------------------------
-- 5. 转化漏斗回填，第一版只回填 overall 维度
-- ------------------------------------------------------------
INSERT INTO ads_conversion_funnel_analysis (
    stat_date,
    dimension_type,
    dimension_value,
    step_name,
    step_order,
    raw_user_count,
    user_count,
    previous_step_users,
    step_conversion_rate,
    overall_conversion_rate,
    lost_users,
    lost_rate
)
WITH step_users AS (
    SELECT DATE(event_time) AS stat_date, 'overall' AS dimension_type, 'all' AS dimension_value,
           1 AS step_order, '浏览' AS step_name, COUNT(DISTINCT user_id) AS user_count
    FROM dwd_user_behavior_detail
    WHERE LOWER(action_type) IN ('pv', 'view', 'browse')
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT DATE(event_time), 'overall', 'all',
           2, '点击', COUNT(DISTINCT user_id)
    FROM dwd_user_behavior_detail
    WHERE LOWER(action_type) = 'click'
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT DATE(event_time), 'overall', 'all',
           3, '加购', COUNT(DISTINCT user_id)
    FROM dwd_user_behavior_detail
    WHERE LOWER(action_type) IN ('add_cart', 'cart', 'add-to-cart')
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT DATE(event_time), 'overall', 'all',
           4, '下单', COUNT(DISTINCT user_id)
    FROM dwd_order_detail
    WHERE LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded', 'unpaid')
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT DATE(event_time), 'overall', 'all',
           5, '支付', COUNT(DISTINCT user_id)
    FROM dwd_order_detail
    WHERE LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded')
    GROUP BY DATE(event_time)
),
with_lag AS (
    SELECT
        stat_date,
        dimension_type,
        dimension_value,
        step_name,
        step_order,
        user_count AS raw_user_count,
        user_count,
        LAG(user_count) OVER (PARTITION BY stat_date, dimension_type, dimension_value ORDER BY step_order) AS previous_step_users,
        FIRST_VALUE(user_count) OVER (PARTITION BY stat_date, dimension_type, dimension_value ORDER BY step_order) AS first_step_users
    FROM step_users
)
SELECT
    stat_date,
    dimension_type,
    dimension_value,
    step_name,
    step_order,
    raw_user_count,
    user_count,
    COALESCE(previous_step_users, 0) AS previous_step_users,
    CASE
        WHEN previous_step_users IS NULL THEN 1
        ELSE ROUND(user_count / NULLIF(previous_step_users, 0), 4)
    END AS step_conversion_rate,
    ROUND(user_count / NULLIF(first_step_users, 0), 4) AS overall_conversion_rate,
    GREATEST(COALESCE(previous_step_users, user_count) - user_count, 0) AS lost_users,
    CASE
        WHEN previous_step_users IS NULL THEN 0
        ELSE ROUND(GREATEST(previous_step_users - user_count, 0) / NULLIF(previous_step_users, 0), 4)
    END AS lost_rate
FROM with_lag;

-- ------------------------------------------------------------
-- 6. 复购分析回填，包含 overall 维度
-- ------------------------------------------------------------
INSERT INTO ads_repurchase_summary (
    stat_date,
    window_days,
    dimension_type,
    dimension_value,
    buyer_count,
    repurchase_user_count,
    repurchase_rate,
    avg_purchase_times,
    avg_repurchase_cycle_days,
    sales_amount
)
WITH stat_dates AS (
    SELECT DISTINCT DATE(event_time) AS stat_date FROM dwd_order_detail
),
valid_orders AS (
    SELECT
        user_id,
        order_id,
        DATE(event_time) AS order_date,
        amount,
        LAG(DATE(event_time)) OVER (PARTITION BY user_id ORDER BY event_time) AS previous_order_date
    FROM dwd_order_detail
    WHERE LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded')
),
user_window AS (
    SELECT
        d.stat_date,
        o.user_id,
        COUNT(DISTINCT o.order_id) AS order_count,
        SUM(COALESCE(o.amount, 0)) AS sales_amount,
        AVG(CASE
            WHEN o.previous_order_date IS NOT NULL
             AND o.previous_order_date BETWEEN DATE_SUB(d.stat_date, INTERVAL 30 DAY) AND d.stat_date
            THEN DATEDIFF(o.order_date, o.previous_order_date)
        END) AS avg_cycle_days
    FROM stat_dates d
    JOIN valid_orders o
        ON o.order_date BETWEEN DATE_SUB(d.stat_date, INTERVAL 30 DAY) AND d.stat_date
    GROUP BY d.stat_date, o.user_id
)
SELECT
    stat_date,
    30 AS window_days,
    'overall' AS dimension_type,
    'all' AS dimension_value,
    COUNT(*) AS buyer_count,
    SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) AS repurchase_user_count,
    ROUND(SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 4) AS repurchase_rate,
    ROUND(AVG(order_count), 2) AS avg_purchase_times,
    ROUND(AVG(avg_cycle_days), 2) AS avg_repurchase_cycle_days,
    SUM(sales_amount) AS sales_amount
FROM user_window
GROUP BY stat_date;

-- ------------------------------------------------------------
-- 7. 用户分群汇总回填
-- ------------------------------------------------------------
INSERT INTO ads_user_segment_summary (
    stat_date,
    segment_name,
    segment_value,
    user_count,
    user_share,
    sales_amount,
    sales_share,
    avg_order_value,
    repurchase_rate,
    operation_suggestion
)
WITH rfm AS (
    SELECT
        stat_date,
        user_id,
        COALESCE(segment_name, '未分群') AS segment_name,
        COALESCE(segment_value, 'unknown') AS segment_value
    FROM ads_rfm_user_segment
),
segment_base AS (
    SELECT
        stat_date,
        segment_name,
        MAX(segment_value) AS segment_value,
        COUNT(DISTINCT user_id) AS user_count
    FROM rfm
    GROUP BY stat_date, segment_name
),
segment_sales AS (
    SELECT
        r.stat_date,
        r.segment_name,
        SUM(COALESCE(o.amount, 0)) AS sales_amount,
        COUNT(DISTINCT o.order_id) AS order_count,
        COUNT(DISTINCT o.user_id) AS pay_user_count,
        SUM(CASE WHEN user_order_count.order_count >= 2 THEN 1 ELSE 0 END) AS repurchase_user_count
    FROM rfm r
    LEFT JOIN dwd_order_detail o
        ON r.user_id = o.user_id
       AND r.stat_date = DATE(o.event_time)
       AND LOWER(COALESCE(o.order_status, o.status, 'paid')) IN ('paid', 'completed', 'refunded')
    LEFT JOIN (
        SELECT
            DATE(event_time) AS stat_date,
            user_id,
            COUNT(DISTINCT order_id) AS order_count
        FROM dwd_order_detail
        WHERE LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded')
        GROUP BY DATE(event_time), user_id
    ) user_order_count
        ON r.stat_date = user_order_count.stat_date
       AND r.user_id = user_order_count.user_id
    GROUP BY r.stat_date, r.segment_name
),
daily_total AS (
    SELECT
        stat_date,
        SUM(user_count) AS total_users
    FROM segment_base
    GROUP BY stat_date
),
daily_sales_total AS (
    SELECT
        stat_date,
        SUM(COALESCE(sales_amount, 0)) AS total_sales_amount
    FROM segment_sales
    GROUP BY stat_date
)
SELECT
    b.stat_date,
    b.segment_name,
    b.segment_value,
    b.user_count,
    ROUND(b.user_count / NULLIF(t.total_users, 0), 4) AS user_share,
    COALESCE(s.sales_amount, 0) AS sales_amount,
    ROUND(COALESCE(s.sales_amount, 0) / NULLIF(st.total_sales_amount, 0), 4) AS sales_share,
    ROUND(COALESCE(s.sales_amount, 0) / NULLIF(s.order_count, 0), 2) AS avg_order_value,
    ROUND(COALESCE(s.repurchase_user_count, 0) / NULLIF(s.pay_user_count, 0), 4) AS repurchase_rate,
    CASE
        WHEN b.segment_name LIKE '%高价值%' THEN '提供会员权益、专属优惠和新品优先推荐'
        WHEN b.segment_name LIKE '%潜力%' THEN '通过个性化推荐和满减券推动复购'
        WHEN b.segment_name LIKE '%召回%' OR b.segment_name LIKE '%沉睡%' THEN '使用限时优惠券和短信召回'
        ELSE '保持常规触达，观察后续行为变化'
    END AS operation_suggestion
FROM segment_base b
LEFT JOIN segment_sales s
    ON b.stat_date = s.stat_date AND b.segment_name = s.segment_name
LEFT JOIN daily_total t
    ON b.stat_date = t.stat_date
LEFT JOIN daily_sales_total st
    ON b.stat_date = st.stat_date;

-- ------------------------------------------------------------
-- 8. 数据质量报告回填
-- ------------------------------------------------------------
INSERT INTO ads_data_quality_report (
    stat_date,
    table_name,
    rule_code,
    rule_name,
    total_count,
    abnormal_count,
    abnormal_rate,
    severity,
    sample_ids,
    process_strategy
)
WITH behavior_dates AS (
    SELECT DATE(event_time) AS stat_date, COUNT(*) AS total_count
    FROM dwd_user_behavior_detail
    GROUP BY DATE(event_time)
),
order_dates AS (
    SELECT DATE(event_time) AS stat_date, COUNT(*) AS total_count
    FROM dwd_order_detail
    GROUP BY DATE(event_time)
),
rules AS (
    SELECT
        DATE(event_time) AS stat_date,
        'dwd_user_behavior_detail' AS table_name,
        'SESSION_ID_NULL' AS rule_code,
        '会话ID为空' AS rule_name,
        COUNT(*) AS total_count,
        SUM(CASE WHEN session_id IS NULL OR session_id = '' THEN 1 ELSE 0 END) AS abnormal_count,
        'warning' AS severity,
        NULL AS sample_ids,
        '影响跳出率和访问路径分析，需要补齐或剔除' AS process_strategy
    FROM dwd_user_behavior_detail
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT
        DATE(event_time),
        'dwd_user_behavior_detail',
        'ACTION_TYPE_INVALID',
        '行为类型不合法',
        COUNT(*),
        SUM(CASE WHEN LOWER(action_type) NOT IN ('pv', 'view', 'browse', 'click', 'add_cart', 'cart', 'add-to-cart', 'purchase', 'collect', 'fav', 'search') THEN 1 ELSE 0 END),
        'warning',
        NULL,
        '统一 action_type 枚举映射后再进入分析'
    FROM dwd_user_behavior_detail
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT
        DATE(event_time),
        'dwd_order_detail',
        'ORDER_ID_DUPLICATE',
        '订单ID重复',
        COUNT(*),
        COUNT(*) - COUNT(DISTINCT order_id),
        'error',
        NULL,
        '按 order_id 去重，保留最新事件'
    FROM dwd_order_detail
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT
        DATE(event_time),
        'dwd_order_detail',
        'ORDER_AMOUNT_NEGATIVE',
        '订单金额小于0',
        COUNT(*),
        SUM(CASE WHEN amount < 0 THEN 1 ELSE 0 END),
        'error',
        NULL,
        '剔除异常金额并回查订单生成逻辑'
    FROM dwd_order_detail
    GROUP BY DATE(event_time)

    UNION ALL

    SELECT
        DATE(event_time),
        'dwd_order_detail',
        'REFUND_AMOUNT_INVALID',
        '退款金额大于订单金额',
        COUNT(*),
        SUM(CASE WHEN COALESCE(refund_amount, 0) > COALESCE(amount, 0) THEN 1 ELSE 0 END),
        'warning',
        NULL,
        '校验退款明细，避免净GMV为负'
    FROM dwd_order_detail
    GROUP BY DATE(event_time)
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
    sample_ids,
    process_strategy
FROM rules;

-- ------------------------------------------------------------
-- 9. A/B 实验结果模拟回填
-- 按 user_id 奇偶模拟 control/treatment，用于面试展示实验分析形态。
-- ------------------------------------------------------------
INSERT INTO ads_ab_test_result (
    experiment_id,
    experiment_name,
    stat_date,
    group_type,
    sample_users,
    click_users,
    order_users,
    pay_users,
    pay_amount,
    click_rate,
    order_rate,
    pay_rate,
    avg_order_value,
    lift_rate,
    conclusion
)
WITH user_group AS (
    SELECT
        DATE(event_time) AS stat_date,
        user_id,
        CASE WHEN MOD(user_id, 2) = 0 THEN 'control' ELSE 'treatment' END AS group_type,
        MAX(CASE WHEN LOWER(action_type) = 'click' THEN 1 ELSE 0 END) AS click_flag
    FROM dwd_user_behavior_detail
    GROUP BY DATE(event_time), user_id, CASE WHEN MOD(user_id, 2) = 0 THEN 'control' ELSE 'treatment' END
),
order_user AS (
    SELECT
        DATE(event_time) AS stat_date,
        user_id,
        COUNT(DISTINCT order_id) AS order_count,
        SUM(COALESCE(amount, 0)) AS pay_amount
    FROM dwd_order_detail
    WHERE LOWER(COALESCE(order_status, status, 'paid')) IN ('paid', 'completed', 'refunded')
    GROUP BY DATE(event_time), user_id
),
group_stats AS (
    SELECT
        g.stat_date,
        g.group_type,
        COUNT(DISTINCT g.user_id) AS sample_users,
        COUNT(DISTINCT CASE WHEN g.click_flag = 1 THEN g.user_id END) AS click_users,
        COUNT(DISTINCT CASE WHEN COALESCE(o.order_count, 0) > 0 THEN g.user_id END) AS order_users,
        COUNT(DISTINCT CASE WHEN COALESCE(o.order_count, 0) > 0 THEN g.user_id END) AS pay_users,
        SUM(COALESCE(o.pay_amount, 0)) AS pay_amount
    FROM user_group g
    LEFT JOIN order_user o
        ON g.stat_date = o.stat_date
       AND g.user_id = o.user_id
    GROUP BY g.stat_date, g.group_type
),
group_metrics AS (
    SELECT
        stat_date,
        group_type,
        sample_users,
        click_users,
        order_users,
        pay_users,
        pay_amount,
        ROUND(click_users / NULLIF(sample_users, 0), 4) AS click_rate,
        ROUND(order_users / NULLIF(sample_users, 0), 4) AS order_rate,
        ROUND(pay_users / NULLIF(sample_users, 0), 4) AS pay_rate,
        ROUND(pay_amount / NULLIF(pay_users, 0), 2) AS avg_order_value
    FROM group_stats
),
group_with_control AS (
    SELECT
        group_metrics.*,
        MAX(CASE WHEN group_type = 'control' THEN pay_rate END) OVER (PARTITION BY stat_date) AS control_pay_rate
    FROM group_metrics
)
SELECT
    'exp_home_recommend_001' AS experiment_id,
    '首页推荐策略模拟实验' AS experiment_name,
    stat_date,
    group_type,
    sample_users,
    click_users,
    order_users,
    pay_users,
    pay_amount,
    click_rate,
    order_rate,
    pay_rate,
    avg_order_value,
    CASE
        WHEN group_type = 'treatment' AND control_pay_rate > 0
            THEN ROUND((pay_rate - control_pay_rate) / control_pay_rate, 4)
        ELSE 0
    END AS lift_rate,
    CASE
        WHEN group_type = 'control' THEN '对照组基准数据'
        WHEN control_pay_rate IS NULL OR control_pay_rate = 0 THEN '对照组支付转化率为0，暂不能计算提升率'
        WHEN (pay_rate - control_pay_rate) / control_pay_rate > 0.02 THEN '实验组支付转化率高于对照组，建议继续扩大样本验证'
        WHEN (pay_rate - control_pay_rate) / control_pay_rate < -0.02 THEN '实验组支付转化率低于对照组，建议暂停策略并排查原因'
        ELSE '实验组与对照组差异较小，建议延长实验周期或扩大样本'
    END AS conclusion
FROM group_with_control;

-- ------------------------------------------------------------
-- 10. 回填结果检查
-- ------------------------------------------------------------
SELECT 'ads_business_overview' AS table_name, COUNT(*) AS row_count FROM ads_business_overview
UNION ALL
SELECT 'ads_category_analysis', COUNT(*) FROM ads_category_analysis
UNION ALL
SELECT 'ads_channel_analysis', COUNT(*) FROM ads_channel_analysis
UNION ALL
SELECT 'ads_conversion_funnel_analysis', COUNT(*) FROM ads_conversion_funnel_analysis
UNION ALL
SELECT 'ads_repurchase_summary', COUNT(*) FROM ads_repurchase_summary
UNION ALL
SELECT 'ads_user_segment_summary', COUNT(*) FROM ads_user_segment_summary
UNION ALL
SELECT 'ads_data_quality_report', COUNT(*) FROM ads_data_quality_report
UNION ALL
SELECT 'ads_ab_test_result', COUNT(*) FROM ads_ab_test_result;
