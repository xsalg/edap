/*
业务问题：
新用户次日、3 日、7 日留存表现如何？不同 cohort 的用户质量是否稳定？

分析周期：
默认使用最近 30 天首次活跃用户，并计算 1/3/7 日留存。

使用表：
dwd_user_behavior_detail

核心指标：
cohort 用户数、留存用户数、留存率。
*/

USE realtime_db;

WITH first_active AS (
    SELECT
        user_id,
        MIN(DATE(event_time)) AS cohort_date
    FROM dwd_user_behavior_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 60 DAY)
    GROUP BY user_id
),
activity AS (
    SELECT DISTINCT
        user_id,
        DATE(event_time) AS active_date
    FROM dwd_user_behavior_detail
    WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 60 DAY)
),
retention_base AS (
    SELECT
        f.cohort_date,
        COUNT(DISTINCT f.user_id) AS cohort_size,
        COUNT(DISTINCT CASE WHEN DATEDIFF(a.active_date, f.cohort_date) = 1 THEN f.user_id END) AS retained_1d,
        COUNT(DISTINCT CASE WHEN DATEDIFF(a.active_date, f.cohort_date) = 3 THEN f.user_id END) AS retained_3d,
        COUNT(DISTINCT CASE WHEN DATEDIFF(a.active_date, f.cohort_date) = 7 THEN f.user_id END) AS retained_7d
    FROM first_active f
    LEFT JOIN activity a
        ON f.user_id = a.user_id
       AND DATEDIFF(a.active_date, f.cohort_date) IN (1, 3, 7)
    WHERE f.cohort_date >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
    GROUP BY f.cohort_date
)
SELECT
    cohort_date,
    cohort_size,
    retained_1d,
    ROUND(retained_1d / NULLIF(cohort_size, 0), 4) AS retention_1d_rate,
    retained_3d,
    ROUND(retained_3d / NULLIF(cohort_size, 0), 4) AS retention_3d_rate,
    retained_7d,
    ROUND(retained_7d / NULLIF(cohort_size, 0), 4) AS retention_7d_rate
FROM retention_base
ORDER BY cohort_date;

