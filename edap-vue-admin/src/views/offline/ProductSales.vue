<template>
  <el-card class="page-card product-sales-card">
    <template #header>
      <div class="toolbar">
        <div class="toolbar-title">
          <strong>商品销售报表</strong>
          <span>查看商品销量和销售额；退款数量与退款率待接入退款明细后展示</span>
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
          <el-input v-model.trim="keyword" placeholder="搜索商品/类目" clearable class="keyword-input" />
          <el-button @click="clearDate">全部日期</el-button>
          <el-segmented v-model="sortOrder" :options="sortOptions" />
          <el-button :disabled="!filteredRows.length" @click="handleExport">导出</el-button>
          <el-button type="primary" @click="fetchData">刷新</el-button>
        </div>
      </div>
    </template>

    <el-table :data="filteredRows" height="560" empty-text="暂无商品销售数据" class="product-sales-table">
      <el-table-column prop="statDate" label="日期" width="140" sortable />
      <el-table-column prop="productName" label="商品名称" min-width="260" show-overflow-tooltip />
      <el-table-column prop="categoryName" label="类目" min-width="160" />
      <el-table-column prop="salesCount" label="销售数量" width="130" align="right" />
      <el-table-column prop="salesAmount" label="销售金额" width="170" align="right">
        <template #default="{ row }">{{ formatMoney(row.salesAmount) }}</template>
      </el-table-column>
      <el-table-column prop="refundCount" label="退款数量" width="130" align="right">
        <template #default="{ row }">{{ hasRefundMetrics ? row.refundCount : '--' }}</template>
      </el-table-column>
      <el-table-column prop="refundRate" label="退款率" width="120" align="right">
        <template #default="{ row }">{{ hasRefundMetrics ? formatPercent(row.refundRate) : '--' }}</template>
      </el-table-column>
    </el-table>
  </el-card>
</template>

<script setup>
import { computed, ref } from 'vue'
import api from '../../api'
import { exportCsv } from '../../utils/exportCsv'

const statDate = ref('')
const keyword = ref('')
const tableData = ref([])
const sortOrder = ref('desc')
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

const filteredRows = computed(() => {
  const key = keyword.value.toLowerCase()
  if (!key) return sortedRows.value
  return sortedRows.value.filter(row =>
    String(row.productName || '').toLowerCase().includes(key) ||
    String(row.categoryName || '').toLowerCase().includes(key) ||
    String(row.productId || '').includes(key)
  )
})

const hasRefundMetrics = computed(() =>
  tableData.value.some(row =>
    Number(row.refundCount || 0) > 0 || Number(row.refundRate || 0) > 0
  )
)

const formatMoney = (num) => `¥${Number(num || 0).toLocaleString(undefined, { maximumFractionDigits: 2 })}`
const formatPercent = (num) => `${Number(num || 0).toFixed(2).replace(/\.00$/, '')}%`
const exportColumns = [
  { label: '日期', prop: 'statDate' },
  { label: '商品名称', prop: 'productName' },
  { label: '类目', prop: 'categoryName' },
  { label: '销售数量', prop: 'salesCount' },
  { label: '销售金额', formatter: row => formatMoney(row.salesAmount) },
  { label: '退款数量', formatter: row => hasRefundMetrics.value ? row.refundCount : '' },
  { label: '退款率', formatter: row => hasRefundMetrics.value ? formatPercent(row.refundRate) : '' }
]

const clearDate = () => {
  statDate.value = ''
  fetchData()
}

const handleExport = () => {
  exportCsv(`商品销售报表_${statDate.value || '全部日期'}`, exportColumns, filteredRows.value)
}

const fetchData = async () => {
  try {
    const params = { limit: 300 }
    if (statDate.value) params.statDate = statDate.value
    const res = await api.offline.getProductSales(params)
    tableData.value = res.data || []
  } catch (error) {
    console.error('获取商品销售报表失败:', error)
  }
}

fetchData()
</script>

<style scoped>
.product-sales-card {
  max-width: none;
}

:deep(.product-sales-card .el-card__body) {
  padding-left: 24px;
  padding-right: 24px;
}

.actions {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
  justify-content: flex-end;
  max-width: 1000px;
}

.keyword-input {
  width: 260px;
}

.product-sales-table {
  width: 100%;
}

:deep(.product-sales-table .el-table__cell) {
  padding-left: 14px;
  padding-right: 14px;
}

@media (max-width: 1280px) {
  .actions {
    justify-content: flex-start;
    max-width: none;
  }
}
</style>
