<template>
  <el-card class="page-card">
    <template #header>
      <div class="toolbar">
        <div class="toolbar-title">
          <strong>用户管理</strong>
          <span>管理登录账号、角色和启用状态</span>
        </div>
        <div class="actions">
          <el-input
            v-model.trim="keyword"
            placeholder="搜索用户名/邮箱/姓名"
            clearable
            style="width: 240px"
            @clear="handleSearch"
            @keyup.enter="handleSearch"
          />
          <el-button @click="handleSearch">查询</el-button>
          <el-button type="primary" @click="showCreateDialog">创建用户</el-button>
        </div>
      </div>
    </template>

    <el-table :data="tableData" height="560" empty-text="暂无用户数据">
      <el-table-column prop="id" label="ID" width="90" />
      <el-table-column prop="username" label="用户名" min-width="130" />
      <el-table-column prop="realName" label="姓名" min-width="120" />
      <el-table-column prop="email" label="邮箱" min-width="190" show-overflow-tooltip />
      <el-table-column prop="roleId" label="角色" width="130">
        <template #default="{ row }">
          <el-tag>{{ getRoleName(row.roleId) }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column prop="status" label="状态" width="100">
        <template #default="{ row }">
          <el-tag :type="row.status === 1 ? 'success' : 'danger'">
            {{ row.status === 1 ? '正常' : '禁用' }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column prop="lastLoginTime" label="最后登录" width="180">
        <template #default="{ row }">{{ row.lastLoginTime || '-' }}</template>
      </el-table-column>
      <el-table-column prop="createdAt" label="创建时间" width="180">
        <template #default="{ row }">{{ row.createdAt || '-' }}</template>
      </el-table-column>
      <el-table-column label="操作" width="160" fixed="right">
        <template #default="{ row }">
          <el-button size="small" @click="showEditDialog(row)">编辑</el-button>
          <el-button size="small" type="danger" plain @click="handleDelete(row)">删除</el-button>
        </template>
      </el-table-column>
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

    <el-dialog v-model="dialogVisible" :title="dialogTitle" width="520px" destroy-on-close>
      <el-form ref="formRef" :model="form" :rules="rules" label-width="96px">
        <el-form-item label="用户名" prop="username">
          <el-input v-model.trim="form.username" :disabled="Boolean(form.id)" placeholder="请输入用户名" />
        </el-form-item>
        <el-form-item v-if="!form.id" label="密码" prop="password">
          <el-input v-model="form.password" type="password" show-password placeholder="请输入初始密码" />
        </el-form-item>
        <el-form-item v-else label="新密码">
          <el-input v-model="form.password" type="password" show-password placeholder="不修改请留空" />
        </el-form-item>
        <el-form-item label="邮箱">
          <el-input v-model.trim="form.email" placeholder="请输入邮箱" />
        </el-form-item>
        <el-form-item label="姓名">
          <el-input v-model.trim="form.realName" placeholder="请输入真实姓名" />
        </el-form-item>
        <el-form-item label="角色" prop="roleId">
          <el-select v-model="form.roleId" style="width: 100%">
            <el-option label="超级管理员" :value="1" />
            <el-option label="数据分析师" :value="2" />
            <el-option label="运营人员" :value="3" />
            <el-option label="访客" :value="4" />
          </el-select>
        </el-form-item>
        <el-form-item label="状态" prop="status">
          <el-radio-group v-model="form.status">
            <el-radio :label="1">正常</el-radio>
            <el-radio :label="0">禁用</el-radio>
          </el-radio-group>
        </el-form-item>
      </el-form>

      <template #footer>
        <el-button @click="dialogVisible = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="handleSubmit">保存</el-button>
      </template>
    </el-dialog>
  </el-card>
</template>

<script setup>
import { reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import api from '../../api'

const keyword = ref('')
const tableData = ref([])
const dialogVisible = ref(false)
const dialogTitle = ref('创建用户')
const formRef = ref(null)
const saving = ref(false)

const pagination = reactive({
  page: 1,
  pageSize: 20,
  total: 0
})

const form = reactive({
  id: null,
  username: '',
  password: '',
  email: '',
  realName: '',
  roleId: 3,
  status: 1
})

const rules = {
  username: [{ required: true, message: '请输入用户名', trigger: 'blur' }],
  password: [{ required: true, message: '请输入密码', trigger: 'blur' }],
  roleId: [{ required: true, message: '请选择角色', trigger: 'change' }]
}

const getRoleName = (roleId) => {
  const roles = { 1: '超级管理员', 2: '数据分析师', 3: '运营人员', 4: '访客' }
  return roles[roleId] || '未知角色'
}

const resetForm = () => {
  Object.assign(form, {
    id: null,
    username: '',
    password: '',
    email: '',
    realName: '',
    roleId: 3,
    status: 1
  })
}

const fetchData = async () => {
  try {
    const res = await api.admin.getUsers({
      page: pagination.page,
      pageSize: pagination.pageSize,
      keyword: keyword.value
    })
    tableData.value = res.data?.list || []
    pagination.total = res.data?.total || 0
  } catch (error) {
    console.error('获取用户列表失败:', error)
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

const showCreateDialog = () => {
  resetForm()
  dialogTitle.value = '创建用户'
  dialogVisible.value = true
}

const showEditDialog = (row) => {
  resetForm()
  Object.assign(form, {
    id: row.id,
    username: row.username,
    password: '',
    email: row.email || '',
    realName: row.realName || '',
    roleId: row.roleId,
    status: row.status
  })
  dialogTitle.value = '编辑用户'
  dialogVisible.value = true
}

const handleSubmit = async () => {
  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  saving.value = true
  try {
    const payload = { ...form }
    if (form.id && !payload.password) delete payload.password

    if (form.id) {
      await api.admin.updateUser(form.id, payload)
      ElMessage.success('用户已更新')
    } else {
      await api.admin.createUser(payload)
      ElMessage.success('用户已创建')
    }

    dialogVisible.value = false
    fetchData()
  } catch (error) {
    console.error('保存用户失败:', error)
  } finally {
    saving.value = false
  }
}

const handleDelete = async (row) => {
  try {
    await ElMessageBox.confirm(`确定要删除用户「${row.username}」吗？`, '删除确认', { type: 'warning' })
    await api.admin.deleteUser(row.id)
    ElMessage.success('用户已删除')
    fetchData()
  } catch (error) {
    if (error !== 'cancel') console.error('删除用户失败:', error)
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
