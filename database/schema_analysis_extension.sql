-- ============================================================
-- EDAP 数据分析师实习岗位补充功能 - ADS 扩展表
-- 说明:
-- 1. 本脚本只新增分析型 ADS 表，不修改原 schema.sql。
-- 2. 默认写入 realtime_db，与现有 DWD/ADS 表保持同库。
-- 3. 所有表均支持按 stat_date 重跑覆盖。
-- ============================================================

CREATE DATABASE IF NOT EXISTS realtime_db DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
USE realtime_db;

-- ------------------------------------------------------------
-- 1. 经营总览表
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_business_overview;
CREATE TABLE ads_business_overview (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    gmv DECIMAL(18,2) DEFAULT 0 COMMENT 'GMV，不扣退款',
    net_gmv DECIMAL(18,2) DEFAULT 0 COMMENT '净GMV，扣除退款',
    gross_gmv DECIMAL(18,2) DEFAULT 0 COMMENT '原始成交金额',
    order_count BIGINT DEFAULT 0 COMMENT '有效订单数',
    pay_user_count BIGINT DEFAULT 0 COMMENT '支付用户数',
    active_user_count BIGINT DEFAULT 0 COMMENT '活跃用户数',
    new_user_count BIGINT DEFAULT 0 COMMENT '新用户数',
    avg_order_value DECIMAL(18,2) DEFAULT 0 COMMENT '客单价',
    arpu DECIMAL(18,2) DEFAULT 0 COMMENT '活跃用户平均收入',
    arppu DECIMAL(18,2) DEFAULT 0 COMMENT '支付用户平均收入',
    pay_conversion_rate DECIMAL(10,4) DEFAULT 0 COMMENT '支付转化率',
    refund_amount DECIMAL(18,2) DEFAULT 0 COMMENT '退款金额',
    refund_order_count BIGINT DEFAULT 0 COMMENT '退款订单数',
    refund_rate DECIMAL(10,4) DEFAULT 0 COMMENT '退款率',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_stat_date (stat_date),
    INDEX idx_stat_date (stat_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='经营总览ADS表';

-- ------------------------------------------------------------
-- 2. 品类分析表
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_category_analysis;
CREATE TABLE ads_category_analysis (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    category_id INT NOT NULL COMMENT '品类ID',
    category_name VARCHAR(100) COMMENT '品类名称',
    pv_count BIGINT DEFAULT 0 COMMENT '浏览量',
    uv_count BIGINT DEFAULT 0 COMMENT '访客数',
    active_user_count BIGINT DEFAULT 0 COMMENT '活跃用户数',
    order_count BIGINT DEFAULT 0 COMMENT '订单数',
    pay_user_count BIGINT DEFAULT 0 COMMENT '支付用户数',
    sales_count BIGINT DEFAULT 0 COMMENT '销量',
    sales_amount DECIMAL(18,2) DEFAULT 0 COMMENT '销售金额',
    refund_amount DECIMAL(18,2) DEFAULT 0 COMMENT '退款金额',
    refund_order_count BIGINT DEFAULT 0 COMMENT '退款订单数',
    refund_rate DECIMAL(10,4) DEFAULT 0 COMMENT '退款率',
    conversion_rate DECIMAL(10,4) DEFAULT 0 COMMENT '支付转化率',
    sales_share DECIMAL(10,4) DEFAULT 0 COMMENT '销售额占比',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_date_category (stat_date, category_id),
    INDEX idx_stat_date (stat_date),
    INDEX idx_category (category_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='品类分析ADS表';

-- ------------------------------------------------------------
-- 3. 渠道设备分析表
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_channel_analysis;
CREATE TABLE ads_channel_analysis (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    source_channel VARCHAR(50) NOT NULL COMMENT '来源渠道',
    device_type VARCHAR(50) NOT NULL DEFAULT 'unknown' COMMENT '设备类型',
    pv_count BIGINT DEFAULT 0 COMMENT '浏览量',
    uv_count BIGINT DEFAULT 0 COMMENT '访客数',
    active_user_count BIGINT DEFAULT 0 COMMENT '活跃用户数',
    new_user_count BIGINT DEFAULT 0 COMMENT '新用户数',
    order_count BIGINT DEFAULT 0 COMMENT '订单数',
    pay_user_count BIGINT DEFAULT 0 COMMENT '支付用户数',
    sales_amount DECIMAL(18,2) DEFAULT 0 COMMENT '销售金额',
    avg_order_value DECIMAL(18,2) DEFAULT 0 COMMENT '客单价',
    pay_conversion_rate DECIMAL(10,4) DEFAULT 0 COMMENT '支付转化率',
    refund_rate DECIMAL(10,4) DEFAULT 0 COMMENT '退款率',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_date_channel_device (stat_date, source_channel, device_type),
    INDEX idx_stat_date (stat_date),
    INDEX idx_channel (source_channel),
    INDEX idx_device (device_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='渠道设备分析ADS表';

-- ------------------------------------------------------------
-- 4. 转化漏斗分析表
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_conversion_funnel_analysis;
CREATE TABLE ads_conversion_funnel_analysis (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    dimension_type VARCHAR(32) NOT NULL DEFAULT 'overall' COMMENT '维度类型: overall/category/channel/device',
    dimension_value VARCHAR(100) NOT NULL DEFAULT 'all' COMMENT '维度值',
    step_name VARCHAR(50) NOT NULL COMMENT '漏斗步骤名称',
    step_order INT NOT NULL COMMENT '漏斗步骤顺序',
    raw_user_count BIGINT DEFAULT 0 COMMENT '原始用户数',
    user_count BIGINT DEFAULT 0 COMMENT '展示用户数',
    previous_step_users BIGINT DEFAULT 0 COMMENT '上一步用户数',
    step_conversion_rate DECIMAL(10,4) DEFAULT 0 COMMENT '相邻步骤转化率',
    overall_conversion_rate DECIMAL(10,4) DEFAULT 0 COMMENT '相对第一步转化率',
    lost_users BIGINT DEFAULT 0 COMMENT '流失用户数',
    lost_rate DECIMAL(10,4) DEFAULT 0 COMMENT '流失率',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_funnel (stat_date, dimension_type, dimension_value, step_order),
    INDEX idx_stat_date (stat_date),
    INDEX idx_dimension (dimension_type, dimension_value)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='转化漏斗分析ADS表';

-- ------------------------------------------------------------
-- 5. 复购分析表
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_repurchase_summary;
CREATE TABLE ads_repurchase_summary (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    window_days INT NOT NULL DEFAULT 30 COMMENT '统计窗口天数',
    dimension_type VARCHAR(32) NOT NULL DEFAULT 'overall' COMMENT '维度类型: overall/category/channel',
    dimension_value VARCHAR(100) NOT NULL DEFAULT 'all' COMMENT '维度值',
    buyer_count BIGINT DEFAULT 0 COMMENT '购买用户数',
    repurchase_user_count BIGINT DEFAULT 0 COMMENT '复购用户数',
    repurchase_rate DECIMAL(10,4) DEFAULT 0 COMMENT '复购率',
    avg_purchase_times DECIMAL(10,2) DEFAULT 0 COMMENT '平均购买次数',
    avg_repurchase_cycle_days DECIMAL(10,2) DEFAULT 0 COMMENT '平均复购周期',
    sales_amount DECIMAL(18,2) DEFAULT 0 COMMENT '窗口内销售金额',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_repurchase (stat_date, window_days, dimension_type, dimension_value),
    INDEX idx_stat_date (stat_date),
    INDEX idx_dimension (dimension_type, dimension_value)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='复购分析ADS表';

-- ------------------------------------------------------------
-- 6. 用户分群汇总表
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_user_segment_summary;
CREATE TABLE ads_user_segment_summary (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    segment_name VARCHAR(50) NOT NULL COMMENT '用户分群名称',
    segment_value VARCHAR(20) COMMENT '分群价值等级',
    user_count BIGINT DEFAULT 0 COMMENT '用户数',
    user_share DECIMAL(10,4) DEFAULT 0 COMMENT '用户占比',
    sales_amount DECIMAL(18,2) DEFAULT 0 COMMENT '销售金额',
    sales_share DECIMAL(10,4) DEFAULT 0 COMMENT '销售额占比',
    avg_order_value DECIMAL(18,2) DEFAULT 0 COMMENT '客单价',
    repurchase_rate DECIMAL(10,4) DEFAULT 0 COMMENT '复购率',
    operation_suggestion VARCHAR(500) COMMENT '运营建议',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_date_segment (stat_date, segment_name),
    INDEX idx_stat_date (stat_date),
    INDEX idx_segment (segment_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='用户分群汇总ADS表';

-- ------------------------------------------------------------
-- 7. 数据质量报告表
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_data_quality_report;
CREATE TABLE ads_data_quality_report (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    table_name VARCHAR(100) NOT NULL COMMENT '检查表名',
    rule_code VARCHAR(50) NOT NULL COMMENT '规则编码',
    rule_name VARCHAR(100) NOT NULL COMMENT '规则名称',
    total_count BIGINT DEFAULT 0 COMMENT '总记录数',
    abnormal_count BIGINT DEFAULT 0 COMMENT '异常记录数',
    abnormal_rate DECIMAL(10,4) DEFAULT 0 COMMENT '异常率',
    severity VARCHAR(20) DEFAULT 'warning' COMMENT '严重级别: info/warning/error',
    sample_ids VARCHAR(1000) COMMENT '异常样例ID',
    process_strategy VARCHAR(255) COMMENT '处理策略',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_quality (stat_date, table_name, rule_code),
    INDEX idx_stat_date (stat_date),
    INDEX idx_rule (rule_code),
    INDEX idx_severity (severity)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='数据质量报告ADS表';

-- ------------------------------------------------------------
-- 8. A/B 实验结果表，P2 扩展使用
-- ------------------------------------------------------------
DROP TABLE IF EXISTS ads_ab_test_result;
CREATE TABLE ads_ab_test_result (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    experiment_id VARCHAR(50) NOT NULL COMMENT '实验ID',
    experiment_name VARCHAR(100) NOT NULL COMMENT '实验名称',
    stat_date DATE NOT NULL COMMENT '统计日期',
    group_type VARCHAR(20) NOT NULL COMMENT '实验分组: control/treatment',
    sample_users BIGINT DEFAULT 0 COMMENT '样本用户数',
    click_users BIGINT DEFAULT 0 COMMENT '点击用户数',
    order_users BIGINT DEFAULT 0 COMMENT '下单用户数',
    pay_users BIGINT DEFAULT 0 COMMENT '支付用户数',
    pay_amount DECIMAL(18,2) DEFAULT 0 COMMENT '支付金额',
    click_rate DECIMAL(10,4) DEFAULT 0 COMMENT '点击率',
    order_rate DECIMAL(10,4) DEFAULT 0 COMMENT '下单率',
    pay_rate DECIMAL(10,4) DEFAULT 0 COMMENT '支付率',
    avg_order_value DECIMAL(18,2) DEFAULT 0 COMMENT '客单价',
    lift_rate DECIMAL(10,4) DEFAULT 0 COMMENT '相对对照组提升率',
    conclusion VARCHAR(500) COMMENT '实验结论',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_ab (experiment_id, stat_date, group_type),
    INDEX idx_experiment (experiment_id),
    INDEX idx_stat_date (stat_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='AB实验结果ADS表';

-- ------------------------------------------------------------
-- 9. 常用查询视图: 经营最近30天趋势
-- ------------------------------------------------------------
DROP VIEW IF EXISTS v_ads_business_overview_30d;
CREATE VIEW v_ads_business_overview_30d AS
SELECT
    stat_date,
    gmv,
    net_gmv,
    order_count,
    pay_user_count,
    active_user_count,
    avg_order_value,
    pay_conversion_rate,
    refund_rate
FROM ads_business_overview
WHERE stat_date >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY);

