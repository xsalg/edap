<template>
  <div class="login-page">
    <section class="login-hero">
      <div class="hero-logo">EDAP</div>
      <h1>电商数据分析平台</h1>
      <p>统一查看实时分析、离线报表、销售预测和系统管理数据。</p>
    </section>

    <el-card class="login-card">
      <template #header>
        <div class="login-title">
          <strong>账号登录</strong>
          <span>默认测试账号：admin / admin123</span>
        </div>
      </template>

      <el-form ref="formRef" :model="form" :rules="rules" label-position="top">
        <el-form-item label="用户名" prop="username">
          <el-input v-model.trim="form.username" size="large" placeholder="请输入用户名" />
        </el-form-item>

        <el-form-item label="密码" prop="password">
          <el-input
            v-model="form.password"
            size="large"
            type="password"
            show-password
            placeholder="请输入密码"
            @keyup.enter="handleLogin"
          />
        </el-form-item>

        <el-button class="login-button" type="primary" size="large" :loading="loading" @click="handleLogin">
          登录
        </el-button>
      </el-form>
    </el-card>
  </div>
</template>

<script setup>
import { reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import api from '../api'

const router = useRouter()
const formRef = ref(null)
const loading = ref(false)

const form = reactive({
  username: 'admin',
  password: 'admin123'
})

const rules = {
  username: [{ required: true, message: '请输入用户名', trigger: 'blur' }],
  password: [{ required: true, message: '请输入密码', trigger: 'blur' }]
}

const handleLogin = async () => {
  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  loading.value = true
  try {
    const res = await api.auth.login(form)
    localStorage.setItem('accessToken', res.data.accessToken)
    localStorage.setItem('user', JSON.stringify(res.data.user))
    ElMessage.success('登录成功')
    router.push('/dashboard')
  } catch (error) {
    console.error('登录失败:', error)
  } finally {
    loading.value = false
  }
}
</script>

<style scoped>
.login-page {
  min-height: 100vh;
  display: grid;
  grid-template-columns: minmax(420px, 1.1fr) minmax(360px, 0.9fr);
  align-items: center;
  gap: 48px;
  padding: 56px 9vw;
  background:
    radial-gradient(circle at 18% 20%, rgba(37, 99, 235, 0.14), transparent 32%),
    linear-gradient(135deg, #eef4ff 0%, #f8fafc 55%, #edf7f5 100%);
}

.login-hero {
  max-width: 560px;
}

.hero-logo {
  width: 74px;
  height: 74px;
  display: grid;
  place-items: center;
  margin-bottom: 26px;
  color: #fff;
  background: #2563eb;
  border-radius: 14px;
  font-size: 24px;
  font-weight: 800;
}

.login-hero h1 {
  margin: 0;
  font-size: 42px;
  line-height: 1.18;
}

.login-hero p {
  max-width: 480px;
  margin: 18px 0 0;
  color: #475569;
  font-size: 16px;
  line-height: 1.8;
}

.login-card {
  width: 420px;
  border-radius: 10px;
  box-shadow: 0 24px 70px rgba(15, 23, 42, 0.14);
}

.login-title {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.login-title strong {
  font-size: 20px;
}

.login-title span {
  color: #667085;
  font-size: 13px;
}

.login-button {
  width: 100%;
  margin-top: 4px;
}

@media (max-width: 900px) {
  .login-page {
    grid-template-columns: 1fr;
    padding: 32px 20px;
  }

  .login-card {
    width: 100%;
  }
}
</style>
