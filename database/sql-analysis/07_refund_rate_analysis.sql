/*
业务问题：
哪些商品退款率异常偏高，可能存在质量、描述或售后风险？

分析周期：
默认最近 30 天。

使用表：
dwd_order_detail

核心指标：
商品订单数、退款订单数、退款金额、退款率。
*/

USE realtime_db;

WITH product_refund AS (
    SELECT
        product_id,
        COALESCE(product_name, '未知商品') AS product_name,
        COALESCE(category_name, '未知品类') AS category_name,
        COUNT(DISTINCT order_id) AS order_count,
        SUM(COALESCE(amount, 0)) AS sales_amount,
        COUNT(DISTINCT CASE
            WHEN COALESCE(refund_amount, 0) > 0
              OR LOWER(COALESCE(refund_status, '')) IN ('refunded', 'refund', 'success')
            THEN order_id
        END) AS refund_order_count,
        SUM(COALESCE(refund_amount, 0)) AS refund_amount
    FROM dwd_order_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
    GROUP BY product_id, COALESCE(product_name, '未知商品'), COALESCE(category_name, '未知品类')
)
SELECT
    product_id,
    product_name,
    category_name,
    order_count,
    sales_amount,
    refund_order_count,
    refund_amount,
    ROUND(refund_order_count / NULLIF(order_count, 0), 4) AS refund_rate,
    CASE
        WHEN order_count >= 20 AND refund_order_count / NULLIF(order_count, 0) >= 0.20 THEN '高风险'
        WHEN order_count >= 20 AND refund_order_count / NULLIF(order_count, 0) >= 0.10 THEN '需关注'
        ELSE '正常'
    END AS risk_level
FROM product_refund
WHERE order_count >= 5
ORDER BY refund_rate DESC, order_count DESC
LIMIT 50;

