-- ============================================================
-- 电商实时数据分析与智能推荐平台 (EDAP)
-- 数据库初始化脚本
-- 版本: V1.0
-- 日期: 2026-05-09
-- 说明: 包含realtime_db、business_db、embedding_db三个数据库
-- ============================================================

-- ============================================================
-- 第一部分: 创建数据库
-- ============================================================

CREATE DATABASE IF NOT EXISTS realtime_db DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS business_db DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS embedding_db DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 第二部分: realtime_db 实时结果库
-- ============================================================

USE realtime_db;

-- ------------------------------------------------
-- 2.1 实时销售汇总表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_sales_summary;
CREATE TABLE real_time_sales_summary (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    window_start TIMESTAMP NOT NULL COMMENT '窗口开始时间',
    window_end TIMESTAMP NOT NULL COMMENT '窗口结束时间',
    window_duration INT NOT NULL DEFAULT 5 COMMENT '窗口大小(分钟)',
    total_amount DECIMAL(18,2) DEFAULT 0 COMMENT '总销售额',
    total_orders INT DEFAULT 0 COMMENT '总订单数',
    avg_order_amount DECIMAL(18,2) DEFAULT 0 COMMENT '客单价',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window (window_start, window_end),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时销售汇总表';

-- ------------------------------------------------
-- 2.2 实时热销商品表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_hot_products;
CREATE TABLE real_time_hot_products (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    product_id BIGINT NOT NULL COMMENT '商品ID',
    product_name VARCHAR(255) COMMENT '商品名称',
    category_id INT COMMENT '品类ID',
    category_name VARCHAR(100) COMMENT '品类名称',
    sales_count INT DEFAULT 0 COMMENT '销量',
    sales_amount DECIMAL(18,2) DEFAULT 0 COMMENT '销售额',
    rank_num INT NOT NULL COMMENT '排名',
    window_time TIMESTAMP NOT NULL COMMENT '窗口时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window_time (window_time),
    INDEX idx_rank (window_time, rank_num),
    INDEX idx_product (product_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时热销商品表';

-- ------------------------------------------------
-- 2.3 实时品类浏览量(PV)表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_category_pv;
CREATE TABLE real_time_category_pv (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    category_id INT NOT NULL COMMENT '品类ID',
    category_name VARCHAR(100) COMMENT '品类名称',
    pv_count BIGINT DEFAULT 0 COMMENT '浏览量',
    window_time TIMESTAMP NOT NULL COMMENT '窗口时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window_time (window_time),
    INDEX idx_category (category_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时品类浏览量表';

-- ------------------------------------------------
-- 2.4 实时品类独立访客数(UV)表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_category_uv;
CREATE TABLE real_time_category_uv (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    category_id INT NOT NULL COMMENT '品类ID',
    category_name VARCHAR(100) COMMENT '品类名称',
    uv_count BIGINT DEFAULT 0 COMMENT '独立访客数',
    window_time TIMESTAMP NOT NULL COMMENT '窗口时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window_time (window_time),
    INDEX idx_category (category_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时品类独立访客数表';

-- ------------------------------------------------
-- 2.5 实时用户活跃度表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_user_activity;
CREATE TABLE real_time_user_activity (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    active_users BIGINT DEFAULT 0 COMMENT '活跃用户数',
    new_users BIGINT DEFAULT 0 COMMENT '新用户数',
    returning_users BIGINT DEFAULT 0 COMMENT '回流用户数',
    window_time TIMESTAMP NOT NULL COMMENT '窗口时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window_time (window_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时用户活跃度表';

-- ------------------------------------------------
-- 2.6 实时转化漏斗表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_conversion_funnel;
CREATE TABLE real_time_conversion_funnel (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    step_name VARCHAR(50) NOT NULL COMMENT '步骤名称',
    step_order INT NOT NULL COMMENT '步骤顺序',
    user_count BIGINT DEFAULT 0 COMMENT '用户数',
    conversion_rate DECIMAL(5,2) DEFAULT 0 COMMENT '转化率(%)',
    window_time TIMESTAMP NOT NULL COMMENT '窗口时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window_time (window_time),
    INDEX idx_step (window_time, step_order)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时转化漏斗表';

-- ------------------------------------------------
-- 2.7 实时区域销售表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_region_sales;
CREATE TABLE real_time_region_sales (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    province_code VARCHAR(20) NOT NULL COMMENT '省份代码',
    province_name VARCHAR(50) COMMENT '省份名称',
    sales_amount DECIMAL(18,2) DEFAULT 0 COMMENT '销售额',
    order_count INT DEFAULT 0 COMMENT '订单数',
    window_time TIMESTAMP NOT NULL COMMENT '窗口时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_window_time (window_time),
    INDEX idx_province (province_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='实时区域销售表';

-- ------------------------------------------------
-- 2.8 实时渠道/设备活跃统计表
-- ------------------------------------------------
DROP TABLE IF EXISTS real_time_channel_stats;
CREATE TABLE real_time_channel_stats (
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

-- ------------------------------------------------
-- 2.9 实时明细-用户行为
-- ------------------------------------------------
DROP TABLE IF EXISTS dwd_user_behavior_detail;
CREATE TABLE dwd_user_behavior_detail (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    user_id BIGINT NOT NULL COMMENT '用户ID',
    session_id VARCHAR(64) NOT NULL COMMENT '会话ID',
    product_id BIGINT COMMENT '商品ID',
    category_id INT COMMENT '类目ID',
    category_name VARCHAR(100) COMMENT '类目名称',
    action_type VARCHAR(32) NOT NULL COMMENT '行为类型',
    province_code VARCHAR(20) COMMENT '省份编码',
    province_name VARCHAR(50) COMMENT '省份名称',
    device_type VARCHAR(50) COMMENT '设备类型',
    source_channel VARCHAR(50) COMMENT '来源渠道',
    duration_seconds INT DEFAULT 0 COMMENT '停留时长(秒)',
    is_new_user TINYINT DEFAULT 0 COMMENT '是否新用户',
    price DECIMAL(18,2) DEFAULT 0 COMMENT '商品价格',
    page_url VARCHAR(255) COMMENT '页面URL',
    event_time TIMESTAMP NOT NULL COMMENT '事件时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_event_time (event_time),
    INDEX idx_session (session_id),
    INDEX idx_user_time (user_id, event_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='用户行为明细表';

-- ------------------------------------------------
-- 2.10 实时明细-订单
-- ------------------------------------------------
DROP TABLE IF EXISTS dwd_order_detail;
CREATE TABLE dwd_order_detail (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    order_id BIGINT NOT NULL COMMENT '订单ID',
    user_id BIGINT NOT NULL COMMENT '用户ID',
    product_id BIGINT NOT NULL COMMENT '商品ID',
    product_name VARCHAR(255) COMMENT '商品名称',
    category_id INT COMMENT '类目ID',
    category_name VARCHAR(100) COMMENT '类目名称',
    amount DECIMAL(18,2) DEFAULT 0 COMMENT '成交金额',
    gross_amount DECIMAL(18,2) DEFAULT 0 COMMENT '原始金额',
    discount_amount DECIMAL(18,2) DEFAULT 0 COMMENT '优惠金额',
    shipping_fee DECIMAL(18,2) DEFAULT 0 COMMENT '运费',
    quantity INT DEFAULT 0 COMMENT '数量',
    province_code VARCHAR(20) COMMENT '省份编码',
    province_name VARCHAR(50) COMMENT '省份名称',
    status VARCHAR(32) COMMENT '订单状态',
    order_status VARCHAR(32) COMMENT '订单状态冗余',
    payment_method VARCHAR(32) COMMENT '支付方式',
    refund_status VARCHAR(32) COMMENT '退款状态',
    refund_amount DECIMAL(18,2) DEFAULT 0 COMMENT '退款金额',
    coupon_id VARCHAR(32) COMMENT '优惠券ID',
    created_at_ts BIGINT COMMENT '原始创建时间戳',
    pay_time_ts BIGINT COMMENT '原始支付时间戳',
    event_time TIMESTAMP NOT NULL COMMENT '事件时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    UNIQUE KEY uk_order_id (order_id),
    INDEX idx_event_time (event_time),
    INDEX idx_user_time (user_id, event_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='订单明细表';

-- ------------------------------------------------
-- 2.11 离线报表-每日用户行为
-- ------------------------------------------------
DROP TABLE IF EXISTS ads_daily_user_behavior;
CREATE TABLE ads_daily_user_behavior (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    total_pv BIGINT DEFAULT 0 COMMENT '总浏览量',
    total_uv BIGINT DEFAULT 0 COMMENT '总独立访客',
    bounce_rate DECIMAL(5,2) DEFAULT 0 COMMENT '跳出率(%)',
    avg_duration_seconds INT DEFAULT 0 COMMENT '平均停留时长(秒)',
    avg_pages_per_visit DECIMAL(5,2) DEFAULT 0 COMMENT '平均访问页数',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    UNIQUE KEY uk_stat_date (stat_date),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='每日用户行为报表';

-- ------------------------------------------------
-- 2.12 离线报表-每日商品销售
-- ------------------------------------------------
DROP TABLE IF EXISTS ads_daily_product_sales;
CREATE TABLE ads_daily_product_sales (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    product_id BIGINT NOT NULL COMMENT '商品ID',
    product_name VARCHAR(255) COMMENT '商品名称',
    category_id INT COMMENT '品类ID',
    category_name VARCHAR(100) COMMENT '品类名称',
    sales_count INT DEFAULT 0 COMMENT '销量',
    sales_amount DECIMAL(18,2) DEFAULT 0 COMMENT '销售额',
    refund_count INT DEFAULT 0 COMMENT '退款量',
    refund_rate DECIMAL(5,2) DEFAULT 0 COMMENT '退款率(%)',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    UNIQUE KEY uk_date_product (stat_date, product_id),
    INDEX idx_stat_date (stat_date),
    INDEX idx_category (category_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='每日商品销售报表';

-- ------------------------------------------------
-- 2.13 离线报表-用户留存分析
-- ------------------------------------------------
DROP TABLE IF EXISTS ads_user_retention;
CREATE TABLE ads_user_retention (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    cohort_date DATE NOT NULL COMMENT '同期群日期',
    period_days INT NOT NULL COMMENT '留存天数: 1/7/30',
    cohort_size BIGINT DEFAULT 0 COMMENT '初始用户数',
    retained_users BIGINT DEFAULT 0 COMMENT '留存用户数',
    retention_rate DECIMAL(5,2) DEFAULT 0 COMMENT '留存率(%)',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_stat_date (stat_date),
    INDEX idx_cohort (cohort_date),
    INDEX idx_period (period_days)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='用户留存分析表';

-- ------------------------------------------------
-- 2.14 离线报表-RFM用户分层
-- ------------------------------------------------
DROP TABLE IF EXISTS ads_rfm_user_segment;
CREATE TABLE ads_rfm_user_segment (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    stat_date DATE NOT NULL COMMENT '统计日期',
    user_id BIGINT NOT NULL COMMENT '用户ID',
    recency_days INT DEFAULT 0 COMMENT '最近消费距今天数',
    frequency_count INT DEFAULT 0 COMMENT '消费频次',
    monetary_amount DECIMAL(18,2) DEFAULT 0 COMMENT '消费金额',
    r_score VARCHAR(5) COMMENT 'R评分',
    f_score VARCHAR(5) COMMENT 'F评分',
    m_score VARCHAR(5) COMMENT 'M评分',
    rfm_score VARCHAR(10) COMMENT 'RFM综合评分',
    segment_name VARCHAR(50) COMMENT '分层名称',
    segment_value VARCHAR(20) COMMENT '分层值: 高/中/低',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    UNIQUE KEY uk_date_user (stat_date, user_id),
    INDEX idx_stat_date (stat_date),
    INDEX idx_segment (segment_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='RFM用户分层表';

-- ============================================================
-- 第三部分: business_db 业务数据库
-- ============================================================

USE business_db;

-- ------------------------------------------------
-- 3.1 用户表
-- ------------------------------------------------
DROP TABLE IF EXISTS sys_user;
CREATE TABLE sys_user (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    username VARCHAR(50) NOT NULL COMMENT '用户名',
    password_hash VARCHAR(255) NOT NULL COMMENT '密码哈希',
    email VARCHAR(100) COMMENT '邮箱',
    real_name VARCHAR(50) COMMENT '真实姓名',
    role_id INT NOT NULL COMMENT '角色ID',
    status TINYINT DEFAULT 1 COMMENT '状态: 0-禁用 1-启用',
    last_login_time TIMESTAMP NULL COMMENT '最后登录时间',
    last_login_ip VARCHAR(50) COMMENT '最后登录IP',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_username (username),
    INDEX idx_role (role_id),
    INDEX idx_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='系统用户表';

-- ------------------------------------------------
-- 3.2 角色表
-- ------------------------------------------------
DROP TABLE IF EXISTS sys_role;
CREATE TABLE sys_role (
    id INT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    role_code VARCHAR(50) NOT NULL COMMENT '角色代码',
    role_name VARCHAR(50) NOT NULL COMMENT '角色名称',
    permissions JSON COMMENT '权限列表',
    description VARCHAR(255) COMMENT '描述',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    UNIQUE KEY uk_role_code (role_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='系统角色表';

-- ------------------------------------------------
-- 3.3 权限表
-- ------------------------------------------------
DROP TABLE IF EXISTS sys_permission;
CREATE TABLE sys_permission (
    id INT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    perm_key VARCHAR(100) NOT NULL COMMENT '权限标识',
    perm_name VARCHAR(50) NOT NULL COMMENT '权限名称',
    perm_type VARCHAR(20) DEFAULT 'API' COMMENT '权限类型: API/MENU/BUTTON',
    resource_path VARCHAR(255) COMMENT '资源路径',
    description VARCHAR(255) COMMENT '描述',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    UNIQUE KEY uk_perm_key (perm_key),
    INDEX idx_perm_type (perm_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='系统权限表';

-- ------------------------------------------------
-- 3.4 用户角色关联表
-- ------------------------------------------------
DROP TABLE IF EXISTS sys_user_role;
CREATE TABLE sys_user_role (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    user_id BIGINT NOT NULL COMMENT '用户ID',
    role_id INT NOT NULL COMMENT '角色ID',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    UNIQUE KEY uk_user_role (user_id, role_id),
    INDEX idx_user (user_id),
    INDEX idx_role (role_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='用户角色关联表';

-- ------------------------------------------------
-- 3.5 审计日志表
-- ------------------------------------------------
DROP TABLE IF EXISTS sys_audit_log;
CREATE TABLE sys_audit_log (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    user_id BIGINT COMMENT '用户ID',
    username VARCHAR(50) COMMENT '用户名',
    action VARCHAR(50) NOT NULL COMMENT '操作类型',
    resource_type VARCHAR(50) COMMENT '资源类型',
    resource_id BIGINT COMMENT '资源ID',
    request_method VARCHAR(10) COMMENT '请求方法',
    request_path VARCHAR(255) COMMENT '请求路径',
    request_params TEXT COMMENT '请求参数',
    request_ip VARCHAR(50) COMMENT '请求IP',
    response_code INT COMMENT '响应码',
    error_message TEXT COMMENT '错误信息',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_user (user_id),
    INDEX idx_action (action),
    INDEX idx_created (created_at),
    INDEX idx_resource (resource_type, resource_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='审计日志表';

-- ------------------------------------------------
-- 3.6 推荐反馈表
-- ------------------------------------------------
DROP TABLE IF EXISTS recommendation_feedback;
CREATE TABLE recommendation_feedback (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    user_id BIGINT NOT NULL COMMENT '用户ID',
    product_id BIGINT NOT NULL COMMENT '商品ID',
    action VARCHAR(20) NOT NULL COMMENT '行为: click/ignore/add_cart/purchase',
    score DECIMAL(3,2) COMMENT '评分(可选)',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    INDEX idx_user (user_id),
    INDEX idx_product (product_id),
    INDEX idx_action (action),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='推荐反馈表';

-- ============================================================
-- 第四部分: embedding_db 向量数据库
-- ============================================================

USE embedding_db;

-- ------------------------------------------------
-- 4.1 推荐向量表 (ALS隐向量)
-- ------------------------------------------------
DROP TABLE IF EXISTS recommend_embedding;
CREATE TABLE recommend_embedding (
    id BIGINT PRIMARY KEY AUTO_INCREMENT COMMENT '主键ID',
    item_type VARCHAR(20) NOT NULL COMMENT '类型: user/product',
    item_id BIGINT NOT NULL COMMENT '用户ID或商品ID',
    embedding TEXT NOT NULL COMMENT '向量, 逗号分隔',
    update_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    UNIQUE KEY uk_item (item_type, item_id),
    INDEX idx_update_time (update_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='推荐向量表';

-- ============================================================
-- 第五部分: 初始化数据
-- ============================================================

USE business_db;

-- ------------------------------------------------
-- 5.1 初始化角色数据
-- ------------------------------------------------
INSERT INTO sys_role (role_code, role_name, permissions, description) VALUES
('SUPER_ADMIN', '超级管理员', '["*"]', '拥有系统所有权限'),
('DATA_ANALYST', '数据分析师', '["/api/v1/realtime/*", "/api/v1/offline/*", "/api/v1/recommend/*", "/api/v1/query/*"]', '可访问实时、离线、推荐、查询接口'),
('OPERATOR', '运营管理员', '["/api/v1/realtime/sales-summary", "/api/v1/realtime/hot-products", "/api/v1/offline/daily-report", "/api/v1/recommend/*"]', '可访问销售汇总、热销商品、日报、推荐接口'),
('GUEST', '普通用户', '["/api/v1/recommend/*"]', '仅可访问推荐接口');

-- ------------------------------------------------
-- 5.2 初始化权限数据
-- ------------------------------------------------
INSERT INTO sys_permission (perm_key, perm_name, perm_type, resource_path, description) VALUES
-- 认证权限
('auth:login', '用户登录', 'API', '/api/v1/auth/login', '用户登录'),
('auth:register', '用户注册', 'API', '/api/v1/auth/register', '用户注册'),
('auth:refresh', '刷新Token', 'API', '/api/v1/auth/refresh', '刷新访问令牌'),
-- 实时数据权限
('realtime:sales', '销售汇总查询', 'API', '/api/v1/realtime/sales-summary', '查询实时销售汇总'),
('realtime:hot-products', '热销商品查询', 'API', '/api/v1/realtime/hot-products', '查询热销商品排行'),
('realtime:category-pv', '品类PV查询', 'API', '/api/v1/realtime/category-pv', '查询品类浏览量'),
('realtime:category-uv', '品类UV查询', 'API', '/api/v1/realtime/category-uv', '查询品类独立访客'),
('realtime:user-activity', '用户活跃查询', 'API', '/api/v1/realtime/user-activity', '查询用户活跃度'),
('realtime:funnel', '转化漏斗查询', 'API', '/api/v1/realtime/funnel', '查询转化漏斗'),
('realtime:region', '区域销售查询', 'API', '/api/v1/realtime/region', '查询区域销售'),
-- 离线报表权限
('offline:daily-report', '日报查询', 'API', '/api/v1/offline/daily-report', '查询日报数据'),
('offline:user-retention', '用户留存查询', 'API', '/api/v1/offline/user-retention', '查询用户留存'),
('offline:rfm-analysis', 'RFM分析查询', 'API', '/api/v1/offline/rfm-analysis', '查询RFM分析'),
-- 推荐权限
('recommend:get', '获取推荐', 'API', '/api/v1/recommend', '获取商品推荐'),
('recommend:feedback', '推荐反馈', 'API', '/api/v1/recommend/feedback', '提交推荐反馈'),
-- 管理权限
('admin:users:list', '用户列表', 'API', '/api/v1/admin/users', '查询用户列表'),
('admin:users:create', '创建用户', 'API', '/api/v1/admin/users', '创建新用户'),
('admin:users:update', '更新用户', 'API', '/api/v1/admin/users/{id}', '更新用户信息'),
('admin:users:delete', '删除用户', 'API', '/api/v1/admin/users/{id}', '删除用户'),
('admin:roles:list', '角色列表', 'API', '/api/v1/admin/roles', '查询角色列表');

-- ------------------------------------------------
-- 5.3 初始化管理员账户 (密码: admin123)
-- 密码使用bcrypt加密
-- ------------------------------------------------
INSERT INTO sys_user (username, password_hash, email, real_name, role_id, status) VALUES
('admin', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYqYo5POEIK', 'admin@example.com', '系统管理员', 1, 1),
('analyst', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYqYo5POEIK', 'analyst@example.com', '数据分析师', 2, 1),
('operator', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYqYo5POEIK', 'operator@example.com', '运营管理员', 3, 1);

-- ============================================================
-- 第六部分: 存储过程
-- ============================================================

USE realtime_db;

-- ------------------------------------------------
-- 6.1 清理过期实时数据 (保留7天)
-- ------------------------------------------------
DROP PROCEDURE IF EXISTS p_cleanup_expired_realtime_data;
DELIMITER //
CREATE PROCEDURE p_cleanup_expired_realtime_data()
BEGIN
    DECLARE v_date DATE;
    SET v_date = DATE_SUB(CURDATE(), INTERVAL 7 DAY);

    DELETE FROM real_time_sales_summary WHERE window_end < v_date;
    DELETE FROM real_time_hot_products WHERE window_time < v_date;
    DELETE FROM real_time_category_pv WHERE window_time < v_date;
    DELETE FROM real_time_category_uv WHERE window_time < v_date;
    DELETE FROM real_time_user_activity WHERE window_time < v_date;
    DELETE FROM real_time_conversion_funnel WHERE window_time < v_date;
    DELETE FROM real_time_region_sales WHERE window_time < v_date;
    DELETE FROM real_time_channel_stats WHERE window_time < v_date;
END //
DELIMITER ;

-- ============================================================
-- 第七部分: 事件调度 (每天凌晨3点清理过期数据)
-- ============================================================

USE realtime_db;

SET GLOBAL event_scheduler = ON;

DROP EVENT IF EXISTS evt_cleanup_realtime_data;
CREATE EVENT evt_cleanup_realtime_data
ON SCHEDULE EVERY 1 DAY STARTS '2026-01-01 03:00:00'
DO CALL p_cleanup_expired_realtime_data();

-- ============================================================
-- 第八部分: 视图定义
-- ============================================================

USE realtime_db;

-- ------------------------------------------------
-- 8.1 实时销售汇总视图
-- ------------------------------------------------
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

-- ------------------------------------------------
-- 8.2 热销商品视图
-- ------------------------------------------------
DROP VIEW IF EXISTS v_hot_products;
CREATE VIEW v_hot_products AS
SELECT
    DATE_FORMAT(window_time, '%Y-%m-%d %H:%i') AS window_time,
    rank_num,
    product_id,
    product_name,
    category_name,
    sales_count,
    sales_amount
FROM real_time_hot_products
ORDER BY window_time DESC, rank_num ASC;

-- ------------------------------------------------
-- 8.3 品类汇总视图
-- ------------------------------------------------
DROP VIEW IF EXISTS v_category_summary;
CREATE VIEW v_category_summary AS
SELECT
    pv.window_time,
    pv.category_id,
    pv.category_name,
    pv.pv_count,
    COALESCE(uv.uv_count, 0) AS uv_count,
    ROUND(COALESCE(uv.uv_count, 0) / NULLIF(pv.pv_count, 0), 4) AS avg_pages_per_visit
FROM real_time_category_pv pv
LEFT JOIN real_time_category_uv uv
    ON pv.category_id = uv.category_id
    AND pv.window_time = uv.window_time
ORDER BY pv.window_time DESC;

USE business_db;

-- ------------------------------------------------
-- 8.4 用户角色视图
-- ------------------------------------------------
DROP VIEW IF EXISTS v_user_with_role;
CREATE VIEW v_user_with_role AS
SELECT
    u.id,
    u.username,
    u.email,
    u.real_name,
    u.status,
    u.last_login_time,
    u.last_login_ip,
    r.role_code,
    r.role_name
FROM sys_user u
LEFT JOIN sys_role r ON u.role_id = r.id;

-- ============================================================
-- 脚本执行完毕
-- ============================================================
