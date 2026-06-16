/**
 * EDAP管理后台应用入口文件
 * 功能：
 * 1. 创建Vue应用实例
 * 2. 注册Pinia状态管理
 * 3. 注册Element Plus UI组件库
 * 4. 注册Element Plus图标
 * 5. 注册路由
 * 6. 挂载应用到DOM
 */
import { createApp } from 'vue'
import { createPinia } from 'pinia'
import ElementPlus from 'element-plus'
import 'element-plus/dist/index.css'
import * as ElementPlusIconsVue from '@element-plus/icons-vue'
import router from './router'
import App from './App.vue'
import './styles/main.scss'

const app = createApp(App)
const pinia = createPinia()

for (const [key, component] of Object.entries(ElementPlusIconsVue)) {
  app.component(key, component)
}

app.use(pinia)
app.use(router)
app.use(ElementPlus)

app.mount('#app')