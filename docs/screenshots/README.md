# EDAP 面试展示截图

本目录保存管理后台和分析页面截图，用于简历附件、答辩 PPT 或项目说明。

| 文件 | 页面 | 访问地址 |
| --- | --- | --- |
| `01-dashboard.png` | 数据概览 | `http://127.0.0.1:3000/dashboard` |
| `02-business-analysis.png` | 经营分析看板 | `http://127.0.0.1:3000/analysis/business` |
| `03-ab-test-analysis.png` | A/B 实验分析 | `http://127.0.0.1:3000/analysis/ab-test` |
| `04-user-management.png` | 用户管理 | `http://127.0.0.1:3000/admin/users` |
| `05-ads-table-data.png` | ADS 表数据概览 | MySQL `realtime_db` |
| `06-spark-offline-log.png` | Spark 离线任务运行日志 | `logs/offline-2026-06-09.log` |
| `07-sql-analysis-case.png` | SQL 分析案例和执行结果 | `database/sql-analysis/01_gmv_trend_analysis.sql` |

重新生成截图：

```powershell
node D:\java_code\EDAP\scripts\capture-admin-screenshots.js
node D:\java_code\EDAP\scripts\capture-evidence-screenshots.js
```

运行前确认：

- Flask 后端已经启动：`http://127.0.0.1:5000/api/v1/health`
- Vue 管理前端已经启动：`http://127.0.0.1:3000`
- 管理员账号可登录：`admin / admin123`

生成证据截图前还需要确认：

- MySQL 服务可访问，账号为 `root / 123456`
- `logs/offline-2026-06-09.log` 已存在；如不存在，先运行 `scripts/run-daily-offline.ps1`
