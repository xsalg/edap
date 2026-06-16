-- ============================================================
-- EDAP 增量升级脚本
-- 日期: 2026-05-17
-- 目的:
-- 1. 为实时销售汇总表增加客单价字段 avg_order_amount。
-- 2. 新增实时渠道/设备统计表 real_time_channel_stats。
-- 3. 更新实时销售视图 v_realtime_sales，兼容已有旧数据。
--
-- 使用方式:
-- 在 Navicat 或 MySQL 命令行中连接 Windows 本机 MySQL 后执行本文件。
-- 本脚本不会删除已有实时/离线数据。
-- ============================================================

USE realtime_db;

-- 1. 为实时销售汇总表增加客单价字段。
-- 使用 information_schema 判断字段是否存在，兼容不支持 ADD COLUMN IF NOT EXISTS 的 MySQL 版本。
SET @column_exists := (
    SELECT COUNT(*)
    FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'realtime_db'
      AND TABLE_NAME = 'real_time_sales_summary'
      AND COLUMN_NAME = 'avg_order_amount'
);

SET @add_column_sql := IF(
    @column_exists = 0,
    'ALTER TABLE real_time_sales_summary ADD COLUMN avg_order_amount DECIMAL(18,2) DEFAULT 0 COMMENT ''客单价'' AFTER total_orders',
    'SELECT ''avg_order_amount already exists'' AS message'
);

PREPARE stmt FROM @add_column_sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- 2. 回填历史窗口的客单价。
UPDATE real_time_sales_summary
SET avg_order_amount = COALESCE(ROUND(total_amount / NULLIF(total_orders, 0), 2), 0)
WHERE avg_order_amount IS NULL OR avg_order_amount = 0;

-- 3. 新增实时渠道/设备统计表。
CREATE TABLE IF NOT EXISTS real_time_channel_stats (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    source_channel VARCHAR(50) NOT NULL DEFAULT '未知渠道' COMMENT '来源渠道',
    device_type VARCHAR(50) NOT NULL DEFAULT '未知设备' COMMENT '设备类型',
    pv_count BIGINT DEFAULT 0 COMMENT '浏览量',
    uv_count BIGINT DEFAULT 0 COMMENT '独立访客数',
    event_count BIGINT DEFAULT 0 COMMENT '事件数',
    window_time TIMESTAMP NOT NULL COMMENT '窗口时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window_time (window_time),
    INDEX idx_channel_device (source_channel, device_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时渠道设备统计表';

-- 4. 更新实时销售视图，优先使用表字段，旧数据缺失时现场计算。
DROP VIEW IF EXISTS v_realtime_sales;
CREATE VIEW v_realtime_sales AS
SELECT
    DATE_FORMAT(window_start, '%Y-%m-%d %H:%i') AS window_label,
    window_duration,
    total_amount,
    total_orders,
    COALESCE(avg_order_amount, ROUND(total_amount / NULLIF(total_orders, 0), 2), 0) AS avg_order_amount
FROM real_time_sales_summary
ORDER BY window_start DESC;
