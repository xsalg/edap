/*
业务问题：
哪些用户属于高价值用户、潜力用户、沉睡用户？不同用户群应采取什么运营策略？

分析周期：
默认最近 90 天订单。

使用表：
dwd_order_detail

核心指标：
Recency、Frequency、Monetary、RFM 分数、用户分群。
*/

USE realtime_db;

WITH user_order AS (
    SELECT
        user_id,
        MAX(DATE(event_time)) AS last_pay_date,
        COUNT(DISTINCT order_id) AS frequency_count,
        SUM(COALESCE(amount, 0)) AS monetary_amount
    FROM dwd_order_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 90 DAY)
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
    GROUP BY user_id
),
rfm_base AS (
    SELECT
        user_id,
        DATEDIFF(CURRENT_DATE, last_pay_date) AS recency_days,
        frequency_count,
        monetary_amount
    FROM user_order
),
scored AS (
    SELECT
        user_id,
        recency_days,
        frequency_count,
        monetary_amount,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency_count ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary_amount ASC) AS m_score
    FROM rfm_base
),
segmented AS (
    SELECT
        user_id,
        recency_days,
        frequency_count,
        monetary_amount,
        r_score,
        f_score,
        m_score,
        CONCAT(r_score, f_score, m_score) AS rfm_score,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN '高价值用户'
            WHEN r_score >= 4 AND f_score >= 3 THEN '潜力用户'
            WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4 THEN '重要召回用户'
            WHEN r_score <= 2 AND f_score <= 2 THEN '沉睡用户'
            WHEN m_score >= 4 THEN '高消费用户'
            ELSE '一般用户'
        END AS segment_name
    FROM scored
)
SELECT
    segment_name,
    COUNT(*) AS user_count,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER (), 4) AS user_share,
    ROUND(SUM(monetary_amount), 2) AS segment_monetary,
    ROUND(AVG(recency_days), 2) AS avg_recency_days,
    ROUND(AVG(frequency_count), 2) AS avg_frequency,
    ROUND(AVG(monetary_amount), 2) AS avg_monetary
FROM segmented
GROUP BY segment_name
ORDER BY segment_monetary DESC;

