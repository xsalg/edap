<template>
  <div class="overview-page">
    <el-row :gutter="16">
      <el-col v-for="card in metricCards" :key="card.label" :xs="24" :sm="12" :md="6">
        <el-card class="metric-card page-card">
          <div class="metric-main">
            <span>{{ card.label }}</span>
            <strong>{{ card.value }}</strong>
            <small>{{ card.extra }}</small>
          </div>
          <el-icon class="metric-icon" :style="{ color: card.color }">
            <component :is="card.icon" />
          </el-icon>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16" class="section-row">
      <el-col :xs="24" :lg="16">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar">
              <div class="toolbar-title">
                <strong>销售趋势</strong>
                <span>最近 10 个实时窗口的销售额和订单数</span>
              </div>
              <el-button type="primary" plain @click="fetchData">刷新</el-button>
            </div>
          </template>
          <div ref="salesChartRef" class="chart-panel"></div>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="8">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>热销商品</strong>
              <span>实时窗口 Top 10</span>
            </div>
          </template>
          <el-table :data="hotProducts.slice(0, 10)" height="320" empty-text="暂无热销数据">
            <el-table-column prop="rankNum" label="排名" width="72" />
            <el-table-column prop="productName" label="商品名称" min-width="160" show-overflow-tooltip />
            <el-table-column prop="salesCount" label="销量" width="90" align="right" />
          </el-table>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16" class="section-row">
      <el-col :xs="24" :lg="12">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>转化漏斗</strong>
              <span>浏览、点击、加购、购买的转化路径</span>
            </div>
          </template>
          <div ref="funnelChartRef" class="chart-panel compact"></div>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="12">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>离线日报概览</strong>
              <span>最近离线分析结果</span>
            </div>
          </template>
          <el-table :data="dailyReports" height="280" empty-text="暂无离线日报数据">
            <el-table-column prop="statDate" label="日期" width="120" />
            <el-table-column prop="totalPv" label="PV" align="right" />
            <el-table-column prop="totalUv" label="UV" align="right" />
            <el-table-column prop="bounceRate" label="跳出率" align="right">
              <template #default="{ row }">{{ formatPercent(row.bounceRate) }}</template>
            </el-table-column>
          </el-table>
        </el-card>
      </el-col>
    </el-row>
  </div>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'
import * as echarts from 'echarts'
import api from '../../api'

const salesChartRef = ref(null)
const funnelChartRef = ref(null)
let salesChart = null
let funnelChart = null
let refreshTimer = null

const salesRows = ref([])
const salesData = ref({ totalAmount: 0, totalOrders: 0, windowStart: null })
const activityData = ref({ activeUsers: 0, newUsers: 0 })
const hotProducts = ref([])
const funnelRows = ref([])
const dailyReports = ref([])

const formatNumber = (num) => Number(num || 0).toLocaleString()
const formatMoney = (num) => `¥${Number(num || 0).toLocaleString(undefined, { maximumFractionDigits: 2 })}`
const formatPercent = (num) => `${Number(num || 0).toFixed(2).replace(/\.00$/, '')}%`

const metricCards = computed(() => [
  {
    label: '实时销售额',
    value: formatMoney(salesData.value.totalAmount),
    extra: `客单价：${formatMoney(salesData.value.avgOrderAmount)}`,
    icon: 'Money',
    color: '#2563eb'
  },
  {
    label: '活跃用户',
    value: formatNumber(activityData.value.activeUsers),
    extra: `新增用户：${formatNumber(activityData.value.newUsers)}`,
    icon: 'User',
    color: '#16a34a'
  },
  {
    label: '热销商品',
    value: formatNumber(hotProducts.value.length),
    extra: '实时 Top 20',
    icon: 'Goods',
    color: '#d97706'
  },
  {
    label: '购买转化率',
    value: conversionRate.value,
    extra: '购买 / 浏览',
    icon: 'TrendCharts',
    color: '#dc2626'
  }
])

const conversionRate = computed(() => {
  const browse = funnelRows.value.find(item => Number(item.stepOrder) === 1)
  const purchase = funnelRows.value.find(item => Number(item.stepOrder) === 4)
  if (!browse?.userCount) return '0%'
  return formatPercent((Number(purchase?.userCount || 0) / Number(browse.userCount)) * 100)
})

const fetchData = async () => {
  try {
    const [salesRes, activityRes, hotRes, funnelRes, dailyRes] = await Promise.all([
      api.realtime.getSalesSummary(),
      api.realtime.getUserActivity(),
      api.realtime.getHotProducts(),
      api.realtime.getConversionFunnel(),
      api.offline.getDailyReport()
    ])

    salesRows.value = salesRes.data || []
    salesData.value = salesRows.value[0] || { totalAmount: 0, totalOrders: 0 }
    activityData.value = activityRes.data?.[0] || { activeUsers: 0, newUsers: 0 }
    hotProducts.value = hotRes.data || []
    funnelRows.value = funnelRes.data || []
    dailyReports.value = dailyRes.data || []

    renderSalesChart()
    renderFunnelChart()
  } catch (error) {
    console.error('获取数据概览失败:', error)
  }
}

const renderSalesChart = () => {
  if (!salesChartRef.value) return
  if (salesChart) salesChart.dispose()
  salesChart = echarts.init(salesChartRef.value)

  const rows = salesRows.value.slice().reverse()
  salesChart.setOption({
    tooltip: { trigger: 'axis' },
    legend: { data: ['销售额', '订单数'], top: 0 },
    grid: { left: 64, right: 54, top: 48, bottom: 36 },
    xAxis: {
      type: 'category',
      data: rows.map(item => item.windowStart?.slice(11, 16) || '--:--'),
      axisTick: { show: false }
    },
    yAxis: [
      { type: 'value', name: '金额', axisLabel: { formatter: '¥{value}' } },
      { type: 'value', name: '订单' }
    ],
    series: [
      {
        name: '销售额',
        type: 'line',
        smooth: true,
        symbolSize: 7,
        data: rows.map(item => Number(item.totalAmount || 0)),
        lineStyle: { width: 3, color: '#2563eb' },
        areaStyle: { color: 'rgba(37, 99, 235, 0.12)' }
      },
      {
        name: '订单数',
        type: 'bar',
        yAxisIndex: 1,
        barMaxWidth: 24,
        data: rows.map(item => Number(item.totalOrders || 0)),
        itemStyle: { color: '#93c5fd', borderRadius: [4, 4, 0, 0] }
      }
    ]
  })
}

const renderFunnelChart = () => {
  if (!funnelChartRef.value) return
  if (funnelChart) funnelChart.dispose()
  funnelChart = echarts.init(funnelChartRef.value)

  const rows = funnelRows.value
    .filter(item => item.stepName)
    .sort((a, b) => Number(a.stepOrder || 0) - Number(b.stepOrder || 0))

  funnelChart.setOption({
    tooltip: { trigger: 'item' },
    series: [
      {
        type: 'funnel',
        left: '8%',
        top: 18,
        bottom: 8,
        width: '84%',
        sort: 'descending',
        label: { formatter: '{b}\n{c}%' },
        data: rows.map(item => ({
          name: item.stepName,
          value: Number(item.conversionRate || 0)
        }))
      }
    ]
  })
}

const resizeCharts = () => {
  salesChart?.resize()
  funnelChart?.resize()
}

onMounted(() => {
  fetchData()
  refreshTimer = setInterval(fetchData, 30000)
  window.addEventListener('resize', resizeCharts)
})

onUnmounted(() => {
  if (refreshTimer) clearInterval(refreshTimer)
  window.removeEventListener('resize', resizeCharts)
  salesChart?.dispose()
  funnelChart?.dispose()
})
</script>

<style scoped>
.overview-page {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.metric-card {
  height: 142px;
  position: relative;
  overflow: hidden;
}

.metric-main {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.metric-main span {
  color: #667085;
  font-size: 14px;
}

.metric-main strong {
  color: #111827;
  font-size: 30px;
  line-height: 1;
}

.metric-main small {
  color: #475569;
  font-size: 13px;
}

.metric-icon {
  position: absolute;
  right: 20px;
  bottom: 22px;
  font-size: 48px;
  opacity: 0.18;
}

.section-row {
  margin-top: 0;
}

.compact {
  min-height: 280px;
}
</style>
