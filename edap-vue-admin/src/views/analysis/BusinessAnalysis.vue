<template>
  <div class="analysis-page">
    <el-card class="page-card filter-card">
      <div class="filter-bar">
        <div class="filter-title">
          <strong>经营分析工作台</strong>
          <span>围绕 GMV、转化、品类、渠道、用户分群和数据质量查看经营表现</span>
        </div>
        <div class="filter-actions">
          <el-date-picker
            v-model="dateRange"
            type="daterange"
            value-format="YYYY-MM-DD"
            range-separator="至"
            start-placeholder="开始日期"
            end-placeholder="结束日期"
            :clearable="false"
          />
          <el-button type="primary" :loading="loading" @click="fetchData">刷新</el-button>
        </div>
      </div>
    </el-card>

    <el-row :gutter="16" class="section-row">
      <el-col v-for="card in metricCards" :key="card.label" :xs="24" :sm="12" :lg="6">
        <el-card class="page-card metric-card">
          <div class="metric-content">
            <span>{{ card.label }}</span>
            <strong>{{ card.value }}</strong>
            <small :class="card.trendClass">{{ card.extra }}</small>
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
                <strong>经营趋势</strong>
                <span>GMV、订单数和支付转化率按日变化</span>
              </div>
            </div>
          </template>
          <div ref="trendChartRef" class="chart-panel"></div>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="8">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>转化漏斗</strong>
              <span>最近统计日的浏览到支付链路</span>
            </div>
          </template>
          <div ref="funnelChartRef" class="chart-panel compact"></div>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16" class="section-row">
      <el-col :xs="24" :lg="12">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>品类贡献</strong>
              <span>按销售额排序，结合退款率判断经营质量</span>
            </div>
          </template>
          <div ref="categoryChartRef" class="chart-panel compact"></div>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="12">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>渠道质量</strong>
              <span>同时观察流量规模、成交规模和转化效率</span>
            </div>
          </template>
          <el-table :data="channelRows.slice(0, 8)" height="300" empty-text="暂无渠道数据">
            <el-table-column prop="sourceChannel" label="渠道" min-width="120" show-overflow-tooltip />
            <el-table-column prop="activeUserCount" label="活跃用户" width="100" align="right">
              <template #default="{ row }">{{ formatNumber(row.activeUserCount) }}</template>
            </el-table-column>
            <el-table-column prop="salesAmount" label="GMV" width="120" align="right">
              <template #default="{ row }">{{ formatMoney(row.salesAmount) }}</template>
            </el-table-column>
            <el-table-column prop="payConversionRate" label="转化率" width="90" align="right">
              <template #default="{ row }">{{ formatPercent(row.payConversionRate) }}</template>
            </el-table-column>
          </el-table>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16" class="section-row">
      <el-col :xs="24" :lg="14">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>用户分群</strong>
              <span>基于 RFM 分层汇总用户规模、销售贡献和运营建议</span>
            </div>
          </template>
          <el-table :data="segmentRows" height="320" empty-text="暂无用户分群数据">
            <el-table-column prop="segmentName" label="分群" min-width="120" show-overflow-tooltip />
            <el-table-column prop="userCount" label="用户数" width="100" align="right">
              <template #default="{ row }">{{ formatNumber(row.userCount) }}</template>
            </el-table-column>
            <el-table-column prop="salesAmount" label="GMV" width="130" align="right">
              <template #default="{ row }">{{ formatMoney(row.salesAmount) }}</template>
            </el-table-column>
            <el-table-column prop="salesShare" label="GMV占比" width="100" align="right">
              <template #default="{ row }">{{ formatPercent(row.salesShare) }}</template>
            </el-table-column>
            <el-table-column prop="operationSuggestion" label="运营建议" min-width="220" show-overflow-tooltip />
          </el-table>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="10">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>数据质量</strong>
              <span>最近统计日的异常规则和异常率</span>
            </div>
          </template>
          <div class="quality-summary">
            <div>
              <span>规则数</span>
              <strong>{{ qualitySummary.totalRules || 0 }}</strong>
            </div>
            <div>
              <span>异常规则</span>
              <strong>{{ qualitySummary.abnormalRules || 0 }}</strong>
            </div>
            <div>
              <span>最高异常率</span>
              <strong>{{ formatPercent(qualitySummary.maxAbnormalRate) }}</strong>
            </div>
          </div>
          <el-table :data="qualityRows.slice(0, 6)" height="214" empty-text="暂无质量数据">
            <el-table-column prop="ruleName" label="规则" min-width="150" show-overflow-tooltip />
            <el-table-column prop="abnormalCount" label="异常数" width="90" align="right">
              <template #default="{ row }">{{ formatNumber(row.abnormalCount) }}</template>
            </el-table-column>
            <el-table-column prop="abnormalRate" label="异常率" width="90" align="right">
              <template #default="{ row }">{{ formatPercent(row.abnormalRate) }}</template>
            </el-table-column>
          </el-table>
        </el-card>
      </el-col>
    </el-row>
  </div>
</template>

<script setup>
import { computed, nextTick, onMounted, onUnmounted, ref } from 'vue'
import * as echarts from 'echarts'
import api from '../../api'

const loading = ref(false)
const dateRange = ref([])

const overview = ref({})
const compare = ref({})
const trendRows = ref([])
const categoryRows = ref([])
const channelRows = ref([])
const funnelRows = ref([])
const segmentRows = ref([])
const repurchaseRows = ref([])
const qualitySummary = ref({})
const qualityRows = ref([])

const trendChartRef = ref(null)
const categoryChartRef = ref(null)
const funnelChartRef = ref(null)

let trendChart = null
let categoryChart = null
let funnelChart = null

const formatNumber = (num) => Number(num || 0).toLocaleString()
const formatMoney = (num) => `¥${Number(num || 0).toLocaleString(undefined, { maximumFractionDigits: 2 })}`
const formatPercent = (num) => `${(Number(num || 0) * 100).toFixed(2)}%`
const formatDiff = (num) => {
  const value = Number(num || 0)
  if (!value) return '较上一日 0.00%'
  return `较上一日 ${value > 0 ? '+' : ''}${(value * 100).toFixed(2)}%`
}

const trendClass = (num) => {
  const value = Number(num || 0)
  if (value > 0) return 'up'
  if (value < 0) return 'down'
  return ''
}

const queryParams = computed(() => {
  if (!dateRange.value?.length) return {}
  return {
    startDate: dateRange.value[0],
    endDate: dateRange.value[1]
  }
})

const currentRepurchase = computed(() => repurchaseRows.value.find(row => row.dimensionType === 'overall') || repurchaseRows.value[0] || {})

const metricCards = computed(() => [
  {
    label: 'GMV',
    value: formatMoney(overview.value.gmv),
    extra: formatDiff(compare.value.gmvMom),
    trendClass: trendClass(compare.value.gmvMom),
    icon: 'Money',
    color: '#2563eb'
  },
  {
    label: '订单数',
    value: formatNumber(overview.value.orderCount),
    extra: formatDiff(compare.value.orderCountMom),
    trendClass: trendClass(compare.value.orderCountMom),
    icon: 'Tickets',
    color: '#16a34a'
  },
  {
    label: '支付转化率',
    value: formatPercent(overview.value.payConversionRate),
    extra: `差值 ${(Number(compare.value.payConversionRateDiff || 0) * 100).toFixed(2)}pct`,
    trendClass: trendClass(compare.value.payConversionRateDiff),
    icon: 'TrendCharts',
    color: '#d97706'
  },
  {
    label: '复购率',
    value: formatPercent(currentRepurchase.value.repurchaseRate),
    extra: `窗口 ${currentRepurchase.value.windowDays || 30} 天`,
    trendClass: '',
    icon: 'Refresh',
    color: '#7c3aed'
  }
])

const fetchData = async () => {
  loading.value = true
  try {
    const params = queryParams.value
    const statParams = dateRange.value?.length ? { endDate: dateRange.value[1] } : {}
    const [overviewRes, trendRes, categoryRes, channelRes, funnelRes, segmentRes, repurchaseRes, qualityRes] = await Promise.all([
      api.analysis.getOverview(params),
      api.analysis.getTrend(params),
      api.analysis.getCategory(params),
      api.analysis.getChannel(params),
      api.analysis.getFunnel(statParams),
      api.analysis.getUserSegments(statParams),
      api.analysis.getRepurchase(statParams),
      api.analysis.getDataQuality(statParams)
    ])

    overview.value = overviewRes.data?.current || {}
    compare.value = overviewRes.data?.compare || {}
    trendRows.value = trendRes.data || []
    categoryRows.value = categoryRes.data || []
    channelRows.value = channelRes.data || []
    funnelRows.value = funnelRes.data || []
    segmentRows.value = segmentRes.data || []
    repurchaseRows.value = repurchaseRes.data || []
    qualitySummary.value = qualityRes.data?.summary || {}
    qualityRows.value = qualityRes.data?.rules || []

    await nextTick()
    renderCharts()
  } finally {
    loading.value = false
  }
}

const renderCharts = () => {
  renderTrendChart()
  renderCategoryChart()
  renderFunnelChart()
}

const renderTrendChart = () => {
  if (!trendChartRef.value) return
  if (trendChart) trendChart.dispose()
  trendChart = echarts.init(trendChartRef.value)

  trendChart.setOption({
    tooltip: { trigger: 'axis' },
    legend: { top: 0, data: ['GMV', '订单数', '支付转化率'] },
    grid: { left: 70, right: 64, top: 48, bottom: 36 },
    xAxis: {
      type: 'category',
      data: trendRows.value.map(row => row.statDate),
      axisTick: { show: false }
    },
    yAxis: [
      { type: 'value', name: '金额', axisLabel: { formatter: '¥{value}' } },
      { type: 'value', name: '比例/订单' }
    ],
    series: [
      {
        name: 'GMV',
        type: 'line',
        smooth: true,
        symbolSize: 6,
        data: trendRows.value.map(row => Number(row.gmv || 0)),
        lineStyle: { width: 3, color: '#2563eb' },
        areaStyle: { color: 'rgba(37, 99, 235, 0.12)' }
      },
      {
        name: '订单数',
        type: 'bar',
        yAxisIndex: 1,
        barMaxWidth: 22,
        data: trendRows.value.map(row => Number(row.orderCount || 0)),
        itemStyle: { color: '#93c5fd', borderRadius: [4, 4, 0, 0] }
      },
      {
        name: '支付转化率',
        type: 'line',
        yAxisIndex: 1,
        smooth: true,
        data: trendRows.value.map(row => Number(row.payConversionRate || 0) * 100),
        lineStyle: { width: 2, color: '#d97706' }
      }
    ]
  })
}

const renderCategoryChart = () => {
  if (!categoryChartRef.value) return
  if (categoryChart) categoryChart.dispose()
  categoryChart = echarts.init(categoryChartRef.value)

  const rows = categoryRows.value.slice(0, 8).reverse()
  categoryChart.setOption({
    tooltip: { trigger: 'axis' },
    grid: { left: 92, right: 28, top: 20, bottom: 28 },
    xAxis: { type: 'value', axisLabel: { formatter: '¥{value}' } },
    yAxis: {
      type: 'category',
      data: rows.map(row => row.categoryName || '未知品类'),
      axisTick: { show: false }
    },
    series: [
      {
        name: 'GMV',
        type: 'bar',
        data: rows.map(row => Number(row.salesAmount || 0)),
        itemStyle: { color: '#16a34a', borderRadius: [0, 5, 5, 0] },
        label: {
          show: true,
          position: 'right',
          formatter: (params) => formatMoney(params.value)
        }
      }
    ]
  })
}

const renderFunnelChart = () => {
  if (!funnelChartRef.value) return
  if (funnelChart) funnelChart.dispose()
  funnelChart = echarts.init(funnelChartRef.value)

  funnelChart.setOption({
    tooltip: {
      trigger: 'item',
      formatter: (params) => `${params.name}<br/>用户数：${formatNumber(params.data.userCount)}<br/>整体转化：${formatPercent(params.data.overallRate)}`
    },
    series: [
      {
        type: 'funnel',
        left: '8%',
        top: 20,
        bottom: 8,
        width: '84%',
        sort: 'descending',
        minSize: '18%',
        label: { formatter: '{b}' },
        data: funnelRows.value.map(row => ({
          name: row.stepName,
          value: Number(row.userCount || 0),
          userCount: row.userCount,
          overallRate: row.overallConversionRate
        }))
      }
    ]
  })
}

const resizeCharts = () => {
  trendChart?.resize()
  categoryChart?.resize()
  funnelChart?.resize()
}

onMounted(() => {
  fetchData()
  window.addEventListener('resize', resizeCharts)
})

onUnmounted(() => {
  window.removeEventListener('resize', resizeCharts)
  trendChart?.dispose()
  categoryChart?.dispose()
  funnelChart?.dispose()
})
</script>

<style scoped>
.analysis-page {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.filter-card :deep(.el-card__body) {
  padding: 16px 20px;
}

.filter-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  flex-wrap: wrap;
}

.filter-title {
  display: flex;
  flex-direction: column;
  gap: 5px;
}

.filter-title strong {
  font-size: 18px;
}

.filter-title span {
  color: #667085;
  font-size: 13px;
}

.filter-actions {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
}

.section-row {
  width: 100%;
}

.metric-card :deep(.el-card__body) {
  min-height: 118px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
}

.metric-content {
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.metric-content span {
  color: #667085;
  font-size: 13px;
}

.metric-content strong {
  font-size: 25px;
  line-height: 1.1;
  word-break: break-word;
}

.metric-content small {
  color: #667085;
  font-size: 12px;
}

.metric-content small.up {
  color: #16a34a;
}

.metric-content small.down {
  color: #dc2626;
}

.metric-icon {
  flex: 0 0 auto;
  font-size: 34px;
  opacity: 0.9;
}

.chart-panel.compact {
  min-height: 300px;
}

.quality-summary {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 10px;
  margin-bottom: 14px;
}

.quality-summary div {
  min-height: 70px;
  padding: 12px;
  border: 1px solid #e6ebf2;
  border-radius: 8px;
  background: #f8fafc;
}

.quality-summary span {
  display: block;
  color: #667085;
  font-size: 12px;
}

.quality-summary strong {
  display: block;
  margin-top: 8px;
  font-size: 20px;
}

@media (max-width: 768px) {
  .filter-actions {
    width: 100%;
  }

  .filter-actions :deep(.el-date-editor) {
    width: 100%;
  }
}
</style>
