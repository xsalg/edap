"""
Flask应用配置模块
提供数据库、Redis、JWT等配置
"""
import os
from datetime import timedelta

class Config:
    # Flask密钥配置
    SECRET_KEY = os.environ.get('SECRET_KEY', 'dev-secret-key-change-in-production')
    JWT_SECRET_KEY = os.environ.get('JWT_SECRET_KEY', 'jwt-secret-key-change-in-production')

    # JWT Token过期时间配置
    JWT_ACCESS_TOKEN_EXPIRES = timedelta(hours=2)      # 访问令牌2小时过期
    JWT_REFRESH_TOKEN_EXPIRES = timedelta(days=30)     # 刷新令牌30天过期

    # MySQL数据库配置
    MYSQL_HOST = os.environ.get('MYSQL_HOST', 'localhost')
    MYSQL_PORT = os.environ.get('MYSQL_PORT', '3306')
    MYSQL_USER = os.environ.get('MYSQL_USER', 'root')
    MYSQL_PASSWORD = os.environ.get('MYSQL_PASSWORD', '123456')
    MYSQL_DB_REALTIME = os.environ.get('MYSQL_DB_REALTIME', 'realtime_db')      # 实时数据库
    MYSQL_DB_BUSINESS = os.environ.get('MYSQL_DB_BUSINESS', 'business_db')      # 业务数据库
    MYSQL_DB_EMBEDDING = os.environ.get('MYSQL_DB_EMBEDDING', 'embedding_db')  # 向量数据库

    # SQLAlchemy数据库连接配置
    SQLALCHEMY_DATABASE_URI = f'mysql+pymysql://{MYSQL_USER}:{MYSQL_PASSWORD}@{MYSQL_HOST}:{MYSQL_PORT}/{MYSQL_DB_BUSINESS}'
    SQLALCHEMY_TRACK_MODIFICATIONS = False    # 禁用修改追踪，避免内存警告
    SQLALCHEMY_ECHO = False                  # 关闭SQL日志输出

    # Redis缓存配置
    REDIS_HOST = os.environ.get('REDIS_HOST', 'node1')
    REDIS_PORT = int(os.environ.get('REDIS_PORT', 6379))
    REDIS_DB = int(os.environ.get('REDIS_DB', 0))

    # 缓存配置
    CACHE_TYPE = 'simple'                    # 使用简单内存缓存
    CACHE_DEFAULT_TIMEOUT = 600              # 缓存默认超时时间(秒)

    # API限流配置
    RATELIMIT_DEFAULT = "100/minute"         # 默认每分钟100次请求
    RATELIMIT_STORAGE_URL = "memory://"       # 限流计数存储位置
