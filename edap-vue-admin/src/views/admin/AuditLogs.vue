<template>
  <el-card class="page-card">
    <template #header>
      <div class="toolbar">
        <div class="toolbar-title">
          <strong>审计日志</strong>
          <span>查看用户登录、管理操作和接口访问记录</span>
        </div>
        <div class="actions">
          <el-input
            v-model.trim="username"
            placeholder="搜索用户名"
            clearable
            style="width: 220px"
            @clear="handleSearch"
            @keyup.enter="handleSearch"
          />
          <el-button @click="handleSearch">查询</el-button>
          <el-button type="primary" plain @click="fetchData">刷新</el-button>
        </div>
      </div>
    </template>

    <el-table :data="tableData" height="560" empty-text="暂无审计日志">
      <el-table-column prop="id" label="ID" width="90" />
      <el-table-column prop="username" label="用户名" width="130" />
      <el-table-column prop="action" label="操作" width="140">
        <template #default="{ row }">
          <el-tag :type="actionTagType(row.action)">{{ row.action }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column prop="resourceType" label="资源类型" width="120" />
      <el-table-column prop="resourceId" label="资源ID" width="100" />
      <el-table-column prop="requestMethod" label="方法" width="90" />
      <el-table-column prop="requestPath" label="请求路径" min-width="260" show-overflow-tooltip />
      <el-table-column prop="ipAddress" label="IP地址" width="150" />
      <el-table-column prop="createdAt" label="时间" width="180" />
    </el-table>

    <el-pagination
      v-model:current-page="pagination.page"
      v-model:page-size="pagination.pageSize"
      :page-sizes="[10, 20, 50]"
      :total="pagination.total"
      layout="total, sizes, prev, pager, next"
      @size-change="handlePageSizeChange"
      @current-change="fetchData"
    />
  </el-card>
</template>

<script setup>
import { reactive, ref } from 'vue'
import api from '../../api'

const username = ref('')
const tableData = ref([])

const pagination = reactive({
  page: 1,
  pageSize: 20,
  total: 0
})

const actionTagType = (action) => {
  if (String(action).includes('LOGIN')) return 'success'
  if (String(action).includes('DELETE')) return 'danger'
  if (String(action).includes('UPDATE')) return 'warning'
  return 'info'
}

const fetchData = async () => {
  try {
    const res = await api.admin.getAuditLogs({
      page: pagination.page,
      pageSize: pagination.pageSize,
      username: username.value
    })
    tableData.value = res.data?.list || []
    pagination.total = res.data?.total || 0
  } catch (error) {
    console.error('获取审计日志失败:', error)
  }
}

const handleSearch = () => {
  pagination.page = 1
  fetchData()
}

const handlePageSizeChange = () => {
  pagination.page = 1
  fetchData()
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
