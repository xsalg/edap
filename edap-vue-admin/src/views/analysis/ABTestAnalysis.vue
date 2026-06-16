<template>
  <div class="ab-page">
    <el-card class="page-card filter-card">
      <div class="filter-bar">
        <div class="toolbar-title">
          <strong>A/B 实验分析</strong>
          <span>查看实验组与对照组的点击、下单、支付转化和提升率</span>
        </div>
        <div class="filter-actions">
          <el-date-picker
            v-model="dateRange"
            type="daterange"
            value-format="YYYY-MM-DD"
            range-separator="至"
            start-placeholder="开始日期"
            end-placeholder="结束日期"
            clearable
          />
          <el-select
            v-model="selectedExperimentId"
            placeholder="选择实验"
            clearable
            class="experiment-select"
            @change="fetchData"
          >
            <el-option
              v-for="item in experimentOptions"
              :key="item.experimentId"
              :label="item.experimentName || item.experimentId"
              :value="item.experimentId"
            />
          </el-select>
          <el-button :disabled="!trendRows.length" @click="handleExport">导出</el-button>
          <el-button type="primary" :loading="loading" @click="fetchData">刷新</el-button>
        </div>
      </div>
    </el-card>

    <el-row :gutter="16" class="section-row">
      <el-col v-for="card in metricCards" :key="card.label" :xs="24" :sm="12" :lg="6">
        <el-card class="page-card metric-card">
          <span>{{ card.label }}</span>
          <strong>{{ card.value }}</strong>
          <small :class="card.trendClass">{{ card.extra }}</small>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16" class="section-row">
      <el-col :xs="24" :lg="15">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>实验转化趋势</strong>
              <span>按日对比 control 和 treatment 的支付转化率</span>
            </div>
          </template>
          <div ref="trendChartRef" class="chart-panel"></div>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="9">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>实验结论</strong>
              <span>基于当前样本和支付转化提升率生成</span>
            </div>
          </template>
          <div class="conclusion-panel">
            <el-tag :type="conclusionTagType" size="large">{{ conclusionLabel }}</el-tag>
            <p>{{ summary.conclusion || '暂无实验结论' }}</p>
            <div class="conclusion-grid">
              <div>
                <span>点击率提升</span>
                <strong :class="trendClass(summary.clickRateLift)">{{ formatSignedPercent(summary.clickRateLift) }}</strong>
              </div>
              <div>
                <span>下单率提升</span>
                <strong :class="trendClass(summary.orderRateLift)">{{ formatSignedPercent(summary.orderRateLift) }}</strong>
              </div>
              <div>
                <span>支付金额提升</span>
                <strong :class="trendClass(summary.payAmountLift)">{{ formatSignedPercent(summary.payAmountLift) }}</strong>
              </div>
            </div>
          </div>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16" class="section-row">
      <el-col :xs="24" :lg="10">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>分组对比</strong>
              <span>聚合当前日期范围内的实验表现</span>
            </div>
          </template>
          <el-table :data="groupRows" height="310" empty-text="暂无实验分组数据">
            <el-table-column prop="groupType" label="分组" width="110">
              <template #default="{ row }">
                <el-tag :type="row.groupType === 'treatment' ? 'success' : 'info'">
                  {{ groupLabel(row.groupType) }}
                </el-tag>
              </template>
            </el-table-column>
            <el-table-column prop="sampleUsers" label="样本用户" align="right">
              <template #default="{ row }">{{ formatNumber(row.sampleUsers) }}</template>
            </el-table-column>
            <el-table-column prop="payRate" label="支付转化" align="right">
              <template #default="{ row }">{{ formatPercent(row.payRate) }}</template>
            </el-table-column>
            <el-table-column prop="avgOrderValue" label="客单价" align="right">
              <template #default="{ row }">{{ formatMoney(row.avgOrderValue) }}</template>
            </el-table-column>
          </el-table>
        </el-card>
      </el-col>

      <el-col :xs="24" :lg="14">
        <el-card class="page-card">
          <template #header>
            <div class="toolbar-title">
              <strong>实验明细</strong>
              <span>按日期和分组展示样本、转化与金额</span>
            </div>
          </template>
          <el-table :data="trendRows" height="310" empty-text="暂无实验明细数据">
            <el-table-column prop="statDate" label="日期" width="120" sortable />
            <el-table-column prop="groupType" label="分组" width="110">
              <template #default="{ row }">{{ groupLabel(row.groupType) }}</template>
            </el-table-column>
            <el-table-column prop="sampleUsers" label="样本" width="95" align="right">
              <template #default="{ row }">{{ formatNumber(row.sampleUsers) }}</template>
            </el-table-column>
            <el-table-column prop="clickRate" label="点击率" width="95" align="right">
              <template #default="{ row }">{{ formatPercent(row.clickRate) }}</template>
            </el-table-column>
            <el-table-column prop="orderRate" label="下单率" width="95" align="right">
              <template #default="{ row }">{{ formatPercent(row.orderRate) }}</template>
            </el-table-column>
            <el-table-column prop="payRate" label="支付率" width="95" align="right">
              <template #default="{ row }">{{ formatPercent(row.payRate) }}</template>
            </el-table-column>
            <el-table-column prop="payAmount" label="支付金额" min-width="130" align="right">
              <template #default="{ row }">{{ formatMoney(row.payAmount) }}</template>
            </el-table-column>
          </el-table>
        </el-card>
      </el-col>
    </el-row>
  </div>
</template>

<script setup>
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import * as echarts from 'echarts'
import api from '../../api'
import { exportCsv } from '../../utils/exportCsv'

const loading = ref(false)
const dateRange = ref([])
const selectedExperimentId = ref('')
const experiments = ref([])
const summary = ref({})
const groupRows = ref([])
const trendRows = ref([])
const trendChartRef = ref(null)
let trendChart = null

const queryParams = computed(() => {
  const params = {}
  if (dateRange.value?.length) {
    params.startDate = dateRange.value[0]
    params.endDate = dateRange.value[1]
  }
  if (selectedExperimentId.value) {
    params.experimentId = selectedExperimentId.value
  }
  return params
})

const experimentOptions = computed(() => experiments.value)

const formatNumber = (num) => Number(num || 0).toLocaleString()
const formatMoney = (num) => `¥${Number(num || 0).toLocaleString(undefined, { maximumFractionDigits: 2 })}`
const formatPercent = (num) => `${(Number(num || 0) * 100).toFixed(2)}%`
const formatSignedPercent = (num) => {
  const value = Number(num || 0)
  return `${value > 0 ? '+' : ''}${(value * 100).toFixed(2)}%`
}

const trendClass = (num) => {
  const value = Number(num || 0)
  if (value > 0) return 'up'
  if (value < 0) return 'down'
  return ''
}

const groupLabel = (value) => {
  if (value === 'control') return '对照组'
  if (value === 'treatment') return '实验组'
  return value || '-'
}

const conclusionLabel = computed(() => {
  const lift = Number(summary.value.payRateLift || 0)
  if (lift > 0.02) return '建议继续验证'
  if (lift < -0.02) return '建议暂停策略'
  return '继续观察'
})

const conclusionTagType = computed(() => {
  const lift = Number(summary.value.payRateLift || 0)
  if (lift > 0.02) return 'success'
  if (lift < -0.02) return 'danger'
  return 'warning'
})

const metricCards = computed(() => [
  {
    label: '实验样本量',
    value: formatNumber(summary.value.sampleUsers),
    extra: summary.value.experimentName || summary.value.experimentId || '暂无实验',
    trendClass: ''
  },
  {
    label: '对照组支付率',
    value: formatPercent(summary.value.controlPayRate),
    extra: 'control',
    trendClass: ''
  },
  {
    label: '实验组支付率',
    value: formatPercent(summary.value.treatmentPayRate),
    extra: 'treatment',
    trendClass: ''
  },
  {
    label: '支付率提升',
    value: formatSignedPercent(summary.value.payRateLift),
    extra: `${summary.value.startDate || '-'} 至 ${summary.value.endDate || '-'}`,
    trendClass: trendClass(summary.value.payRateLift)
  }
])

const exportColumns = [
  { label: '实验ID', prop: 'experimentId' },
  { label: '实验名称', prop: 'experimentName' },
  { label: '日期', prop: 'statDate' },
  { label: '分组', formatter: row => groupLabel(row.groupType) },
  { label: '样本用户', prop: 'sampleUsers' },
  { label: '点击用户', prop: 'clickUsers' },
  { label: '下单用户', prop: 'orderUsers' },
  { label: '支付用户', prop: 'payUsers' },
  { label: '支付金额', formatter: row => formatMoney(row.payAmount) },
  { label: '点击率', formatter: row => formatPercent(row.clickRate) },
  { label: '下单率', formatter: row => formatPercent(row.orderRate) },
  { label: '支付率', formatter: row => formatPercent(row.payRate) }
]

const fetchData = async () => {
  loading.value = true
  try {
    const res = await api.analysis.getAbTest(queryParams.value)
    experiments.value = res.data?.experiments || []
    selectedExperimentId.value = res.data?.selectedExperimentId || selectedExperimentId.value || ''
    summary.value = res.data?.summary || {}
    groupRows.value = res.data?.groups || []
    trendRows.value = res.data?.trend || []
    await nextTick()
    renderTrendChart()
  } finally {
    loading.value = false
  }
}

const handleExport = () => {
  exportCsv(`AB实验分析_${selectedExperimentId.value || '全部实验'}`, exportColumns, trendRows.value)
}

const renderTrendChart = () => {
  if (!trendChartRef.value) return
  trendChart?.dispose()
  trendChart = echarts.init(trendChartRef.value)

  const dates = Array.from(new Set(trendRows.value.map(row => row.statDate)))
  const rateByGroup = (groupType) => dates.map(date => {
    const row = trendRows.value.find(item => item.statDate === date && item.groupType === groupType)
    return Number(row?.payRate || 0) * 100
  })

  trendChart.setOption({
    tooltip: { trigger: 'axis', valueFormatter: value => `${Number(value || 0).toFixed(2)}%` },
    legend: { top: 0, data: ['对照组支付率', '实验组支付率'] },
    grid: { left: 58, right: 28, top: 48, bottom: 36 },
    xAxis: { type: 'category', data: dates, axisTick: { show: false } },
    yAxis: { type: 'value', axisLabel: { formatter: '{value}%' } },
    series: [
      {
        name: '对照组支付率',
        type: 'line',
        smooth: true,
        symbolSize: 7,
        data: rateByGroup('control'),
        lineStyle: { width: 3, color: '#64748b' }
      },
      {
        name: '实验组支付率',
        type: 'line',
        smooth: true,
        symbolSize: 7,
        data: rateByGroup('treatment'),
        lineStyle: { width: 3, color: '#16a34a' },
        areaStyle: { color: 'rgba(22, 163, 74, 0.10)' }
      }
    ]
  })
}

const resizeChart = () => trendChart?.resize()

watch(dateRange, fetchData)

onMounted(() => {
  fetchData()
  window.addEventListener('resize', resizeChart)
})

onUnmounted(() => {
  window.removeEventListener('resize', resizeChart)
  trendChart?.dispose()
})
</script>

<style scoped>
.ab-page {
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

.filter-actions {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
  justify-content: flex-end;
}

.experiment-select {
  width: 240px;
}

.section-row {
  width: 100%;
}

.metric-card :deep(.el-card__body) {
  min-height: 118px;
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 8px;
}

.metric-card span,
.conclusion-grid span {
  color: #667085;
  font-size: 13px;
}

.metric-card strong {
  color: #111827;
  font-size: 25px;
  line-height: 1.15;
}

.metric-card small {
  color: #667085;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.conclusion-panel {
  min-height: 320px;
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.conclusion-panel p {
  min-height: 60px;
  margin: 0;
  color: #344054;
  line-height: 1.7;
}

.conclusion-grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 10px;
}

.conclusion-grid div {
  display: flex;
  flex-direction: column;
  gap: 6px;
  min-width: 0;
  padding: 14px;
  background: #f8fafc;
  border: 1px solid #e6ebf2;
  border-radius: 8px;
}

.conclusion-grid strong {
  font-size: 20px;
}

.up {
  color: #16a34a !important;
}

.down {
  color: #dc2626 !important;
}

@media (max-width: 900px) {
  .filter-actions {
    justify-content: flex-start;
  }

  .experiment-select {
    width: 100%;
  }

  .conclusion-grid {
    grid-template-columns: 1fr;
  }
}
</style>
