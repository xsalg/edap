# 电商实时数据分析与智能推荐平台 - C4 架构文档

> 本文按当前代码实现重绘 C4 视图，重点反映真实存在的容器、组件和调用关系。

## 1. 系统上下文图

```mermaid
flowchart LR
    user["答辩/运营/开发使用者"]
    linux["Linux 采集环境"]
    edap["EDAP 平台"]
    mysql["MySQL"]

    user -->|"访问后台与大屏"| edap
    linux -->|"提供 JSON 文件"| edap
    edap -->|"写入/读取分析结果"| mysql
```

说明：

- 使用者主要通过管理后台和大屏查看结果。
- Linux 环境主要承担 Flume 与 Kafka 的采集职责。
- 平台核心结果目前主要读写 MySQL。

## 2. 容器图

```mermaid
flowchart TB
    subgraph Linux["Linux 采集侧"]
        files["JSON 文件\nuser_action / orders"]
        flume["Flume spooldir"]
        kafka["Kafka\nuser_action, orders"]
        files --> flume --> kafka
    end

    subgraph Compute["分析与服务侧"]
        streaming["Spark Streaming"]
        offline["Spark Offline"]
        flask["Flask API"]
        admin["Vue Admin"]
        dashboard["Vue Dashboard"]
    end

    subgraph Storage["存储侧"]
        realtime["MySQL realtime_db"]
        business["MySQL business_db"]
        embedding["MySQL embedding_db"]
        hdfs["HDFS（预留/扩展）"]
    end

    kafka --> streaming
    streaming --> realtime
    streaming --> hdfs
    realtime --> offline
    offline --> realtime
    offline --> hdfs

    flask --> realtime
    flask --> business
    flask --> embedding

    admin -->|"REST API"| flask
    dashboard -->|"REST 轮询"| flask
```

关键点：

- 当前前端通过 REST 接口访问 Flask。
- Dashboard 是轮询刷新，不是 WebSocket。
- HDFS 配置和能力保留，但当前主展示链路围绕 MySQL 结果展开。

## 3. 组件图

### 3.1 数据采集组件

```mermaid
flowchart LR
    source1["flume_user_action 目录"] --> flume1["Flume Source 1"]
    source2["flume_orders 目录"] --> flume2["Flume Source 2"]
    flume1 --> topic1["Kafka Topic: user_action"]
    flume2 --> topic2["Kafka Topic: orders"]
```

### 3.2 实时分析组件

```mermaid
flowchart TB
    kafka["Kafka 输入"]
    app["StreamingApp"]
    validate["DataValidator"]
    clean["DataCleanser"]
    process["RealtimeDataProcessor"]
    sink["MySQLSink"]

    sales["销售汇总"]
    product["热销商品"]
    category["品类 PV/UV"]
    activity["用户活跃"]
    funnel["转化漏斗"]
    region["区域销售"]
    channel["渠道/设备统计"]
    dwd["DWD 明细沉淀"]

    kafka --> app --> validate --> clean --> process
    process --> sales --> sink
    process --> product --> sink
    process --> category --> sink
    process --> activity --> sink
    process --> funnel --> sink
    process --> region --> sink
    process --> channel --> sink
    process --> dwd --> sink
```

### 3.3 离线分析组件

```mermaid
flowchart TB
    dwd["DWD 明细表 / 实时结果表"]
    offline["OfflineApp"]
    daily["DailyReportJob"]
    retention["RetentionJob"]
    rfm["RFMSegmentJob"]
    forecast["ForecastJob"]
    backfill["RealtimeBackfillJob"]
    ads["ADS 报表表"]

    dwd --> offline
    offline --> daily --> ads
    offline --> retention --> ads
    offline --> rfm --> ads
    offline --> forecast --> ads
    offline --> backfill --> ads
```

### 3.4 后端组件

```mermaid
flowchart TB
    app["Flask App"]
    auth["auth.py"]
    realtime["realtime.py"]
    offline["offline.py"]
    admin["admin.py"]
    rec["recommendation.py"]

    auth --> authApi["登录 / 注册 / 刷新 / 当前用户 / 改密"]
    realtime --> realtimeApi["实时指标接口"]
    offline --> offlineApi["日报 / 留存 / RFM / 商品销售 / 预测 / 条件查询"]
    admin --> adminApi["用户管理 / 角色列表 / 审计日志"]
    rec --> recApi["个性化推荐 / 相似商品 / 反馈 / 刷新缓存"]

    app --> auth
    app --> realtime
    app --> offline
    app --> admin
    app --> rec
```

### 3.5 前端组件

```mermaid
flowchart TB
    subgraph Admin["edap-vue-admin"]
        login["登录页"]
        overview["数据概览"]
        realtime["实时监控"]
        screen["大屏入口页"]
        offline["离线报表页"]
        userMgmt["用户管理"]
        audit["审计日志"]
        api["Axios API 封装"]
    end

    subgraph Dashboard["edap-vue-dashboard"]
        screenView["Dashboard.vue\nrealtime/offline"]
        poll["定时轮询"]
    end

    login --> api
    overview --> api
    realtime --> api
    screen --> screenView
    offline --> api
    userMgmt --> api
    audit --> api
    screenView --> poll --> api
```

## 4. 代码视图

### 4.1 后端蓝图与接口关系

```mermaid
classDiagram
    class FlaskApp {
        +register auth blueprint
        +register realtime blueprint
        +register offline blueprint
        +register admin blueprint
        +register recommendation blueprint
        +health_check()
    }

    class AuthBlueprint
    class RealtimeBlueprint
    class OfflineBlueprint
    class AdminBlueprint
    class RecommendationBlueprint

    FlaskApp --> AuthBlueprint
    FlaskApp --> RealtimeBlueprint
    FlaskApp --> OfflineBlueprint
    FlaskApp --> AdminBlueprint
    FlaskApp --> RecommendationBlueprint
```

### 4.2 前后端交互视图

```mermaid
sequenceDiagram
    participant U as 用户
    participant A as Vue Admin / Dashboard
    participant F as Flask API
    participant M as MySQL

    U->>A: 打开后台或大屏
    A->>F: 发起登录或数据请求
    F->>M: 查询实时/离线结果
    M-->>F: 返回结果
    F-->>A: JSON 响应
    A-->>U: 图表或表格展示
```

## 5. 当前架构边界

当前文档明确不再描述以下“未在主链路中落地”的旧内容：

- WebSocket 实时推送
- Socket.IO 服务端与客户端
- SSE 客户端
- `user_behavior` Topic
- 独立角色管理页面

当前文档保留但单独标记为扩展能力的内容：

- HDFS 数仓路径
- ALS 训练与向量导出
- 关联分析任务

## 6. 结论

四部分与代码目录的对应关系如下：

- 数据采集：`flume-config`、`data-generator`
- 数据分析：`edap-data-analysis`
- 后端：`edap-backend`
- 前端：`edap-vue-admin`、`edap-vue-dashboard`

后续新增实际功能时，优先同步修改本文件中的容器图和组件图。
