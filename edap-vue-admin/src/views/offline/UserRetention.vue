<template>
  <el-card class="page-card">
    <template #header>
      <div class="toolbar">
        <div class="toolbar-title">
          <strong>用户留存分析</strong>
          <span>当前基于日活统计做近似留存估算；接入用户明细后可升级为真实 cohort 留存</span>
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
          <el-button @click="clearDate">全部日期</el-button>
          <el-button :disabled="!tableData.length" @click="handleExport">导出</el-button>
          <el-button type="primary" @click="fetchData">刷新</el-button>
        </div>
      </div>
    </template>

    <el-table :data="tableData" height="520" empty-text="暂无用户留存数据">
      <el-table-column prop="statDate" label="统计日期" width="130" />
      <el-table-column prop="cohortDate" label="队列日期" width="130" />
      <el-table-column prop="periodDays" label="留存天数" align="right" />
      <el-table-column prop="cohortSize" label="初始用户数" align="right" />
      <el-table-column prop="retainedUsers" label="留存用户数" align="right" />
      <el-table-column prop="retentionRate" label="留存率" align="right">
        <template #default="{ row }">
          <el-tag :type="Number(row.retentionRate) >= 50 ? 'success' : 'info'">
            {{ formatPercent(row.retentionRate) }}
          </el-tag>
        </template>
      </el-table-column>
    </el-table>
  </el-card>
</template>

<script setup>
import { ref } from 'vue'
import api from '../../api'
import { exportCsv } from '../../utils/exportCsv'

const statDate = ref('')
const tableData = ref([])

const formatPercent = (num) => `${Number(num || 0).toFixed(2).replace(/\.00$/, '')}%`
const exportColumns = [
  { label: '统计日期', prop: 'statDate' },
  { label: '队列日期', prop: 'cohortDate' },
  { label: '留存天数', prop: 'periodDays' },
  { label: '初始用户数', prop: 'cohortSize' },
  { label: '留存用户数', prop: 'retainedUsers' },
  { label: '留存率', formatter: row => formatPercent(row.retentionRate) }
]

const clearDate = () => {
  statDate.value = ''
  fetchData()
}

const handleExport = () => {
  exportCsv(`用户留存分析_${statDate.value || '全部日期'}`, exportColumns, tableData.value)
}

const fetchData = async () => {
  try {
    const params = {}
    if (statDate.value) params.statDate = statDate.value
    const res = await api.offline.getUserRetention(params)
    tableData.value = res.data || []
  } catch (error) {
    console.error('获取用户留存数据失败:', error)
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
</style>
