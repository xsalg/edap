/*
业务问题：
哪些品类贡献了主要 GMV？是否存在头部品类过度集中或低贡献品类？

分析周期：
默认最近 30 天。

使用表：
dwd_order_detail

核心指标：
品类 GMV、订单数、支付用户数、退款率、销售占比、品类排名。
*/

USE realtime_db;

WITH category_sales AS (
    SELECT
        COALESCE(category_id, -1) AS category_id,
        COALESCE(category_name, '未知品类') AS category_name,
        SUM(COALESCE(amount, 0)) AS sales_amount,
        COUNT(DISTINCT order_id) AS order_count,
        COUNT(DISTINCT user_id) AS pay_user_count,
        COUNT(DISTINCT CASE
            WHEN COALESCE(refund_amount, 0) > 0
              OR LOWER(COALESCE(refund_status, '')) IN ('refunded', 'refund', 'success')
            THEN order_id
        END) AS refund_order_count
    FROM dwd_order_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
      AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
    GROUP BY COALESCE(category_id, -1), COALESCE(category_name, '未知品类')
),
total_sales AS (
    SELECT SUM(sales_amount) AS total_sales_amount
    FROM category_sales
)
SELECT
    c.category_id,
    c.category_name,
    c.sales_amount,
    c.order_count,
    c.pay_user_count,
    ROUND(c.sales_amount / NULLIF(t.total_sales_amount, 0), 4) AS sales_share,
    ROUND(c.refund_order_count / NULLIF(c.order_count, 0), 4) AS refund_rate,
    RANK() OVER (ORDER BY c.sales_amount DESC) AS sales_rank
FROM category_sales c
CROSS JOIN total_sales t
ORDER BY sales_rank;

