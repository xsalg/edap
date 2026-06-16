import { createRouter, createWebHistory } from 'vue-router'
import { ElMessage } from 'element-plus'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('../views/Login.vue'),
    meta: { title: '登录', requiresAuth: false }
  },
  {
    path: '/',
    component: () => import('../views/Layout.vue'),
    redirect: '/dashboard',
    meta: { requiresAuth: true },
    children: [
      {
        path: '/dashboard',
        name: 'Dashboard',
        component: () => import('../views/dashboard/Index.vue'),
        meta: { title: '数据概览', roles: [1, 2, 3, 4] }
      },
      {
        path: '/realtime',
        name: 'Realtime',
        component: () => import('../views/realtime/Index.vue'),
        meta: { title: '实时监控', roles: [1, 2, 3] }
      },
      {
        path: '/screen',
        name: 'ScreenOverview',
        component: () => import('../views/screen/OfflineScreen.vue'),
        meta: { title: '数据大屏', roles: [1, 2, 3] }
      },
      {
        path: '/analysis/business',
        name: 'BusinessAnalysis',
        component: () => import('../views/analysis/BusinessAnalysis.vue'),
        meta: { title: '经营分析', roles: [1, 2, 3] }
      },
      {
        path: '/analysis/ab-test',
        name: 'ABTestAnalysis',
        component: () => import('../views/analysis/ABTestAnalysis.vue'),
        meta: { title: 'A/B 实验分析', roles: [1, 2, 3] }
      },
      {
        path: '/offline/daily-report',
        name: 'DailyReport',
        component: () => import('../views/offline/DailyReport.vue'),
        meta: { title: '用户行为日报', roles: [1, 2, 3] }
      },
      {
        path: '/offline/user-retention',
        name: 'UserRetention',
        component: () => import('../views/offline/UserRetention.vue'),
        meta: { title: '用户留存分析', roles: [1, 2, 3] }
      },
      {
        path: '/offline/rfm-analysis',
        name: 'RfmAnalysis',
        component: () => import('../views/offline/RFMAnalysis.vue'),
        meta: { title: 'RFM商品分群', roles: [1, 2, 3] }
      },
      {
        path: '/offline/product-sales',
        name: 'ProductSales',
        component: () => import('../views/offline/ProductSales.vue'),
        meta: { title: '商品销售报表', roles: [1, 2, 3] }
      },
      {
        path: '/offline/sales-forecast',
        name: 'SalesForecast',
        component: () => import('../views/offline/SalesForecast.vue'),
        meta: { title: '销售预测', roles: [1, 2, 3] }
      },
      {
        path: '/admin/users',
        name: 'UserManagement',
        component: () => import('../views/admin/UserManagement.vue'),
        meta: { title: '用户管理', roles: [1] }
      },
      {
        path: '/admin/audit-logs',
        name: 'AuditLogs',
        component: () => import('../views/admin/AuditLogs.vue'),
        meta: { title: '审计日志', roles: [1] }
      }
    ]
  }
]

const router = createRouter({
  history: createWebHistory(),
  routes
})

const readUser = () => {
  try {
    return JSON.parse(localStorage.getItem('user') || '{}')
  } catch {
    return {}
  }
}

router.beforeEach((to, from, next) => {
  document.title = to.meta.title ? `${to.meta.title} - EDAP` : 'EDAP'

  if (to.meta.requiresAuth === false) {
    next()
    return
  }

  const token = localStorage.getItem('accessToken')
  if (!token) {
    next('/login')
    return
  }

  const user = readUser()
  if (to.meta.roles && !to.meta.roles.includes(user.roleId)) {
    ElMessage.error('当前账号没有访问该页面的权限')
    next('/dashboard')
    return
  }

  next()
})

export default router
