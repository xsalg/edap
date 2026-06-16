<template>
  <el-container class="layout-container">
    <el-aside width="220px" class="layout-aside">
      <div class="brand">
        <div class="brand-mark">E</div>
        <div>
          <div class="brand-name">EDAP</div>
          <div class="brand-subtitle">数据分析平台</div>
        </div>
      </div>

      <el-menu :default-active="activeMenu" class="sidebar-menu" router>
        <el-menu-item index="/dashboard">
          <el-icon><Odometer /></el-icon>
          <span>数据概览</span>
        </el-menu-item>

        <el-menu-item index="/realtime">
          <el-icon><DataLine /></el-icon>
          <span>实时监控</span>
        </el-menu-item>

        <el-menu-item index="/screen">
          <el-icon><Monitor /></el-icon>
          <span>数据大屏</span>
        </el-menu-item>

        <el-sub-menu index="analysis">
          <template #title>
            <el-icon><TrendCharts /></el-icon>
            <span>经营分析</span>
          </template>
          <el-menu-item index="/analysis/business">经营分析看板</el-menu-item>
          <el-menu-item index="/analysis/ab-test">A/B 实验分析</el-menu-item>
        </el-sub-menu>

        <el-sub-menu index="offline">
          <template #title>
            <el-icon><DataAnalysis /></el-icon>
            <span>离线报表</span>
          </template>
          <el-menu-item index="/offline/daily-report">用户行为日报</el-menu-item>
          <el-menu-item index="/offline/user-retention">用户留存分析</el-menu-item>
          <el-menu-item index="/offline/rfm-analysis">RFM商品分群</el-menu-item>
          <el-menu-item index="/offline/product-sales">商品销售报表</el-menu-item>
          <el-menu-item index="/offline/sales-forecast">销售预测</el-menu-item>
        </el-sub-menu>

        <el-sub-menu v-if="isAdmin" index="admin">
          <template #title>
            <el-icon><Setting /></el-icon>
            <span>系统管理</span>
          </template>
          <el-menu-item index="/admin/users">用户管理</el-menu-item>
          <el-menu-item index="/admin/audit-logs">审计日志</el-menu-item>
        </el-sub-menu>
      </el-menu>
    </el-aside>

    <el-container class="layout-content">
      <el-header class="layout-header">
        <div>
          <h2>{{ pageTitle }}</h2>
          <p>{{ pageSubtitle }}</p>
        </div>

        <el-dropdown @command="handleCommand">
          <button class="user-entry">
            <el-icon><User /></el-icon>
            <span>{{ user.username || '未登录' }}</span>
          </button>
          <template #dropdown>
            <el-dropdown-menu>
              <el-dropdown-item command="profile">个人资料</el-dropdown-item>
              <el-dropdown-item command="changePassword">修改密码</el-dropdown-item>
              <el-dropdown-item command="logout" divided>退出登录</el-dropdown-item>
            </el-dropdown-menu>
          </template>
        </el-dropdown>
      </el-header>

      <el-main class="layout-main">
        <router-view />
      </el-main>
    </el-container>
  </el-container>
</template>

<script setup>
import { computed, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessageBox, ElMessage } from 'element-plus'

const route = useRoute()
const router = useRouter()

const parseUser = () => {
  try {
    return JSON.parse(localStorage.getItem('user') || '{}')
  } catch {
    return {}
  }
}

const user = ref(parseUser())
const isAdmin = computed(() => user.value.roleId === 1)
const activeMenu = computed(() => route.path)
const pageTitle = computed(() => route.meta.title || '数据分析平台')

const pageSubtitle = computed(() => {
  const subtitleMap = {
    '/dashboard': '查看实时业务概况和核心运营指标',
    '/realtime': '跟踪实时销售、类目、地区和转化数据',
    '/screen': '查看实时分析大屏与离线分析大屏概览',
    '/analysis/business': '按经营问题整合 GMV、转化、品类、渠道和数据质量指标',
    '/analysis/ab-test': '对比实验组和对照组的转化表现、提升率和每日趋势',
    '/offline/daily-report': '按日期查看离线用户行为日报',
    '/offline/user-retention': '查看用户留存队列和留存率',
    '/offline/rfm-analysis': '按 RFM 模型查看商品分群',
    '/offline/product-sales': '查看商品销售、退款和类目表现',
    '/offline/sales-forecast': '查看未来销售额和订单预测',
    '/admin/users': '维护系统用户和账号状态',
    '/admin/audit-logs': '查看登录、管理和接口访问记录'
  }
  return subtitleMap[route.path] || 'EDAP 数据分析平台'
})

const handleCommand = async (command) => {
  if (command === 'logout') {
    try {
      await ElMessageBox.confirm('确定要退出登录吗？', '提示', { type: 'warning' })
      localStorage.removeItem('accessToken')
      localStorage.removeItem('user')
      router.push('/login')
    } catch {
      // 用户取消退出时不做处理。
    }
    return
  }

  ElMessage.info('该功能暂未开放')
}

</script>

<style scoped>
.layout-container {
  height: 100vh;
  overflow: hidden;
}

.layout-aside {
  display: flex;
  flex-direction: column;
  height: 100vh;
  overflow: hidden;
  background: #0f172a;
  border-right: 1px solid #18233a;
}

.brand {
  height: 74px;
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 0 18px;
  color: #fff;
}

.brand-mark {
  width: 38px;
  height: 38px;
  display: grid;
  place-items: center;
  border-radius: 8px;
  background: #2563eb;
  font-weight: 800;
}

.brand-name {
  font-size: 20px;
  font-weight: 800;
  line-height: 1;
}

.brand-subtitle {
  margin-top: 5px;
  color: #94a3b8;
  font-size: 12px;
}

.sidebar-menu {
  flex: 1;
  border-right: 0;
  background: transparent;
  overflow-y: auto;
}

:deep(.el-menu),
:deep(.el-sub-menu .el-menu) {
  background: transparent;
}

:deep(.el-menu-item),
:deep(.el-sub-menu__title) {
  color: #cbd5e1;
}

:deep(.el-menu-item:hover),
:deep(.el-sub-menu__title:hover) {
  background: rgba(59, 130, 246, 0.12);
  color: #fff;
}

:deep(.el-menu-item.is-active) {
  color: #fff;
  background: #2563eb;
}

:deep(.el-sub-menu.is-opened > .el-sub-menu__title) {
  color: #fff;
  background: rgba(37, 99, 235, 0.18);
}

:deep(.el-sub-menu .el-menu) {
  padding: 6px 0 8px;
  background: #111c31;
  box-shadow: inset 3px 0 0 rgba(37, 99, 235, 0.55);
}

:deep(.el-sub-menu .el-menu-item) {
  height: 42px;
  padding-left: 52px !important;
  color: #9fb0c8;
  background: transparent;
  font-size: 14px;
}

:deep(.el-sub-menu .el-menu-item:hover) {
  color: #fff;
  background: rgba(59, 130, 246, 0.14);
}

:deep(.el-sub-menu .el-menu-item.is-active) {
  color: #fff;
  background: rgba(37, 99, 235, 0.72);
}

.layout-header {
  height: 74px;
  flex: 0 0 74px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 24px;
  background: #fff;
  border-bottom: 1px solid #e6ebf2;
}

.layout-content {
  height: 100vh;
  min-width: 0;
  overflow: hidden;
}

.layout-header h2 {
  margin: 0;
  font-size: 20px;
}

.layout-header p {
  margin: 6px 0 0;
  color: #667085;
  font-size: 13px;
}

.user-entry {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  height: 38px;
  padding: 0 12px;
  color: #334155;
  background: #f8fafc;
  border: 1px solid #e2e8f0;
  border-radius: 8px;
  cursor: pointer;
}

.layout-main {
  height: calc(100vh - 74px);
  padding: 24px;
  background: #f5f7fb;
  overflow-y: auto;
  overflow-x: hidden;
}
</style>
