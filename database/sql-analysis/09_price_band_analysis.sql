/*
业务问题：
不同价格带的商品销售表现和转化效率如何？是否存在更适合运营投放的价格区间？

分析周期：
默认最近 30 天。

使用表：
dwd_order_detail

核心指标：
价格带、订单数、销量、GMV、客单价、退款率。
*/

USE realtime_db;

WITH order_price AS (
    SELECT
        order_id,
        user_id,
        product_id,
        amount,
        quantity,
        refund_amount,
        refund_status,
        CASE
            WHEN amount < 50 THEN '00-50'
            WHEN amount >= 50 AND amount < 100 THEN '50-100'
            WHEN amount >= 100 AND amount < 300 THEN '100-300'
            WHEN amount >= 300 AND amount < 500 THEN '300-500'
            WHEN amount >= 500 AND amount < 1000 THEN '500-1000'
            ELSE '1000+'
        END AS price_band
    FROM dwd_order_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
)
SELECT
    price_band,
    COUNT(DISTINCT order_id) AS order_count,
    COUNT(DISTINCT user_id) AS pay_user_count,
    COUNT(DISTINCT product_id) AS product_count,
    SUM(COALESCE(quantity, 1)) AS sales_count,
    SUM(amount) AS sales_amount,
    ROUND(SUM(amount) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS avg_order_value,
    COUNT(DISTINCT CASE
        WHEN COALESCE(refund_amount, 0) > 0
          OR LOWER(COALESCE(refund_status, '')) IN ('refunded', 'refund', 'success')
        THEN order_id
    END) AS refund_order_count,
    ROUND(
        COUNT(DISTINCT CASE
            WHEN COALESCE(refund_amount, 0) > 0
              OR LOWER(COALESCE(refund_status, '')) IN ('refunded', 'refund', 'success')
            THEN order_id
        END) / NULLIF(COUNT(DISTINCT order_id), 0),
        4
    ) AS refund_rate
FROM order_price
GROUP BY price_band
ORDER BY
    CASE price_band
        WHEN '00-50' THEN 1
        WHEN '50-100' THEN 2
        WHEN '100-300' THEN 3
        WHEN '300-500' THEN 4
        WHEN '500-1000' THEN 5
        ELSE 6
    END;

