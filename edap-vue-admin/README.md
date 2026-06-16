# EDAP Vue Admin

电商实时数据分析与智能推荐平台 - Vue 管理后台

## 技术栈

- Vue 3.x
- Vue Router 4.x
- Pinia (状态管理)
- Element Plus (UI组件库)
- Axios (HTTP客户端)
- ECharts (图表库)
- dayjs (日期处理)

## 项目结构

```
edap-vue-admin/
├── src/
│   ├── api/
│   │   └── index.js         # API客户端封装
│   ├── router/
│   │   └── index.js         # 路由配置
│   ├── views/
│   │   ├── Login.vue        # 登录页面
│   │   ├── Layout.vue       # 主布局组件
│   │   ├── dashboard/       # 数据概览
│   │   │   └── Index.vue
│   │   ├── realtime/        # 实时监控
│   │   │   └── Index.vue
│   │   ├── offline/         # 离线报表
│   │   │   ├── DailyReport.vue
│   │   │   ├── UserRetention.vue
│   │   │   ├── RfmAnalysis.vue
│   │   │   ├── ProductSales.vue
│   │   │   └── SalesForecast.vue
│   │   └── admin/           # 系统管理
│   │       ├── UserManagement.vue
│   │       └── AuditLogs.vue
│   ├── App.vue              # 根组件
│   ├── main.js             # 入口文件
│   └── styles/
│       └── main.scss       # 全局样式
├── package.json
├── vite.config.js          # Vite配置
├── index.html
└── README.md
```

## 快速开始

### 安装依赖

```bash
npm install
```

### 启动开发服务器

```bash
npm run dev
```

访问 `http://localhost:3000`

### 构建生产版本

```bash
npm run build
```

## 页面说明

### 登录页 (Login.vue)
- 用户名密码登录
- 表单验证
- JWT Token存储

### 主布局 (Layout.vue)
- 左侧导航菜单
- 顶部header（用户名、退出）
- 动态路由菜单

### 数据概览 (dashboard/Index.vue)
- 核心指标卡片（销售额、订单数、用户数）
- 销售趋势图
- 类目占比饼图
- 实时数据表格

### 实时监控 (realtime/Index.vue)
- 实时销售数据
- 热销商品排行
- 用户活动监控
- 转化漏斗图

### 离线报表 (offline/*.vue)
- **DailyReport**: 每日数据汇总报表
- **UserRetention**: 用户留存分析
- **RfmAnalysis**: RFM用户分群
- **ProductSales**: 商品销售排行
- **SalesForecast**: 销售预测图表

### 系统管理 (admin/*.vue)
- **UserManagement**: 用户CRUD操作
- **AuditLogs**: 操作审计日志

## 路由权限

| 角色 | 可访问页面 |
|------|----------|
| 1 (超级管理员) | 所有页面 |
| 2 (数据分析师) | dashboard, realtime, offline |
| 3 (运营人员) | dashboard, realtime |
| 4 (访客) | dashboard |