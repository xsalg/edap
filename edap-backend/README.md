# EDAP Backend

电商实时数据分析与智能推荐平台 - Flask 后端服务

## 技术栈

- Python 3.12
- Flask 3.12
- Flask-CORS (跨域支持)
- PyJWT (JWT认证)
- PyMySQL (MySQL连接)
- Redis (缓存)

## 项目结构

```
edap-backend/
├── app/
│   ├── __init__.py
│   ├── api/v1/              # RESTful API
│   │   ├── __init__.py
│   │   ├── auth.py          # 认证接口
│   │   ├── realtime.py      # 实时数据接口
│   │   ├── offline.py       # 离线报表接口
│   │   ├── admin.py         # 管理接口
│   │   └── recommendation.py # 推荐接口
│   ├── models/              # 数据模型
│   │   ├── __init__.py
│   │   └── user.py          # 用户模型
│   ├── services/            # 业务服务
│   │   ├── __init__.py
│   │   ├── auth_service.py   # 认证服务
│   │   ├── data_service.py  # 数据服务
│   │   └── recommendation_service.py # 推荐服务
│   └── utils/               # 工具类
│       ├── __init__.py
│       ├── response_util.py # 响应工具
│       └── validator.py     # 验证工具
├── config.py                # 配置文件
├── main.py                  # 应用入口
└── requirements.txt         # Python依赖
```

## 快速开始

### 安装依赖

```bash
pip install -r requirements.txt
```

### 启动服务

```bash
python main.py
```

服务将在 `http://localhost:5000` 启动

## API 接口

### 认证接口 `/api/v1/auth`

| 方法 | 路径 | 描述 |
|------|------|------|
| POST | /login | 用户登录 |
| POST | /register | 用户注册 |
| POST | /logout | 退出登录 |
| GET | /me | 获取当前用户信息 |
| POST | /change-password | 修改密码 |

### 实时数据接口 `/api/v1/realtime`

| 方法 | 路径 | 描述 |
|------|------|------|
| GET | /sales-summary | 销售汇总 |
| GET | /hot-products | 热销商品排行 |
| GET | /category-stats | 类目统计 |
| GET | /user-activity | 用户活动 |
| GET | /conversion-funnel | 转化漏斗 |
| GET | /region-sales | 区域销售 |
| GET | /channel-stats | 渠道统计 |
| GET | /order-status | 当前销售窗口订单状态分布 |
| GET | /payment-methods | 当前销售窗口支付方式占比 |

### 离线报表接口 `/api/v1/offline`

| 方法 | 路径 | 描述 |
|------|------|------|
| GET | /daily-report | 日报 |
| GET | /user-retention | 用户留存 |
| GET | /rfm-analysis | RFM分析 |
| GET | /product-sales | 商品销售 |
| GET | /sales-forecast | 销售预测 |
| GET | /query/condition | 离线条件查询 |

### 推荐接口 `/api/v1/recommendations`

| 方法 | 路径 | 描述 |
|------|------|------|
| GET | ?userId={id} | 用户个性化推荐 |
| GET | ?productId={id} | 商品相似推荐 |
| POST | /feedback | 推荐反馈 |
| POST | /refresh | 刷新推荐向量缓存 |

### 管理接口 `/api/v1/admin`

| 方法 | 路径 | 描述 |
|------|------|------|
| GET | /users | 用户列表 |
| POST | /users | 创建用户 |
| PUT | /users/{id} | 更新用户 |
| DELETE | /users/{id} | 删除用户 |
| GET | /roles | 角色列表 |
| GET | /audit-logs | 审计日志 |

## 配置

编辑 `config.py` 修改以下配置：

```python
# MySQL数据库配置
MYSQL_HOST = "localhost"
MYSQL_PORT = "3306"
MYSQL_USER = "root"
MYSQL_PASSWORD = "123456"
MYSQL_DB_REALTIME = "realtime_db"
MYSQL_DB_BUSINESS = "business_db"
MYSQL_DB_EMBEDDING = "embedding_db"

# Redis配置
REDIS_HOST = "node1"
REDIS_PORT = 6379

# JWT配置
SECRET_KEY = "your-secret-key"
JWT_ACCESS_TOKEN_EXPIRES = 7200      # 2小时
JWT_REFRESH_TOKEN_EXPIRES = 2592000  # 30天

# Flask配置
FLASK_HOST = "0.0.0.0"
FLASK_PORT = 5000
```
