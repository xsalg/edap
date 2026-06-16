# EDAP Toolkit

统一入口脚本：

`D:\java_code\EDAP\scripts\edap-toolkit.ps1`

## 常用命令

初始化库表：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action init-db
```

恢复管理员密码：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action reset-admin
```

启动前后端：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action start-services
```

停止当前项目服务：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action stop-services
```

重置当前运行态（停止服务并清理运行日志）：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action reset-runtime
```

重启实时流：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action restart-streaming
```

发送一小批验证消息：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action send-sample
```

生成一批新的本地 JSON 明细数据：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action generate-batch -AllCount 5000 -Seed 20260518
```

把本地 JSON 明细直接导入 DWD 明细表：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action load-dwd-batch
```

用 DWD 数据回填实时表（让大屏更饱满）：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action backfill-realtime -StartDate 2026-05-18
```

发送 `data-generator/data` 下的整批消息：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action send-batch
```

清理已知脏窗口：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action clean-bad-windows
```

重跑离线任务：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action rerun-offline -StartDate 2026-05-17
```

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action rerun-offline -StartDate 2026-05-17 -EndDate 2026-05-18
```

运行单日离线任务并写入日志：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\run-daily-offline.ps1 -StatDate 2026-06-09
```

每天凌晨 1 点定时运行昨日离线任务的 Windows 任务计划示例：

```powershell
schtasks /Create /TN "EDAP Daily Offline" /SC DAILY /ST 01:00 /TR "powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\run-daily-offline.ps1" /F
```

接口验收：

```powershell
powershell -ExecutionPolicy Bypass -File D:\java_code\EDAP\scripts\edap-toolkit.ps1 -Action verify
```

## 推荐顺序

首次初始化：

1. `init-db`
2. `reset-admin`
3. `start-services`
4. `restart-streaming`
5. `send-sample`
6. `rerun-offline -StartDate 2026-05-17`
7. `verify`

日常重跑：

1. `restart-streaming`
2. `generate-batch -AllCount 5000 -Seed 20260518`
3. `load-dwd-batch`
4. `rerun-offline -StartDate <开始日期> -EndDate <结束日期>`
5. `verify`

说明：

`send-batch` 适合小规模 Kafka 联调；
如果只是想把离线报表快速打到可演示状态，优先使用 `load-dwd-batch`。

需要从“干净运行态”重新开始时：

1. `reset-runtime`
2. `start-services`
3. `restart-streaming`
4. `send-sample` 或 `send-batch`
5. `rerun-offline`
6. `verify`
