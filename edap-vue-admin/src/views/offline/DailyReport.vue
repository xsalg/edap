<template>
  <el-card class="page-card">
    <template #header>
      <div class="toolbar">
        <div class="toolbar-title">
          <strong>用户行为日报</strong>
          <span>默认展示最近离线分析结果；跳出率、停留时长、访问页数需接入会话明细后才能准确计算</span>
        </div>
        <div class="actions">
          <el-date-picker
            v-model="dateRange"
            type="daterange"
            value-format="YYYY-MM-DD"
            range-separator="至"
            start-placeholder="开始日期"
            end-placeholder="结束日期"
            clearable
            @change="handleFilterChange"
          />
          <el-button @click="resetFilter">全部日期</el-button>
          <el-segmented v-model="sortOrder" :options="sortOptions" @change="handleSortChange" />
          <el-button :disabled="!sortedRows.length" @click="handleExport">导出</el-button>
          <el-button type="primary" @click="fetchData">刷新</el-button>
        </div>
      </div>
    </template>

    <el-table :data="pagedRows" empty-text="暂无用户行为日报数据">
      <el-table-column prop="statDate" label="日期" width="130" sortable />
      <el-table-column prop="totalPv" label="浏览量(PV)" align="right" />
      <el-table-column prop="totalUv" label="访客数(UV)" align="right" />
      <el-table-column prop="bounceRate" label="跳出率" align="right">
        <template #default="{ row }">{{ hasSessionMetrics ? formatPercent(row.bounceRate) : '--' }}</template>
      </el-table-column>
      <el-table-column prop="avgDurationSeconds" label="平均时长(秒)" align="right">
        <template #default="{ row }">{{ hasSessionMetrics ? row.avgDurationSeconds : '--' }}</template>
      </el-table-column>
      <el-table-column prop="avgPagesPerVisit" label="平均访问页数" align="right">
        <template #default="{ row }">{{ hasSessionMetrics ? row.avgPagesPerVisit : '--' }}</template>
      </el-table-column>
    </el-table>

    <el-pagination
      v-model:current-page="pagination.page"
      :page-size="pagination.pageSize"
      :total="sortedRows.length"
      layout="total, prev, pager, next"
      class="table-pagination"
    />
  </el-card>
</template>

<script setup>
import { computed, reactive, ref } from 'vue'
import api from '../../api'
import { exportCsv } from '../../utils/exportCsv'

const dateRange = ref([])
const tableData = ref([])
const sortOrder = ref('desc')
const pagination = reactive({ page: 1, pageSize: 10 })
const sortOptions = [
  { label: '日期降序', value: 'desc' },
  { label: '日期升序', value: 'asc' }
]

const sortedRows = computed(() =>
  tableData.value.slice().sort((a, b) => {
    const left = new Date(a.statDate || 0).getTime()
    const right = new Date(b.statDate || 0).getTime()
    return sortOrder.value === 'asc' ? left - right : right - left
  })
)

const pagedRows = computed(() => {
  const start = (pagination.page - 1) * pagination.pageSize
  return sortedRows.value.slice(start, start + pagination.pageSize)
})

const hasSessionMetrics = computed(() =>
  tableData.value.some(row =>
    Number(row.bounceRate || 0) > 0 ||
    Number(row.avgDurationSeconds || 0) > 0 ||
    Number(row.avgPagesPerVisit || 0) > 0
  )
)

const formatPercent = (num) => `${Number(num || 0).toFixed(2).replace(/\.00$/, '')}%`
const exportColumns = [
  { label: '日期', prop: 'statDate' },
  { label: '浏览量(PV)', prop: 'totalPv' },
  { label: '访客数(UV)', prop: 'totalUv' },
  { label: '跳出率', formatter: row => hasSessionMetrics.value ? formatPercent(row.bounceRate) : '' },
  { label: '平均时长(秒)', formatter: row => hasSessionMetrics.value ? row.avgDurationSeconds : '' },
  { label: '平均访问页数', formatter: row => hasSessionMetrics.value ? row.avgPagesPerVisit : '' }
]

const handleFilterChange = () => {
  pagination.page = 1
  fetchData()
}

const handleSortChange = () => {
  pagination.page = 1
}

const resetFilter = () => {
  dateRange.value = []
  pagination.page = 1
  fetchData()
}

const handleExport = () => {
  exportCsv(`用户行为日报_${new Date().toISOString().slice(0, 10)}`, exportColumns, sortedRows.value)
}

const fetchData = async () => {
  try {
    const params = {}
    if (dateRange.value?.length === 2) {
      params.startDate = dateRange.value[0]
      params.endDate = dateRange.value[1]
    }
    const res = await api.offline.getDailyReport(params)
    tableData.value = res.data || []
  } catch (error) {
    console.error('获取用户行为日报失败:', error)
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

.table-pagination {
  margin-top: 18px;
}
</style>
