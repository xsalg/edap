# Apache Flume 安装指南 (Windows)
# 【仅供测试使用】

# ==================== 第一步：下载 ====================
# 访问: https://flume.apache.org/download.html
# 下载: apache-flume-1.11.0-bin.tar.gz

# ==================== 第二步：解压 ====================
# 解压到 C:\flume (使用7-Zip或WinRAR)

# ==================== 第三步：配置环境变量 ====================

# 3.1 创建系统环境变量 FLUME_HOME
[System.Environment]::SetEnvironmentVariable("FLUME_HOME", "C:\flume", "Machine")

# 3.2 将 %FLUME_HOME%\bin 添加到 PATH
$currentPath = [System.Environment]::GetEnvironmentVariable("PATH", "Machine")
$newPath = "$currentPath;C:\flume\bin"
[System.Environment]::SetEnvironmentVariable("PATH", $newPath, "Machine")

# 3.3 刷新当前会话的环境变量
$env:FLUME_HOME = "C:\flume"
$env:PATH = "$env:PATH;C:\flume\bin"

# ==================== 第四步：验证安装 ====================
flume-ng version

# ==================== 第五步：配置Flume ====================
# 将项目中的 flume-config 文件夹复制到 C:\flume\conf\

# ==================== 第六步：启动Flume ====================

# 方案A：启动用户行为数据采集
cd C:\flume
.\bin\flume-ng agent `
  --name user-behavior-agent `
  --conf .\conf\flume-config `
  --conf-file .\conf\flume-config\flume-user-behavior.properties `
  -Dflume.root.logger=INFO,console

# 方案B：启动订单数据采集
.\bin\flume-ng agent `
  --name orders-agent `
  --conf .\conf\flume-config `
  --conf-file .\conf\flume-config\flume-orders.properties `
  -Dflume.root.logger=INFO,console

# 方案C：同时采集两个数据源
.\bin\flume-ng agent `
  --name all-data-agent `
  --conf .\conf\flume-config `
  --conf-file .\conf\flume-config\flume-all-in-one.properties `
  -Dflume.root.logger=INFO,console

# ==================== 注意事项 ====================
# 1. 确保JDK已安装 (Java 8或更高版本)
#    java -version

# 2. 确保Kafka已启动并创建对应主题:
#    kafka-topics.bat --create --topic user_behavior --bootstrap-server localhost:9092 --partitions 3 --replication-factor 1
#    kafka-topics.bat --create --topic orders --bootstrap-server localhost:9092 --partitions 3 --replication-factor 1

# 3. 将模拟数据文件放到指定目录:
#    copy data\user_behavior.json C:\flume\data\
#    copy data\orders.json C:\flume\data\

# ==================== 依赖检查 ====================
Write-Host "`n=== 依赖检查 ===" -ForegroundColor Cyan

# 检查Java
try {
    $javaVersion = java -version 2>&1 | Select-Object -First 1
    Write-Host "Java: $javaVersion" -ForegroundColor Green
} catch {
    Write-Host "Java: 未安装" -ForegroundColor Red
}

# 检查Kafka
try {
    $kafkaVersion = kafka-topics.bat --version 2>&1 | Select-Object -First 1
    Write-Host "Kafka: $kafkaVersion" -ForegroundColor Green
} catch {
    Write-Host "Kafka: 未安装或未配置" -ForegroundColor Red
}

# 检查Flume
try {
    $flumeVersion = flume-ng version 2>&1 | Select-Object -First 1
    Write-Host "Flume: 已安装" -ForegroundColor Green
} catch {
    Write-Host "Flume: 未安装" -ForegroundColor Red
}