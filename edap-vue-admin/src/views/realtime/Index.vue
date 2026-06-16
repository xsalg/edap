<template>
  <div class="realtime-page">
    <el-row :gutter="16">
      <el-col :xs="24" :lg="12">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar">
              <div class="toolbar-title">
                <strong>类目浏览量 PV</strong>
                <span>按商品类目统计浏览行为</span>
              </div>
              <el-button type="primary" plain @click="fetchData">刷新</el-button>
            </div>
          </template>
          <div ref="pvChartRef" class="chart-panel"></div>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="12">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>类目访客数 UV</strong>
              <span>按商品类目统计独立用户</span>
            </div>
          </template>
          <div ref="uvChartRef" class="chart-panel"></div>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16" class="section-row">
      <el-col :xs="24" :lg="14">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>区域销售分布</strong>
              <span>按省份统计销售额和订单数</span>
            </div>
          </template>
          <div ref="regionChartRef" class="chart-panel large"></div>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="10">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>转化漏斗</strong>
              <span>用户行为路径转化率</span>
            </div>
          </template>
          <div ref="funnelChartRef" class="chart-panel large"></div>
        </el-card>
      </el-col>
    </el-row>

    <el-card class="page-card section-row">
      <template #header>
        <div class="toolbar-title">
          <strong>热销商品排行</strong>
          <span>实时销售窗口内的商品表现</span>
        </div>
      </template>
      <el-table :data="hotProducts" height="340" empty-text="暂无热销商品数据">
        <el-table-column prop="rankNum" label="排名" width="80" />
        <el-table-column prop="productName" label="商品名称" min-width="220" show-overflow-tooltip />
        <el-table-column prop="categoryName" label="类目" min-width="140" />
        <el-table-column prop="salesCount" label="销售数量" width="120" align="right" />
        <el-table-column prop="salesAmount" label="销售金额" width="140" align="right">
          <template #default="{ row }">{{ formatMoney(row.salesAmount) }}</template>
        </el-table-column>
        <el-table-column prop="windowTime" label="窗口时间" width="180" />
      </el-table>
    </el-card>

    <el-card class="page-card section-row">
      <template #header>
        <div class="toolbar-title">
          <strong>渠道/设备活跃</strong>
          <span>按来源渠道和设备类型统计PV、UV、事件量</span>
        </div>
      </template>
      <div ref="channelChartRef" class="chart-panel medium"></div>
    </el-card>
  </div>
</template>

<script setup>
import { onMounted, onUnmounted, ref } from 'vue'
import * as echarts from 'echarts'
import api from '../../api'

const pvChartRef = ref(null)
const uvChartRef = ref(null)
const regionChartRef = ref(null)
const funnelChartRef = ref(null)
const channelChartRef = ref(null)

let pvChart = null
let uvChart = null
let regionChart = null
let funnelChart = null
let channelChart = null
let refreshTimer = null

const categoryPV = ref([])
const categoryUV = ref([])
const hotProducts = ref([])
const regionSales = ref([])
const funnelRows = ref([])
const channelRows = ref([])

const formatMoney = (num) => `¥${Number(num || 0).toLocaleString(undefined, { maximumFractionDigits: 2 })}`

const fetchData = async () => {
  try {
    const [categoryRes, hotRes, regionRes, funnelRes, channelRes] = await Promise.all([
      api.realtime.getCategoryStats(),
      api.realtime.getHotProducts(),
      api.realtime.getRegionSales(),
      api.realtime.getConversionFunnel(),
      api.realtime.getChannelStats()
    ])

    categoryPV.value = categoryRes.data?.pv || []
    categoryUV.value = categoryRes.data?.uv || []
    hotProducts.value = hotRes.data || []
    regionSales.value = regionRes.data || []
    funnelRows.value = funnelRes.data || []
    channelRows.value = channelRes.data || []

    renderCategoryChart('pv')
    renderCategoryChart('uv')
    renderRegionChart()
    renderFunnelChart()
    renderChannelChart()
  } catch (error) {
    console.error('获取实时监控数据失败:', error)
  }
}

const renderChannelChart = () => {
  if (!channelChartRef.value) return
  channelChart?.dispose()
  channelChart = echarts.init(channelChartRef.value)

  const rows = channelRows.value.slice(0, 12)
  const labels = rows.map(item => `${item.sourceChannel || '未知渠道'} / ${item.deviceType || '未知设备'}`)

  channelChart.setOption({
    tooltip: { trigger: 'axis', axisPointer: { type: 'shadow' } },
    legend: { data: ['PV', 'UV', '事件量'], top: 0 },
    grid: { left: 58, right: 28, top: 48, bottom: 86 },
    xAxis: {
      type: 'category',
      data: labels,
      axisTick: { show: false },
      axisLabel: { rotate: 24, interval: 0 }
    },
    yAxis: { type: 'value', minInterval: 1 },
    series: [
      {
        name: 'PV',
        type: 'bar',
        barMaxWidth: 22,
        data: rows.map(item => Number(item.pvCount || 0)),
        itemStyle: { color: '#2563eb', borderRadius: [4, 4, 0, 0] }
      },
      {
        name: 'UV',
        type: 'bar',
        barMaxWidth: 22,
        data: rows.map(item => Number(item.uvCount || 0)),
        itemStyle: { color: '#16a34a', borderRadius: [4, 4, 0, 0] }
      },
      {
        name: '事件量',
        type: 'line',
        smooth: true,
        symbolSize: 7,
        data: rows.map(item => Number(item.eventCount || 0)),
        lineStyle: { width: 3, color: '#d97706' }
      }
    ]
  })
}

const renderCategoryChart = (type) => {
  const chartRef = type === 'pv' ? pvChartRef : uvChartRef
  const source = type === 'pv' ? categoryPV.value : categoryUV.value
  if (!chartRef.value) return

  if (type === 'pv') {
    pvChart?.dispose()
    pvChart = echarts.init(chartRef.value)
  } else {
    uvChart?.dispose()
    uvChart = echarts.init(chartRef.value)
  }

  const chart = type === 'pv' ? pvChart : uvChart
  const valueKey = type === 'pv' ? 'pvCount' : 'uvCount'
  const seriesName = type === 'pv' ? 'PV' : 'UV'

  chart.setOption({
    tooltip: { trigger: 'axis', axisPointer: { type: 'shadow' } },
    grid: { left: 48, right: 24, top: 24, bottom: 70 },
    xAxis: {
      type: 'category',
      data: source.map(item => item.categoryName || '未知'),
      axisTick: { show: false },
      axisLabel: { rotate: 24 }
    },
    yAxis: { type: 'value', minInterval: 1 },
    series: [{
      name: seriesName,
      type: 'bar',
      barMaxWidth: 30,
      data: source.map(item => Number(item[valueKey] || 0)),
      itemStyle: { color: type === 'pv' ? '#2563eb' : '#16a34a', borderRadius: [5, 5, 0, 0] }
    }]
  })
}

const renderRegionChart = () => {
  if (!regionChartRef.value) return
  regionChart?.dispose()
  regionChart = echarts.init(regionChartRef.value)

  const rows = regionSales.value.slice(0, 12).reverse()
  regionChart.setOption({
    tooltip: { trigger: 'axis', axisPointer: { type: 'shadow' } },
    grid: { left: 78, right: 36, top: 24, bottom: 28 },
    xAxis: { type: 'value', axisLabel: { formatter: '¥{value}' } },
    yAxis: {
      type: 'category',
      data: rows.map(item => item.provinceName || '未知'),
      axisTick: { show: false }
    },
    series: [{
      name: '销售额',
      type: 'bar',
      barMaxWidth: 22,
      data: rows.map(item => Number(item.salesAmount || 0)),
      itemStyle: { color: '#0ea5e9', borderRadius: [0, 6, 6, 0] }
    }]
  })
}

const renderFunnelChart = () => {
  if (!funnelChartRef.value) return
  funnelChart?.dispose()
  funnelChart = echarts.init(funnelChartRef.value)

  const rows = funnelRows.value
    .filter(item => item.stepName)
    .sort((a, b) => Number(a.stepOrder || 0) - Number(b.stepOrder || 0))

  funnelChart.setOption({
    tooltip: { trigger: 'item' },
    series: [{
      type: 'funnel',
      left: '8%',
      top: 18,
      bottom: 16,
      width: '84%',
      sort: 'descending',
      label: { formatter: '{b}\n{c}%' },
      data: rows.map(item => ({ name: item.stepName, value: Number(item.conversionRate || 0) }))
    }]
  })
}

const resizeCharts = () => {
  pvChart?.resize()
  uvChart?.resize()
  regionChart?.resize()
  funnelChart?.resize()
  channelChart?.resize()
}

onMounted(() => {
  fetchData()
  refreshTimer = setInterval(fetchData, 30000)
  window.addEventListener('resize', resizeCharts)
})

onUnmounted(() => {
  if (refreshTimer) clearInterval(refreshTimer)
  window.removeEventListener('resize', resizeCharts)
  pvChart?.dispose()
  uvChart?.dispose()
  regionChart?.dispose()
  funnelChart?.dispose()
  channelChart?.dispose()
})
</script>

<style scoped>
.realtime-page {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.section-row {
  margin-top: 0;
}

.large {
  min-height: 390px;
}

.medium {
  min-height: 360px;
}
</style>
