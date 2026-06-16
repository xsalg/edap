/**
 * API客户端模块
 * 封装Axios实例，提供统一的API请求处理
 * 包含认证、实时数据、离线报表、推荐系统、管理员接口
 */
import axios from 'axios'
import { ElMessage } from 'element-plus'
import router from '../router'

/**
 * 创建Axios实例
 * baseURL: API基础路径，timeout: 请求超时时间
 */
const api = axios.create({
  baseURL: '/api/v1',
  timeout: 10000
})

/**
 * 请求拦截器
 * 自动添加JWT Token到请求头
 */
api.interceptors.request.use(config => {
  const token = localStorage.getItem('accessToken')
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

/**
 * 响应拦截器
 * 统一处理响应错误，如401跳转登录，错误提示等
 */
api.interceptors.response.use(
  response => {
    const res = response.data
    if (res.code !== 200) {
      ElMessage.error(res.message || 'Request failed')
      return Promise.reject(new Error(res.message))
    }
    return res
  },
  error => {
    if (error.response?.status === 401) {
      localStorage.removeItem('accessToken')
      localStorage.removeItem('user')
      router.push('/login')
    }
    ElMessage.error(error.response?.data?.message || error.message)
    return Promise.reject(error)
  }
)

export default {
  /**
   * 认证相关接口
   * login: 用户登录，返回accessToken和用户信息
   * register: 用户注册
   * logout: 用户登出
   * me: 获取当前用户信息
   * changePassword: 修改密码
   */
  auth: {
    login: (data) => api.post('/auth/login', data),
    register: (data) => api.post('/auth/register', data),
    logout: () => api.post('/auth/logout'),
    me: () => api.get('/auth/me'),
    changePassword: (data) => api.post('/auth/change-password', data)
  },

  /**
   * 实时数据接口
   * getSalesSummary: 获取实时销售汇总（时间窗口内的订单数、金额）
   * getHotProducts: 获取热销商品排行
   * getCategoryStats: 获取类目统计数据（PV、UV）
   * getUserActivity: 获取用户活动数据（活跃用户数、新增用户数）
   * getConversionFunnel: 获取转化漏斗数据（浏览->点击->加购->购买）
   * getRegionSales: 获取区域销售分布
   * getChannelStats: 获取渠道/设备活跃统计
   */
  realtime: {
    getSalesSummary: () => api.get('/realtime/sales-summary'),
    getHotProducts: () => api.get('/realtime/hot-products'),
    getCategoryStats: () => api.get('/realtime/category-stats'),
    getUserActivity: () => api.get('/realtime/user-activity'),
    getConversionFunnel: () => api.get('/realtime/conversion-funnel'),
    getRegionSales: () => api.get('/realtime/region-sales'),
    getChannelStats: () => api.get('/realtime/channel-stats')
  },

  /**
   * 离线报表接口
   * getDailyReport: 获取用户行为日报（PV、UV、跳出率、平均时长等）
   * getUserRetention: 获取用户留存数据
   * getRfmAnalysis: 获取RFM用户分群数据
   * getProductSales: 获取商品销售报表
   * getSalesForecast: 获取销售预测数据（未来7天）
   * queryByCondition: 条件查询离线数据
   */
  offline: {
    getDailyReport: (params) => api.get('/offline/daily-report', { params }),
    getUserRetention: (params) => api.get('/offline/user-retention', { params }),
    getRfmAnalysis: (params) => api.get('/offline/rfm-analysis', { params }),
    getProductSales: (params) => api.get('/offline/product-sales', { params }),
    getSalesForecast: () => api.get('/offline/sales-forecast'),
    queryByCondition: (data) => api.post('/offline/query/condition', data)
  },

  analysis: {
    getOverview: (params) => api.get('/analysis/overview', { params }),
    getTrend: (params) => api.get('/analysis/trend', { params }),
    getCategory: (params) => api.get('/analysis/category', { params }),
    getChannel: (params) => api.get('/analysis/channel', { params }),
    getFunnel: (params) => api.get('/analysis/funnel', { params }),
    getUserSegments: (params) => api.get('/analysis/user-segments', { params }),
    getRepurchase: (params) => api.get('/analysis/repurchase', { params }),
    getDataQuality: (params) => api.get('/analysis/data-quality', { params }),
    getAbTest: (params) => api.get('/analysis/ab-test', { params })
  },

  /**
   * 推荐系统接口
   * get: 获取商品推荐列表
   * recordFeedback: 记录用户反馈（点击、购买等行为）
   * refresh: 刷新推荐模型
   */
  recommendation: {
    get: (params) => api.get('/recommendations', { params }),
    recordFeedback: (data) => api.post('/recommendations/feedback', data),
    refresh: () => api.post('/recommendations/refresh')
  },

  /**
   * 管理员接口
   * getUsers: 获取用户列表（分页、关键词搜索）
   * createUser: 创建新用户
   * updateUser: 更新用户信息
   * deleteUser: 删除用户
   * getRoles: 获取角色列表
   * getAuditLogs: 获取审计日志
   */
  admin: {
    getUsers: (params) => api.get('/admin/users', { params }),
    createUser: (data) => api.post('/admin/users', data),
    updateUser: (id, data) => api.put(`/admin/users/${id}`, data),
    deleteUser: (id) => api.delete(`/admin/users/${id}`),
    getRoles: () => api.get('/admin/roles'),
    getAuditLogs: (params) => api.get('/admin/audit-logs', { params })
  }
}
