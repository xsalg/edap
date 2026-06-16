# 电商实时数据分析与智能推荐平台

> `docs` 目录总览。本文已按当前代码实现重新对齐，适合作为答辩、交接和排障时的总入口。

## 1. 项目当前主链路

当前项目已经跑通的主链路是：

```text
Linux JSON 文件
-> Flume spooldir 采集
-> Kafka(topic: user_action, orders)
-> Spark Streaming 实时分析
-> MySQL(realtime_db 明细表 + 实时结果表)
-> Spark Offline 离线分析
-> MySQL ADS 报表
-> Flask API
-> Vue 管理后台 / Vue 数据大屏
```

说明：

- 当前文档以“已实现、可运行的链路”为准。
- `user_action` 和 `orders` 是当前实际使用的两个 Kafka Topic，不是 `user_behavior`。
- 大屏和后台当前都通过 REST 接口取数，未使用 WebSocket、Socket.IO 或 SSE。

## 2. 四部分功能对照

### 2.1 数据采集

代码位置：

- `flume-config/flume-all-in-one.properties`
- `data-generator/generate_flume_stream.py`
- `data-generator/generate_mock_data.py`
- `data-generator/send_verified_messages.py`

当前能力：

| 项目 | 当前实现 |
| --- | --- |
| 输入数据 | `user_action.json`、`orders.json` |
| Flume 采集目录 | `/export/data/mock_data_BD2/flume_user_action`、`/export/data/mock_data_BD2/flume_orders` |
| Kafka Topic | `user_action`、`orders` |
| 采集方式 | Flume `spooldir` 监听新文件，消费后标记 `.COMPLETED` |
| 演示方式 | 可通过复制 JSON 文件到 Flume 目录，或直接用脚本持续生成/直发 Kafka |

### 2.2 数据分析

代码位置：

- `edap-data-analysis/src/main/scala/com/edap/streaming`
- `edap-data-analysis/src/main/scala/com/edap/offline`
- `edap-data-analysis/src/main/scala/com/edap/ml`

当前能力：

| 模块 | 当前实现 |
| --- | --- |
| 实时分析入口 | `StreamingApp.scala` |
| 实时结果 | 销售汇总、热销商品、品类 PV/UV、用户活跃、转化漏斗、区域销售、渠道/设备统计 |
| 实时明细沉淀 | `dwd_user_behavior_detail`、`dwd_order_detail` |
| 离线分析入口 | `OfflineApp.scala` |
| 离线任务 | `DailyReportJob`、`RetentionJob`、`RFMSegmentJob`、`ForecastJob`、`RealtimeBackfillJob` |
| 扩展能力 | `AssociationAnalysisJob`、`ETLPipeline`、ALS 训练相关类已保留，但不属于当前前台主展示链路 |

补充说明：

- 当前离线报表主要基于 MySQL 中的 DWD 明细表和实时结果表继续加工。
- `application.conf` 中保留了 HDFS 相关配置，主要用于 checkpoint/扩展数仓路径；当前答辩主链路仍以 MySQL 落表结果为核心。

### 2.3 后端

代码位置：

- `edap-backend/app/api/v1`
- `edap-backend/app/__init__.py`

当前能力：

| 模块 | 路由前缀 | 当前实现 |
| --- | --- | --- |
| 认证 | `/api/v1/auth` | `login`、`register`、`refresh`、`me`、`change-password` |
| 实时分析 | `/api/v1/realtime` | `sales-summary`、`hot-products`、`category-stats`、`user-activity`、`conversion-funnel`、`region-sales`、`channel-stats`、`order-status`、`payment-methods` |
| 离线分析 | `/api/v1/offline` | `daily-report`、`user-retention`、`rfm-analysis`、`product-sales`、`sales-forecast`、`query/condition` |
| 管理 | `/api/v1/admin` | 用户列表/新增/修改/删除、角色列表、审计日志 |
| 推荐 | `/api/v1/recommendations` | 按 `userId` 或 `productId` 查询推荐、反馈记录、向量缓存刷新 |
| 健康检查 | `/api/v1/health` | 服务健康状态 |

关键事实：

- 当前没有实现 `POST /api/v1/auth/logout`。
- `query/condition` 当前是 `POST /api/v1/offline/query/condition`，不是 GET。
- 推荐接口已实现，但管理后台当前没有独立的推荐页面。

### 2.4 前端

代码位置：

- `edap-vue-admin/src`
- `edap-vue-dashboard/src`

当前能力：

`edap-vue-admin` 管理后台页面：

- 登录页 `Login.vue`
- 数据概览 `dashboard/Index.vue`
- 实时监控 `realtime/Index.vue`
- 大屏入口页 `screen/OfflineScreen.vue`
- 离线报表
  - `DailyReport.vue`
  - `UserRetention.vue`
  - `RFMAnalysis.vue`
  - `ProductSales.vue`
  - `SalesForecast.vue`
- 系统管理
  - `UserManagement.vue`
  - `AuditLogs.vue`

`edap-vue-dashboard` 独立大屏：

- `Dashboard.vue`
- 支持 `?view=realtime` 和 `?view=offline`
- 当前通过定时轮询接口刷新数据

边界说明：

- 前端已有“角色接口”调用封装，但当前后台没有独立“角色管理页面”。
- `/screen` 页面是大屏入口页，本身不承载图表，点击后会打开独立大屏应用。

## 3. 当前文档修正重点

这次已统一按下面规则对齐：

- 统一使用 `user_action`、`orders`
- 去掉不存在的 WebSocket/Socket.IO/SSE 实时推送描述
- 后端接口表按蓝图实际代码更新
- 前端页面清单按当前路由和视图文件更新
- 将“已实现能力”和“预留/扩展能力”分开描述

## 4. 推荐阅读顺序

如果你现在是为了答辩或继续完善项目，建议按这个顺序看：

1. [项目启动运行手册.md](./项目启动运行手册.md)
2. [项目学习手册.md](./项目学习手册.md)
3. [详细设计说明书.md](./详细设计说明书.md)
4. [C4架构文档-Mermaid.md](./C4架构文档-Mermaid.md)
5. [业务需求文档.md](./业务需求文档.md)

## 5. 各文档用途

| 文档 | 用途 |
| --- | --- |
| `README.md` | 总览与实现对照 |
| `项目启动运行手册.md` | 启动、联调、演示 |
| `项目学习手册.md` | 按四部分理解整个项目 |
| `详细设计说明书.md` | 模块边界、输入输出、表与接口设计 |
| `C4架构文档-Mermaid.md` | 架构图与模块关系 |
| `业务需求文档.md` | 需求范围、已实现与扩展方向 |
| `文档使用说明书.md` | 如何快速找到对应文档 |

## 6. 一句话版本

现在这套项目文档已经按“数据采集、数据分析、后端、前端”四部分重新对齐到当前代码实现，后续新增功能时优先同步更新 `README.md`、`详细设计说明书.md` 和 `C4架构文档-Mermaid.md`。
