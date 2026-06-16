<template>
  <el-card class="page-card">
    <template #header>
      <div class="toolbar">
        <div class="toolbar-title">
          <strong>销售预测</strong>
          <span>默认展示今天及未来日期的预测销售额、订单数和置信区间</span>
        </div>
        <div class="actions">
          <el-button :disabled="!tableData.length" @click="handleExport">导出</el-button>
          <el-button type="primary" plain @click="fetchData">刷新</el-button>
        </div>
      </div>
    </template>

    <div ref="chartRef" class="chart-panel forecast-chart"></div>

    <div class="basis-panel">
      <div class="basis-card" v-for="item in forecastBasis" :key="item.title">
        <span>{{ item.title }}</span>
        <strong>{{ item.value }}</strong>
        <small>{{ item.desc }}</small>
      </div>
    </div>

    <el-table :data="tableData" height="320" empty-text="暂无销售预测数据">
      <el-table-column prop="forecastDate" label="日期" width="130" />
      <el-table-column prop="predictedAmount" label="预测金额" align="right">
        <template #default="{ row }">{{ formatMoney(row.predictedAmount) }}</template>
      </el-table-column>
      <el-table-column prop="predictedOrders" label="预测订单数" align="right" />
      <el-table-column prop="lowerBound" label="金额下限" align="right">
        <template #default="{ row }">{{ formatMoney(row.lowerBound) }}</template>
      </el-table-column>
      <el-table-column prop="upperBound" label="金额上限" align="right">
        <template #default="{ row }">{{ formatMoney(row.upperBound) }}</template>
      </el-table-column>
    </el-table>
  </el-card>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'
import * as echarts from 'echarts'
import api from '../../api'
import { exportCsv } from '../../utils/exportCsv'

const chartRef = ref(null)
const tableData = ref([])
let chart = null

const formatMoney = (num) => `¥${Number(num || 0).toLocaleString(undefined, { maximumFractionDigits: 2 })}`
const formatPercent = (num) => `${Number(num || 0).toFixed(1)}%`
const exportColumns = [
  { label: '日期', prop: 'forecastDate' },
  { label: '预测金额', formatter: row => formatMoney(row.predictedAmount) },
  { label: '预测订单数', prop: 'predictedOrders' },
  { label: '金额下限', formatter: row => formatMoney(row.lowerBound) },
  { label: '金额上限', formatter: row => formatMoney(row.upperBound) }
]

const forecastBasis = computed(() => {
  const rows = tableData.value
  const avgAmount = rows.length
    ? rows.reduce((sum, row) => sum + Number(row.predictedAmount || 0), 0) / rows.length
    : 0
  const avgOrders = rows.length
    ? rows.reduce((sum, row) => sum + Number(row.predictedOrders || 0), 0) / rows.length
    : 0
  const avgBand = rows.length
    ? rows.reduce((sum, row) => {
        const amount = Number(row.predictedAmount || 0)
        if (!amount) return sum
        return sum + (Number(row.upperBound || 0) - Number(row.lowerBound || 0)) / amount * 100
      }, 0) / rows.length
    : 0

  return [
    { title: '预测口径', value: '离线日销售汇总', desc: '基于历史销售额、订单数和近期趋势生成' },
    { title: '平均预测销售额', value: formatMoney(avgAmount), desc: '当前预测周期内的日均金额' },
    { title: '平均预测订单数', value: Math.round(avgOrders).toLocaleString(), desc: '用于校验金额预测的订单规模' },
    { title: '置信区间宽度', value: formatPercent(avgBand), desc: '上下限差异越小，预测越稳定' }
  ]
})

const fetchData = async () => {
  try {
    const res = await api.offline.getSalesForecast()
    tableData.value = res.data || []
    renderChart()
  } catch (error) {
    console.error('获取销售预测数据失败:', error)
  }
}

const handleExport = () => {
  exportCsv(`销售预测_${new Date().toISOString().slice(0, 10)}`, exportColumns, tableData.value)
}

const renderChart = () => {
  if (!chartRef.value) return
  chart?.dispose()
  chart = echarts.init(chartRef.value)

  chart.setOption({
    tooltip: { trigger: 'axis' },
    legend: { data: ['预测金额', '金额上限', '金额下限'], top: 0 },
    grid: { left: 64, right: 28, top: 48, bottom: 36 },
    xAxis: {
      type: 'category',
      data: tableData.value.map(item => item.forecastDate),
      axisTick: { show: false }
    },
    yAxis: { type: 'value', axisLabel: { formatter: '¥{value}' } },
    series: [
      {
        name: '预测金额',
        type: 'line',
        smooth: true,
        symbolSize: 7,
        data: tableData.value.map(item => Number(item.predictedAmount || 0)),
        lineStyle: { width: 3, color: '#2563eb' }
      },
      {
        name: '金额上限',
        type: 'line',
        smooth: true,
        data: tableData.value.map(item => Number(item.upperBound || 0)),
        lineStyle: { type: 'dashed', color: '#16a34a' }
      },
      {
        name: '金额下限',
        type: 'line',
        smooth: true,
        data: tableData.value.map(item => Number(item.lowerBound || 0)),
        lineStyle: { type: 'dashed', color: '#dc2626' }
      }
    ]
  })
}

const resizeChart = () => chart?.resize()

onMounted(() => {
  fetchData()
  window.addEventListener('resize', resizeChart)
})

onUnmounted(() => {
  window.removeEventListener('resize', resizeChart)
  chart?.dispose()
})
</script>

<style scoped>
.forecast-chart {
  margin-bottom: 16px;
}

.actions {
  display: flex;
  align-items: center;
  gap: 10px;
}

.basis-panel {
  display: grid;
  grid-template-columns: repeat(4, minmax(160px, 1fr));
  gap: 12px;
  margin-bottom: 16px;
}

.basis-card {
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 14px 16px;
  background: #f8fafc;
  border: 1px solid #e6ebf2;
  border-radius: 8px;
}

.basis-card span,
.basis-card small {
  color: #667085;
  font-size: 12px;
}

.basis-card strong {
  color: #1f2937;
  font-size: 18px;
}

@media (max-width: 1100px) {
  .basis-panel {
    grid-template-columns: repeat(2, minmax(160px, 1fr));
  }
}
</style>
