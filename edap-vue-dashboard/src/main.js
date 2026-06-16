/**
 * 数据大屏应用入口文件
 * 创建Vue应用并挂载到DOM
 */
import { createApp } from 'vue'
import Dashboard from './views/Dashboard.vue'

const app = createApp(Dashboard)
app.mount('#app')