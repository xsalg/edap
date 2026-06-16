# EDAP Data Analysis Platform

电商实时数据分析与智能推荐平台 - Spark 数据分析模块

## 技术栈

- Scala 2.13.10
- Spark 3.3.1
- Kafka 3.3.1
- Maven 3.9.0
- JDK 1.8

## 项目结构

```
edap-data-analysis/
├── pom.xml
└── src/main/
    ├── scala/com/edap/
    │   ├── AppConfig.scala              # 配置类
    │   ├── streaming/                   # 实时流处理模块
    │   │   ├── StreamingApp.scala      # 流处理入口
    │   │   ├── KafkaConnector.scala    # Kafka连接器
    │   │   ├── processor/
    │   │   │   └── RealtimeDataProcessor.scala  # 实时数据处理器
    │   │   ├── aggregator/
    │   │   │   ├── SalesAggregator.scala        # 销售聚合器
    │   │   │   ├── ProductAggregator.scala      # 商品聚合器
    │   │   │   ├── CategoryAggregator.scala      # 类目聚合器
    │   │   │   └── UserActivityAggregator.scala # 用户活动聚合器
    │   │   ├── cleanser/
    │   │   │   └── DataCleanser.scala          # 数据清洗
    │   │   ├── validator/
    │   │   │   └── DataValidator.scala          # 数据校验
    │   │   ├── sink/
    │   │   │   └── MySQLSink.scala             # MySQL数据写入
    │   │   └── window/
    │   │       └── WindowManager.scala         # 窗口管理
    │   ├── offline/                      # 离线分析模块
    │   │   ├── OfflineApp.scala         # 离线处理入口
    │   │   ├── jobs/
    │   │   │   ├── DailyReportJob.scala        # 日报任务
    │   │   │   ├── RetentionJob.scala          # 留存分析任务
    │   │   │   ├── RFMSegmentJob.scala         # RFM分群任务
    │   │   │   ├── ForecastJob.scala           # 销售预测任务
    │   │   │   └── AssociationAnalysisJob.scala # 关联分析任务
    │   │   └── pipeline/
    │   │       └── ETLPipeline.scala           # ETL流水线
    │   ├── ml/                          # 机器学习模块
    │   │   ├── ALSTrainer.scala         # ALS训练器
    │   │   ├── ALSTrainingApp.scala     # 训练入口
    │   │   ├── ModelEvaluator.scala     # 模型评估
    │   │   └── VectorExporter.scala     # 向量导出
    │   ├── etl/                        # ETL模块
    │   │   └── DailyETLApp.scala       # 每日ETL任务
    │   ├── util/                       # 工具类
    │   │   ├── DataFrameUtils.scala
    │   │   └── MySQLUtils.scala
    │   └── test/                       # 测试代码
    │       ├── StreamingTest.scala
    │       ├── OfflineTest.scala
    │       ├── MLTest.scala
    │       └── UtilAndIntegrationTest.scala
    └── resources/
        ├── application.conf            # 配置文件
        └── log4j.properties           # 日志配置
```

## 模块说明

### streaming - 实时流处理模块
负责从Kafka消费用户行为数据，实时计算各项业务指标：
- **SalesAggregator**: 实时销售数据聚合
- **ProductAggregator**: 热销商品排行统计
- **CategoryAggregator**: 类目访问统计
- **UserActivityAggregator**: 用户活跃度统计
- **RealtimeDataProcessor**: 核心数据处理器
- **DataCleanser**: 数据清洗
- **DataValidator**: 数据校验
- **MySQLSink**: 计算结果写入MySQL
- **WindowManager**: 滑动窗口管理

### offline - 离线分析模块
基于Spark SQL进行批量数据分析：
- **DailyReportJob**: 生成用户行为日报
- **RetentionJob**: 用户留存分析
- **RFMSegmentJob**: RFM商品分群
- **ForecastJob**: 销售预测
- **AssociationAnalysisJob**: 商品关联分析
- **ETLPipeline**: 数据清洗转换流水线

### ml - 机器学习模块
基于Spark MLlib实现推荐系统：
- **ALSTrainer**: ALS协同过滤训练
- **ALSTrainingApp**: 训练入口程序
- **ModelEvaluator**: 模型评估指标计算
- **VectorExporter**: 用户/商品向量导出

## 构建

```bash
mvn clean package
```

## 运行

### 实时流处理
```bash
spark-submit \
  --master local[*] \
  --class com.edap.streaming.StreamingApp \
  target/edap-data-analysis-1.0.0.jar
```

### 离线日报ETL
```bash
spark-submit \
  --master local[*] \
  --class com.edap.etl.DailyETLApp \
  target/edap-data-analysis-1.0.0.jar \
  2026-05-09
```

### ALS模型训练
```bash
spark-submit \
  --master local[*] \
  --class com.edap.ml.ALSTrainingApp \
  target/edap-data-analysis-1.0.0.jar \
  /warehouse/dwd/user_interaction
```

## 配置

编辑 `src/main/resources/application.conf` 修改:
- Kafka连接地址 (bootstrap.servers)
- MySQL连接信息 (host, port, database, username, password)
- Redis连接信息 (host, port)
- JWT密钥配置 (secret.key)
- HDFS路径配置 (hdfs.path)
