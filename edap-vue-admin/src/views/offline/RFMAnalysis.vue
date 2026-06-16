<template>
  <el-card class="page-card">
    <template #header>
      <div class="toolbar">
        <div class="toolbar-title">
          <strong>RFM商品分群</strong>
          <span>当前按商品维度做 RFM 分群，默认展示最近一个已计算统计日</span>
        </div>
        <div class="actions">
          <el-date-picker
            v-model="statDate"
            type="date"
            value-format="YYYY-MM-DD"
            placeholder="统计日期"
            clearable
            @change="fetchData"
          />
          <el-select v-model="segmentFilter" placeholder="全部分群" clearable style="width: 180px" @change="fetchData">
            <el-option label="高价值商品" value="高价值商品" />
            <el-option label="高销售额商品" value="高销售额商品" />
            <el-option label="高频销售商品" value="高频销售商品" />
            <el-option label="新品潜力商品" value="新品潜力商品" />
            <el-option label="普通商品" value="普通商品" />
          </el-select>
          <el-button @click="resetFilter">最近一期</el-button>
          <el-button :disabled="!tableData.length" @click="handleExport">导出</el-button>
          <el-button type="primary" @click="fetchData">刷新</el-button>
        </div>
      </div>
    </template>

    <div class="summary-strip">
      <div v-for="item in segmentSummary" :key="item.name" class="summary-item">
        <span>{{ item.name }}</span>
        <strong>{{ item.count }}</strong>
      </div>
    </div>

    <el-table :data="tableData" height="560" empty-text="当前筛选条件下暂无 RFM 数据">
      <el-table-column prop="userId" label="商品ID" width="120" />
      <el-table-column prop="segmentName" label="商品分群" min-width="140">
        <template #default="{ row }">
          <el-tag :type="segmentTagType(row.segmentName)">{{ row.segmentName }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column prop="recencyDays" label="R(最近销售)" width="120" align="right" />
      <el-table-column prop="frequencyCount" label="F(销售频率)" width="120" align="right" />
      <el-table-column prop="monetaryAmount" label="M(销售金额)" width="150" align="right">
        <template #default="{ row }">{{ formatMoney(row.monetaryAmount) }}</template>
      </el-table-column>
      <el-table-column prop="rScore" label="R评分" width="90" align="right" />
      <el-table-column prop="fScore" label="F评分" width="90" align="right" />
      <el-table-column prop="mScore" label="M评分" width="90" align="right" />
      <el-table-column prop="rfmScore" label="RFM评分" width="110" align="right" />
      <el-table-column prop="segmentValue" label="商品价值" width="110" />
      <el-table-column prop="statDate" label="统计日期" width="120" />
    </el-table>
  </el-card>
</template>

<script setup>
import { computed, ref } from 'vue'
import api from '../../api'
import { exportCsv } from '../../utils/exportCsv'

const statDate = ref('')
const segmentFilter = ref('')
const tableData = ref([])
const allRows = ref([])

const segmentSummary = computed(() => {
  const counts = allRows.value.reduce((acc, row) => {
    const name = row.segmentName || '未分群'
    acc[name] = (acc[name] || 0) + 1
    return acc
  }, {})
  return Object.entries(counts).map(([name, count]) => ({ name, count }))
})

const formatMoney = (num) => `¥${Number(num || 0).toLocaleString(undefined, { maximumFractionDigits: 2 })}`
const exportColumns = [
  { label: '商品ID', prop: 'userId' },
  { label: '商品分群', prop: 'segmentName' },
  { label: 'R(最近销售)', prop: 'recencyDays' },
  { label: 'F(销售频率)', prop: 'frequencyCount' },
  { label: 'M(销售金额)', formatter: row => formatMoney(row.monetaryAmount) },
  { label: 'R评分', prop: 'rScore' },
  { label: 'F评分', prop: 'fScore' },
  { label: 'M评分', prop: 'mScore' },
  { label: 'RFM评分', prop: 'rfmScore' },
  { label: '商品价值', prop: 'segmentValue' },
  { label: '统计日期', prop: 'statDate' }
]

const segmentTagType = (name) => {
  if (name === '高价值商品') return 'success'
  if (name === '高销售额商品') return 'warning'
  if (name === '高频销售商品') return 'primary'
  if (name === '新品潜力商品') return 'danger'
  return 'info'
}

const resetFilter = () => {
  statDate.value = ''
  segmentFilter.value = ''
  fetchData()
}

const handleExport = () => {
  const suffix = [statDate.value || '最近一期', segmentFilter.value || '全部分群'].join('_')
  exportCsv(`RFM商品分群_${suffix}`, exportColumns, tableData.value)
}

const fetchAllSummary = async () => {
  try {
    const params = {}
    if (statDate.value) params.statDate = statDate.value
    const res = await api.offline.getRfmAnalysis(params)
    allRows.value = res.data || []
  } catch (error) {
    console.error('获取RFM汇总失败:', error)
  }
}

const fetchData = async () => {
  try {
    const params = {}
    if (statDate.value) params.statDate = statDate.value
    if (segmentFilter.value) params.segment = segmentFilter.value
    const res = await api.offline.getRfmAnalysis(params)
    tableData.value = res.data || []
    await fetchAllSummary()
  } catch (error) {
    console.error('获取RFM分群数据失败:', error)
  }
}

fetchData()
</script>

<style scoped>
.actions {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
}

.summary-strip {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
  gap: 10px;
  margin-bottom: 16px;
}

.summary-item {
  padding: 12px 14px;
  border: 1px solid #e6ebf2;
  border-radius: 8px;
  background: #f8fafc;
}

.summary-item span {
  display: block;
  color: #667085;
  font-size: 13px;
}

.summary-item strong {
  display: block;
  margin-top: 6px;
  font-size: 22px;
}
</style>
