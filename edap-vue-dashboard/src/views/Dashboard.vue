<template>
  <div class="dashboard" :class="isOfflineView ? 'offline-theme' : 'realtime-theme'">
    <header class="topbar">
      <div class="brand">
        <span class="overline">{{ isOfflineView ? 'EDAP OFFLINE ANALYSIS' : 'EDAP REALTIME ANALYSIS' }}</span>
        <h1>{{ isOfflineView ? '经营复盘数据大屏' : '电商实时运营大屏' }}</h1>
        <p>{{ isOfflineView ? '主屏只呈现复盘核心结论，完整日报、预测、留存进入二级明细查看。' : '主屏聚焦实时销售、商品、区域和链路诊断，其他维度进入二级明细查看。' }}</p>
        <div class="run-state">
          <i></i>
          <span>{{ isOfflineView ? '离线数据已同步' : '实时数据采集中' }}</span>
        </div>
      </div>
      <div class="topbar-meta">
        <div class="meta-card wide">
          <span>{{ isOfflineView ? '数据周期' : '最新数据窗口' }}</span>
          <strong>{{ analysisPeriod }}</strong>
        </div>
      </div>
    </header>

    <section class="kpi-grid compact-kpis">
      <article v-for="metric in activeMetrics" :key="metric.label" class="kpi-card">
        <div class="kpi-head">
          <span>{{ metric.label }}</span>
          <b>{{ metric.icon }}</b>
        </div>
        <strong>{{ metric.value }}</strong>
        <small>{{ metric.desc }}</small>
      </article>
    </section>

    <main v-if="!isOfflineView" class="screen-grid focused-grid">
      <article class="panel primary-panel">
        <PanelTitle title="实时销售窗口" subtitle="最近连续窗口 GMV 变化" tag="CORE 01" />
        <div v-show="hasSalesTrend" ref="salesTrendRef" class="chart"></div>
        <div v-if="!hasSalesTrend" class="empty-state">
          <strong>{{ currentSalesWindow.timeRange }}</strong>
          <span>等待更多实时窗口形成趋势</span>
        </div>
        <DetailButton label="窗口明细" @click="openDetail('sales')" />
      </article>

      <article class="panel table-panel">
        <PanelTitle title="热销商品" subtitle="当前窗口销量 Top 7" tag="CORE 02" />
        <div class="rank-list main-rank">
          <div v-for="(product, index) in hotProducts.slice(0, 7)" :key="`${product.productId}-${index}`" class="rank-row">
            <b>{{ index + 1 }}</b>
            <span>{{ product.productName || '未命名商品' }}</span>
            <strong>{{ formatNumber(product.salesCount) }}</strong>
          </div>
        </div>
        <DetailButton label="商品明细" @click="openDetail('products')" />
      </article>

      <article class="panel table-panel">
        <PanelTitle title="区域销售" subtitle="当前区域销售排名" tag="CORE 03" />
        <div class="data-table scroll-data-table">
          <div v-for="(item, index) in regionBreakdown" :key="item.provinceName" class="data-row ranking-data-row">
            <b>{{ index + 1 }}</b>
            <span>{{ item.provinceName || '未知区域' }}</span>
            <strong>{{ formatCurrency(item.salesAmount) }}</strong>
            <em>{{ item.share }}%</em>
          </div>
        </div>
        <DetailButton label="区域明细" @click="openDetail('regions')" />
      </article>

      <article class="panel action-panel">
        <PanelTitle title="运营诊断" subtitle="二级界面查看完整维度" tag="DETAIL" />
        <div class="diagnosis-grid">
          <div>
            <span>榜单销量</span>
            <strong>{{ formatNumber(hotProductSummary.totalCount) }}</strong>
          </div>
          <div>
            <span>榜首占比</span>
            <strong>{{ hotProductSummary.topShare }}%</strong>
          </div>
          <div>
            <span>覆盖类目</span>
            <strong>{{ hotProductSummary.categoryCount }}</strong>
          </div>
          <div>
            <span>活跃用户</span>
            <strong>{{ formatNumber(summaryData.activeUsers) }}</strong>
          </div>
        </div>
        <div class="detail-actions">
          <button type="button" @click="openDetail('category')">类目流量</button>
          <button type="button" @click="openDetail('orders')">订单支付</button>
          <button type="button" @click="openDetail('funnel')">转化漏斗</button>
          <button type="button" @click="openDetail('sales')">销售窗口</button>
        </div>
      </article>
    </main>

    <main v-else class="screen-grid focused-grid">
      <article class="panel primary-panel">
        <PanelTitle title="PV / UV 趋势" subtitle="最近 14 天访问表现" tag="CORE 01" />
        <div ref="offlineTrendRef" class="chart"></div>
        <DetailButton label="日报明细" @click="openDetail('daily')" />
      </article>

      <article class="panel table-panel">
        <PanelTitle title="商品销售" subtitle="离线商品销售排名" tag="CORE 02" />
        <div class="data-table">
          <div v-for="(item, index) in productSales.slice(0, 8)" :key="item.productName" class="data-row ranking-data-row">
            <b>{{ index + 1 }}</b>
            <span>{{ item.productName || '未命名商品' }}</span>
            <strong>{{ formatCurrency(item.salesAmount) }}</strong>
            <em>{{ formatNumber(item.salesCount) }}</em>
          </div>
        </div>
        <DetailButton label="商品明细" @click="openDetail('offlineProducts')" />
      </article>

      <article class="panel table-panel">
        <PanelTitle title="销售预测" subtitle="未来预测周期" tag="CORE 03" />
        <div class="data-table">
          <div v-for="item in forecastRows.slice(0, 8)" :key="item.forecastDate" class="data-row">
            <span>{{ formatDateText(item.forecastDate) }}</span>
            <strong>{{ formatCurrency(item.predictedAmount) }}</strong>
            <em>{{ formatCurrency(item.upperBound) }}</em>
          </div>
        </div>
        <DetailButton label="预测明细" @click="openDetail('forecast')" />
      </article>

      <article class="panel action-panel">
        <PanelTitle title="经营诊断" subtitle="复盘结论与二级界面入口" tag="DETAIL" />
        <div class="diagnosis-grid">
          <div><span>统计日期</span><strong>{{ offlineInsight.latestDate }}</strong></div>
          <div><span>预测天数</span><strong>{{ offlineInsight.forecastDays }} 天</strong></div>
          <div><span>Top 商品</span><strong>{{ offlineInsight.topProduct }}</strong></div>
          <div><span>留存率</span><strong>{{ offlineInsight.retentionRate }}%</strong></div>
        </div>
        <div class="detail-actions">
          <button type="button" @click="openDetail('daily')">访问日报</button>
          <button type="button" @click="openDetail('offlineProducts')">商品销售</button>
          <button type="button" @click="openDetail('forecast')">销售预测</button>
          <button type="button" @click="openDetail('retention')">用户留存</button>
        </div>
      </article>
    </main>

    <div v-if="detailVisible" class="detail-mask" @click.self="closeDetail">
      <section class="detail-dialog" :class="{ 'map-detail-dialog': detailType === 'regions' }">
        <header>
          <div>
            <span>DETAIL VIEW</span>
            <h2>{{ detailTitle }}</h2>
          </div>
          <button type="button" aria-label="关闭" @click="closeDetail">×</button>
        </header>
        <div class="detail-content">
          <div v-if="detailType === 'regions' && regionMapPoints.length" class="region-map-view">
            <div class="region-map-stage">
              <div ref="regionMapChartRef" class="region-map-chart"></div>
            </div>
            <aside class="region-map-side">
              <section>
                <span>覆盖区域</span>
                <strong>{{ regionMapSummary.count }} 个</strong>
              </section>
              <section>
                <span>累计销售额</span>
                <strong>{{ formatCurrency(regionMapSummary.salesAmount) }}</strong>
              </section>
              <section>
                <span>累计订单数</span>
                <strong>{{ formatNumber(regionMapSummary.orderCount) }}</strong>
              </section>
              <div class="map-legend">
                <span><i class="sales-bar"></i>销售额</span>
                <span><i class="orders-bar"></i>订单数</span>
              </div>
              <div class="region-side-list">
                <div v-for="(item, index) in regionMapPoints.slice(0, 8)" :key="item.provinceName">
                  <b>{{ index + 1 }}</b>
                  <span>{{ item.provinceName }}</span>
                  <strong>{{ item.share }}%</strong>
                </div>
              </div>
            </aside>
          </div>
          <table v-else-if="detailRows.length" class="detail-table">
            <thead>
              <tr>
                <th v-for="column in detailColumns" :key="column.key">{{ column.label }}</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="(row, index) in detailRows" :key="index">
                <td v-for="column in detailColumns" :key="column.key">{{ formatDetailCell(row, column) }}</td>
              </tr>
            </tbody>
          </table>
          <div v-else class="empty-detail">等待数据同步</div>
        </div>
      </section>
    </div>
  </div>
</template>

<script setup>
import { computed, defineComponent, h, nextTick, onMounted, onUnmounted, ref } from 'vue'
import * as echarts from 'echarts'
import axios from 'axios'
import chinaGeoJson from '../assets/china.geo.json'

echarts.registerMap('chinaSalesMap', chinaGeoJson)

const PanelTitle = defineComponent({
  props: { title: String, subtitle: String, tag: String },
  setup(props) {
    return () => h('div', { class: 'panel-title' }, [
      h('div', [h('h3', props.title), h('span', props.subtitle)]),
      h('b', props.tag)
    ])
  }
})

const DetailButton = defineComponent({
  props: { label: String },
  emits: ['click'],
  setup(props, { emit }) {
    return () => h('button', { class: 'detail-btn', type: 'button', onClick: () => emit('click') }, props.label)
  }
})

const API_BASE = '/api/v1'
const DASHBOARD_TOKEN_KEY = 'dashboardAccessToken'
const api = axios.create({ baseURL: API_BASE, timeout: 10000 })

api.interceptors.request.use(config => {
  const token = localStorage.getItem(DASHBOARD_TOKEN_KEY)
  if (token) config.headers.Authorization = `Bearer ${token}`
  return config
})

const routeParams = new URLSearchParams(window.location.search)
const isEmbed = routeParams.get('embed') === '1'
const isOfflineView = ref(isEmbed || routeParams.get('view') === 'offline')
document.title = isOfflineView.value ? '离线经营分析大屏 - EDAP' : '实时经营指挥大屏 - EDAP'

const salesTrendRef = ref(null)
const categoryPieRef = ref(null)
const regionRef = ref(null)
const regionMapChartRef = ref(null)
const funnelRef = ref(null)
const offlineTrendRef = ref(null)
const forecastRef = ref(null)
const offlineProductRef = ref(null)
const retentionRef = ref(null)

let salesTrendChart = null
let categoryPieChart = null
let regionChart = null
let regionMapChart = null
let funnelChart = null
let offlineTrendChart = null
let forecastChart = null
let offlineProductChart = null
let retentionChart = null

const summaryData = ref({ totalAmount: 0, totalOrders: 0, avgOrderAmount: 0, activeUsers: 0 })
const salesWindows = ref([])
const hotProducts = ref([])
const categoryStats = ref([])
const regionSales = ref([])
const conversionFunnel = ref([])
const orderStatusRows = ref([])
const paymentRows = ref([])
const dailyReports = ref([])
const productSales = ref([])
const forecastRows = ref([])
const retentionRows = ref([])
const detailVisible = ref(false)
const detailType = ref('')

const formatNumber = value => Number(value || 0).toLocaleString('zh-CN', { maximumFractionDigits: 2 })
const formatCurrency = value => `¥${formatNumber(value)}`
const formatPercent = value => `${Number(value || 0).toLocaleString('zh-CN', { maximumFractionDigits: 2 })}%`
const percentDelta = (current, previous) => previous ? ((current - previous) / previous) * 100 : 0
const clampProgress = value => {
  const numericValue = Number(value || 0)
  if (numericValue <= 0) return 0
  return Math.max(8, Math.min(100, Math.round(numericValue)))
}
const formatDateText = value => value ? String(value).slice(0, 10) : '等待数据同步'
const formatDateTimeText = value => value ? String(value).replace('T', ' ').slice(0, 16) : '等待数据同步'
const parseWindowDate = value => {
  if (!value) return null
  const parsed = new Date(String(value).replace('T', ' '))
  return Number.isNaN(parsed.getTime()) ? null : parsed
}
const formatTrendTick = (value, withDate = false) => {
  const date = parseWindowDate(value)
  if (!date) return '--:--'
  const pad = number => String(number).padStart(2, '0')
  const time = `${pad(date.getHours())}:${pad(date.getMinutes())}`
  return withDate ? `${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${time}` : time
}
const formatWindowRange = (start, end) => {
  const startDate = parseWindowDate(start)
  const endDate = parseWindowDate(end)
  const sameDate = startDate && endDate && startDate.toDateString() === endDate.toDateString()
  const startLabel = formatTrendTick(start, !sameDate)
  const endLabel = end ? formatTrendTick(end, false) : ''
  return endLabel ? `${startLabel} - ${endLabel}` : startLabel
}
const formatTrendWindowLabel = item => {
  const endLabel = item.windowEnd ? formatTrendTick(item.windowEnd, false) : ''
  return endLabel ? `${formatTrendTick(item.windowStart)}-${endLabel}` : formatTrendTick(item.windowStart)
}
const continuousSalesRows = rows => {
  const ordered = rows
    .slice()
    .filter(item => Number(item.totalAmount || 0) > 0 || Number(item.totalOrders || 0) > 0)
    .sort((a, b) => new Date(b.windowStart) - new Date(a.windowStart))
  if (!ordered.length) return []
  const result = [ordered[0]]
  for (let index = 1; index < ordered.length; index += 1) {
    const previousTime = parseWindowDate(result[result.length - 1].windowStart)?.getTime()
    const currentTime = parseWindowDate(ordered[index].windowStart)?.getTime()
    if (!previousTime || !currentTime) break
    if (Math.round((previousTime - currentTime) / 60000) > 5) break
    result.push(ordered[index])
  }
  return result.reverse().slice(-6)
}

const analysisPeriod = computed(() => {
  if (isOfflineView.value) {
    const latestDate = dailyReports.value[0]?.statDate
    const forecastStart = forecastRows.value[0]?.forecastDate
    const forecastEnd = forecastRows.value[forecastRows.value.length - 1]?.forecastDate
    if (forecastStart && forecastEnd) return `${formatDateText(latestDate)} / 预测 ${formatDateText(forecastStart)} 至 ${formatDateText(forecastEnd)}`
    return formatDateText(latestDate)
  }
  const latestWindow = salesWindows.value[0]
  if (!latestWindow?.windowStart) return '等待实时窗口数据'
  const start = formatDateTimeText(latestWindow.windowStart)
  const end = latestWindow.windowEnd ? formatDateTimeText(latestWindow.windowEnd) : ''
  return end ? `${start} 至 ${end}` : start
})

const activeMetrics = computed(() => {
  if (!isOfflineView.value) {
    return [
      { icon: 'GMV', label: '总销售额', value: formatCurrency(summaryData.value.totalAmount), progress: clampProgress(summaryData.value.totalAmount / 10000), desc: '当前销售窗口累计金额' },
      { icon: 'ORD', label: '订单数', value: formatNumber(summaryData.value.totalOrders), progress: clampProgress(summaryData.value.totalOrders), desc: '当前窗口订单规模' },
      { icon: 'AOV', label: '客单价', value: formatCurrency(summaryData.value.avgOrderAmount), progress: clampProgress(summaryData.value.avgOrderAmount / 10), desc: '销售额 / 订单数' },
      { icon: 'UV', label: '活跃用户', value: formatNumber(summaryData.value.activeUsers), progress: clampProgress(summaryData.value.activeUsers), desc: '实时活跃访问用户' }
    ]
  }
  const latest = dailyReports.value[0] || {}
  const previous = dailyReports.value[1] || {}
  const salesAmount = productSales.value.reduce((sum, item) => sum + Number(item.salesAmount || 0), 0)
  const predicted = forecastRows.value.reduce((sum, item) => sum + Number(item.predictedAmount || 0), 0)
  return [
    { icon: 'PV', label: '最新日报 PV', value: formatNumber(latest.totalPv), progress: clampProgress((latest.totalPv || 0) / 1000), desc: `较上一日 ${percentDelta(latest.totalPv, previous.totalPv).toFixed(1)}%` },
    { icon: 'UV', label: '最新日报 UV', value: formatNumber(latest.totalUv), progress: clampProgress((latest.totalUv || 0) / 500), desc: `较上一日 ${percentDelta(latest.totalUv, previous.totalUv).toFixed(1)}%` },
    { icon: 'GMV', label: '商品销售额', value: formatCurrency(salesAmount), progress: clampProgress(salesAmount / 10000), desc: '离线商品销售累计' },
    { icon: 'FC', label: '预测销售额', value: formatCurrency(predicted), progress: clampProgress(predicted / 10000), desc: '未来预测周期累计' }
  ]
})

const hasSalesTrend = computed(() => salesWindows.value.length >= 2)
const currentSalesWindow = computed(() => {
  const latest = salesWindows.value[0] || {}
  const orderCount = Number(latest.orderCount || 0)
  const totalAmount = Number(latest.totalAmount || 0)
  return {
    timeRange: latest.timeRange || '等待实时窗口数据',
    orderCount,
    totalAmount,
    avgOrderAmount: orderCount ? totalAmount / orderCount : 0
  }
})
const hotProductSummary = computed(() => {
  const totalCount = hotProducts.value.reduce((sum, item) => sum + Number(item.salesCount || 0), 0)
  const topCount = Number(hotProducts.value[0]?.salesCount || 0)
  const categories = new Set(hotProducts.value.map(item => item.categoryName).filter(Boolean))
  return { totalCount, topShare: totalCount ? ((topCount / totalCount) * 100).toFixed(1) : '0.0', categoryCount: categories.size }
})
const regionBreakdown = computed(() => {
  const rows = regionSales.value.slice().sort((a, b) => Number(b.salesAmount || 0) - Number(a.salesAmount || 0))
  const totalAmount = rows.reduce((sum, item) => sum + Number(item.salesAmount || 0), 0)
  return rows.map(item => ({ ...item, share: totalAmount ? ((Number(item.salesAmount || 0) / totalAmount) * 100).toFixed(1) : '0.0' }))
})
const normalizeProvinceName = value => String(value || '')
  .replace(/省|市|自治区|壮族|回族|维吾尔|特别行政区/g, '')
  .trim()
const provinceGeoMeta = chinaGeoJson.features.reduce((result, feature) => {
  const fullName = feature.properties?.name || ''
  const name = normalizeProvinceName(fullName)
  result[name] = {
    fullName,
    center: feature.properties?.center || feature.properties?.centroid || [105, 35]
  }
  return result
}, {})
const mapBarOffsets = {
  北京: [-58, -34],
  天津: [-28, 0],
  河北: [-42, 20],
  山东: [24, -34],
  江苏: [38, -4],
  上海: [56, 18],
  浙江: [38, 42],
  福建: [24, 42],
  安徽: [-34, 10],
  河南: [-42, -18],
  湖北: [18, 18],
  湖南: [-28, 32],
  江西: [30, 12],
  广东: [-14, 50],
  重庆: [-48, -8],
  四川: [-88, 0],
  陕西: [-70, -34],
  辽宁: [28, -32],
  吉林: [24, -24],
  黑龙江: [18, -16],
  香港: [30, 34],
  澳门: [12, 46],
  台湾: [26, 28],
  海南: [-10, 28]
}
const getRegionOrderCount = item => Number(item.orderCount ?? item.totalOrders ?? item.orders ?? 0)
const regionMapPoints = computed(() => {
  const maxSales = Math.max(...regionBreakdown.value.map(item => Number(item.salesAmount || 0)), 1)
  const maxOrders = Math.max(...regionBreakdown.value.map(getRegionOrderCount), 1)
  return regionBreakdown.value.map(item => {
    const provinceName = normalizeProvinceName(item.provinceName)
    const geoMeta = provinceGeoMeta[provinceName]
    const [lng, lat] = geoMeta?.center || [105, 35]
    const salesAmount = Number(item.salesAmount || 0)
    const orderCount = getRegionOrderCount(item)
    return {
      ...item,
      provinceName,
      mapName: geoMeta?.fullName || item.provinceName,
      value: [lng, lat, salesAmount, orderCount, Math.max(18, Math.round((salesAmount / maxSales) * 100)), Math.max(18, Math.round((orderCount / maxOrders) * 100)), item.share, ...(mapBarOffsets[provinceName] || [10, -18])],
      offset: mapBarOffsets[provinceName] || [10, -18],
      salesAmount,
      orderCount,
      salesBar: Math.max(18, Math.round((salesAmount / maxSales) * 100)),
      ordersBar: Math.max(18, Math.round((orderCount / maxOrders) * 100))
    }
  })
})
const regionMapSummary = computed(() => ({
  count: regionMapPoints.value.length,
  salesAmount: regionMapPoints.value.reduce((sum, item) => sum + Number(item.salesAmount || 0), 0),
  orderCount: regionMapPoints.value.reduce((sum, item) => sum + Number(item.orderCount || 0), 0)
}))
const offlineChanges = computed(() => {
  const latest = dailyReports.value[0] || {}
  const previous = dailyReports.value[1] || {}
  const rows = [
    { label: 'PV 环比', delta: percentDelta(latest.totalPv, previous.totalPv) },
    { label: 'UV 环比', delta: percentDelta(latest.totalUv, previous.totalUv) },
    { label: '预测均值', delta: forecastRows.value.length ? forecastRows.value.reduce((sum, row) => sum + Number(row.predictedAmount || 0), 0) / forecastRows.value.length : 0 },
    { label: '销量覆盖', delta: productSales.value.reduce((sum, row) => sum + Number(row.salesCount || 0), 0) }
  ]
  return rows.map(item => ({ ...item, deltaText: item.label.includes('环比') ? `${item.delta.toFixed(1)}%` : formatNumber(item.delta), progress: clampProgress(Math.abs(item.delta)) }))
})
const offlineInsight = computed(() => {
  const latest = dailyReports.value[0] || {}
  const topProduct = productSales.value.slice().sort((a, b) => Number(b.salesAmount || 0) - Number(a.salesAmount || 0))[0]
  const retention = retentionRows.value[0] || {}
  return {
    latestDate: formatDateText(latest.statDate),
    forecastDays: forecastRows.value.length,
    topProduct: topProduct?.productName || '等待数据',
    retentionRate: formatNumber(retention.retentionRate || retention.day1RetentionRate || 0)
  }
})

const loginForDashboard = async () => {
  const response = await axios.post(`${API_BASE}/auth/login`, { username: 'admin', password: 'admin123' })
  const token = response.data?.data?.accessToken
  if (token) localStorage.setItem(DASHBOARD_TOKEN_KEY, token)
}
const unwrapData = (settledResult, fallback = []) => settledResult.status === 'fulfilled' ? (settledResult.value?.data?.data ?? fallback) : fallback

const fetchData = async () => {
  try {
    const results = await Promise.allSettled([
      api.get('/realtime/sales-summary'),
      api.get('/realtime/hot-products'),
      api.get('/realtime/region-sales'),
      api.get('/realtime/user-activity'),
      api.get('/realtime/conversion-funnel'),
      api.get('/realtime/order-status'),
      api.get('/realtime/payment-methods'),
      api.get('/offline/daily-report'),
      api.get('/realtime/category-stats'),
      api.get('/offline/product-sales', { params: { limit: 300 } }),
      api.get('/offline/sales-forecast'),
      api.get('/offline/user-retention')
    ])
    if (results.find(result => result.status === 'rejected' && result.reason?.response?.status === 401)) {
      localStorage.removeItem(DASHBOARD_TOKEN_KEY)
      await loginForDashboard()
      return fetchData()
    }
    const [salesRes, hotRes, regionRes, activityRes, funnelRes, statusRes, paymentRes, dailyRes, categoryRes, productRes, forecastRes, retentionRes] = results
    const salesData = unwrapData(salesRes)
    const latest = salesData[0] || {}
    const activityData = unwrapData(activityRes)
    summaryData.value = {
      totalAmount: latest.totalAmount || 0,
      totalOrders: latest.totalOrders || 0,
      avgOrderAmount: latest.avgOrderAmount || 0,
      activeUsers: activityData[0]?.activeUsers || 0
    }
    hotProducts.value = unwrapData(hotRes).slice(0, 20)
    regionSales.value = unwrapData(regionRes)
    conversionFunnel.value = unwrapData(funnelRes)
    orderStatusRows.value = unwrapData(statusRes)
    paymentRows.value = unwrapData(paymentRes)
    dailyReports.value = unwrapData(dailyRes).slice().sort((a, b) => new Date(b.statDate) - new Date(a.statDate))
    categoryStats.value = unwrapData(categoryRes, {})?.pv || []
    productSales.value = unwrapData(productRes)
    forecastRows.value = unwrapData(forecastRes)
    retentionRows.value = unwrapData(retentionRes)
    salesWindows.value = continuousSalesRows(salesData).slice().reverse().map(item => ({
      windowStart: item.windowStart,
      windowEnd: item.windowEnd,
      timeRange: formatWindowRange(item.windowStart, item.windowEnd),
      orderCount: Number(item.totalOrders || 0),
      totalAmount: Number(item.totalAmount || 0)
    }))
    renderCharts(salesData)
    if (detailVisible.value && detailType.value === 'regions') nextTick(initRegionMapDetailChart)
  } catch (error) {
    console.error('获取大屏数据失败:', error)
  }
}

const renderCharts = async (salesData = []) => {
  await nextTick()
  if (isOfflineView.value) {
    initOfflineTrendChart()
    forecastChart?.dispose()
    offlineProductChart?.dispose()
    retentionChart?.dispose()
  } else {
    hasSalesTrend.value ? initSalesTrendChart(salesData) : salesTrendChart?.dispose()
    categoryPieChart?.dispose()
    regionChart?.dispose()
    funnelChart?.dispose()
  }
}

const chartAnimation = { animationDuration: 1200, animationDurationUpdate: 1400, animationEasing: 'quarticOut', animationEasingUpdate: 'cubicInOut' }
const gridStyle = { left: 56, right: 24, top: 36, bottom: 42 }
const palette = ['#38bdf8', '#2dd4bf', '#fbbf24', '#fb7185', '#a78bfa', '#22d3ee']

const initSalesTrendChart = data => {
  if (!salesTrendRef.value) return
  salesTrendChart?.dispose()
  salesTrendChart = echarts.init(salesTrendRef.value)
  const rows = continuousSalesRows(data)
  salesTrendChart.setOption(lineOption(rows.map(formatTrendWindowLabel), rows.map(item => Number(item.totalAmount || 0)), '销售额', '#38bdf8', '¥', '销售窗口'))
}
const initCategoryPieChart = () => {
  if (!categoryPieRef.value) return
  categoryPieChart?.dispose()
  categoryPieChart = echarts.init(categoryPieRef.value)
  const data = categoryStats.value.map(item => ({ name: item.categoryName || '未知类目', value: Number(item.pvCount || 0) }))
  categoryPieChart.setOption(pieOption(data))
}
const initRegionChart = () => {
  if (!regionRef.value) return
  regionChart?.dispose()
  regionChart = echarts.init(regionRef.value)
  const data = regionSales.value.slice(0, 10).map(item => ({ name: item.provinceName, value: Number(item.salesAmount || 0) })).reverse()
  regionChart.setOption(barOption(data.map(item => item.name), data.map(item => item.value), '销售额', '#2dd4bf', true))
}
const initRegionMapDetailChart = () => {
  if (!regionMapChartRef.value) return
  regionMapChart?.dispose()
  regionMapChart = echarts.init(regionMapChartRef.value)
  const maxSales = Math.max(...regionMapPoints.value.map(item => Number(item.salesAmount || 0)), 1)
  regionMapChart.setOption({
    backgroundColor: 'transparent',
    tooltip: {
      trigger: 'item',
      backgroundColor: 'rgba(8,13,26,0.94)',
      borderColor: 'rgba(56,189,248,0.28)',
      textStyle: { color: '#e5edf7' },
      formatter: params => {
        const item = regionMapPoints.value.find(row => row.mapName === params.name || row.provinceName === params.name)
        if (!item) return params.name
        return `${item.provinceName}<br/>销售额：${formatCurrency(item.salesAmount)}<br/>订单数：${formatNumber(item.orderCount)} 单<br/>占比：${item.share}%`
      }
    },
    geo: {
      map: 'chinaSalesMap',
      roam: false,
      zoom: 1.08,
      top: 24,
      bottom: 18,
      left: 12,
      right: 12,
      itemStyle: {
        areaColor: 'rgba(8, 67, 104, 0.72)',
        borderColor: '#67e8f9',
        borderWidth: 1.15,
        shadowBlur: 18,
        shadowColor: 'rgba(56, 189, 248, 0.48)'
      },
      emphasis: {
        itemStyle: { areaColor: 'rgba(14, 165, 233, 0.72)' },
        label: { show: false }
      },
      label: {
        show: false
      }
    },
    visualMap: {
      show: false,
      min: 0,
      max: maxSales,
      inRange: { color: ['rgba(8,67,104,0.54)', 'rgba(14,165,233,0.82)', 'rgba(45,212,191,0.92)'] }
    },
    series: [
      {
        type: 'map',
        map: 'chinaSalesMap',
        geoIndex: 0,
        label: { show: false },
        emphasis: {
          label: {
            show: true,
            color: '#fff',
            fontSize: 12,
            fontWeight: 800,
            formatter: params => {
              const item = regionMapPoints.value.find(row => row.mapName === params.name || row.provinceName === params.name)
              return item?.provinceName || params.name
            }
          }
        },
        data: regionMapPoints.value.map(item => ({ name: item.mapName, value: item.salesAmount }))
      },
      {
        type: 'custom',
        coordinateSystem: 'geo',
        silent: false,
        zlevel: 4,
        data: regionMapPoints.value.map(item => ({
          name: item.provinceName,
          value: item.value,
          salesAmount: item.salesAmount,
          orderCount: item.orderCount
        })),
        renderItem: (params, api) => {
          const point = api.coord([api.value(0), api.value(1)])
          const salesHeight = Math.max(12, Math.round(api.value(4) * 0.48))
          const ordersHeight = Math.max(12, Math.round(api.value(5) * 0.48))
          const offsetX = Number(api.value(7) || 10)
          const offsetY = Number(api.value(8) || -18)
          const maxHeight = Math.max(salesHeight, ordersHeight)
          const barWidth = 5
          const barGap = 6
          const barGroupWidth = barWidth * 2 + barGap
          return {
            type: 'group',
            x: point[0],
            y: point[1],
            children: [
              {
                type: 'line',
                shape: { x1: 0, y1: 0, x2: offsetX + barGroupWidth / 2, y2: offsetY },
                style: { stroke: 'rgba(186,230,253,0.44)', lineWidth: 1 }
              },
              {
                type: 'circle',
                shape: { cx: 0, cy: 0, r: 3 },
                style: { fill: '#e0f2fe', shadowBlur: 8, shadowColor: 'rgba(56,189,248,0.72)' }
              },
              {
                type: 'rect',
                shape: { x: offsetX - 5, y: offsetY - maxHeight - 8, width: barGroupWidth + 10, height: maxHeight + 12, r: 7 },
                style: { fill: 'rgba(8,18,34,0.58)', stroke: 'rgba(103,232,249,0.22)', lineWidth: 1 }
              },
              {
                type: 'rect',
                shape: { x: offsetX, y: offsetY - salesHeight, width: barWidth, height: salesHeight },
                style: { fill: '#38bdf8', shadowBlur: 10, shadowColor: 'rgba(56,189,248,0.72)' }
              },
              {
                type: 'rect',
                shape: { x: offsetX + barWidth + barGap, y: offsetY - ordersHeight, width: barWidth, height: ordersHeight },
                style: { fill: '#fbbf24', shadowBlur: 10, shadowColor: 'rgba(251,191,36,0.62)' }
              },
              {
                type: 'line',
                shape: { x1: offsetX - 2, y1: offsetY, x2: offsetX + barGroupWidth + 2, y2: offsetY },
                style: { stroke: 'rgba(226,232,240,0.56)', lineWidth: 1 }
              }
            ]
          }
        }
      }
    ]
  })
}
const initFunnelChart = () => {
  if (!funnelRef.value) return
  funnelChart?.dispose()
  funnelChart = echarts.init(funnelRef.value)
  const data = conversionFunnel.value
    .slice()
    .sort((a, b) => Number(a.stepOrder || 0) - Number(b.stepOrder || 0))
    .map(item => ({ name: item.stepName, value: Number(item.userCount || 0), conversionRate: Number(item.conversionRate || 0) }))
  funnelChart.setOption({
    ...chartAnimation,
    color: palette.slice(0, 4),
    tooltip: tooltipItem(),
    series: [{
      type: 'funnel',
      left: '8%',
      top: 18,
      bottom: 10,
      width: '84%',
      sort: 'none',
      gap: 6,
      label: { color: '#f8fafc', fontSize: 12, formatter: '{b}' },
      labelLine: { lineStyle: { color: 'rgba(226,232,240,0.42)' } },
      itemStyle: { borderColor: '#07111f', borderWidth: 2 },
      data
    }]
  })
}
const initOfflineTrendChart = () => {
  if (!offlineTrendRef.value) return
  offlineTrendChart?.dispose()
  offlineTrendChart = echarts.init(offlineTrendRef.value)
  const rows = dailyReports.value.slice().reverse().slice(-14)
  offlineTrendChart.setOption({ ...lineOption(rows.map(item => item.statDate?.slice(5) || ''), rows.map(item => Number(item.totalPv || 0)), 'PV', '#38bdf8', ''), legend: legendStyle(), series: [lineSeries('PV', rows.map(item => Number(item.totalPv || 0)), '#38bdf8'), lineSeries('UV', rows.map(item => Number(item.totalUv || 0)), '#2dd4bf')] })
}
const initForecastChart = () => {
  if (!forecastRef.value) return
  forecastChart?.dispose()
  forecastChart = echarts.init(forecastRef.value)
  forecastChart.setOption({ ...chartAnimation, tooltip: tooltipAxis(), legend: legendStyle(), grid: { ...gridStyle, top: 48 }, xAxis: axisCategory(forecastRows.value.map(item => item.forecastDate?.slice(5) || '')), yAxis: axisValue('¥'), series: [lineSeries('预测金额', forecastRows.value.map(item => Number(item.predictedAmount || 0)), '#38bdf8'), lineSeries('上限', forecastRows.value.map(item => Number(item.upperBound || 0)), '#2dd4bf', true), lineSeries('下限', forecastRows.value.map(item => Number(item.lowerBound || 0)), '#fb7185', true)] })
}
const initOfflineProductChart = () => {
  if (!offlineProductRef.value) return
  offlineProductChart?.dispose()
  offlineProductChart = echarts.init(offlineProductRef.value)
  const data = productSales.value.slice().sort((a, b) => Number(b.salesAmount || 0) - Number(a.salesAmount || 0)).slice(0, 10).reverse()
  offlineProductChart.setOption(barOption(data.map(item => item.productName), data.map(item => Number(item.salesAmount || 0)), '销售额', '#2dd4bf', true))
}
const initRetentionChart = () => {
  if (!retentionRef.value) return
  retentionChart?.dispose()
  retentionChart = echarts.init(retentionRef.value)
  const rows = retentionRows.value.slice(0, 7).reverse()
  retentionChart.setOption(lineOption(rows.map(item => item.statDate?.slice(5) || ''), rows.map(item => Number(item.retentionRate || item.day1RetentionRate || 0)), '留存率', '#fbbf24', '%'))
}

const lineSeries = (name, data, color, dashed = false) => ({
  name,
  type: 'line',
  data,
  smooth: true,
  symbol: 'circle',
  symbolSize: 8,
  lineStyle: { width: 3, color, type: dashed ? 'dashed' : 'solid' },
  itemStyle: { color, borderColor: '#f8fafc', borderWidth: 2 },
  areaStyle: dashed ? undefined : { color: `${color}20` }
})
const lineOption = (labels, values, name, color, unit, xAxisName = '') => ({ ...chartAnimation, grid: { ...gridStyle, bottom: xAxisName ? 54 : gridStyle.bottom }, tooltip: tooltipAxis(), xAxis: { ...axisCategory(labels), name: xAxisName, nameLocation: 'middle', nameGap: 34, nameTextStyle: { color: '#8fa4c6' } }, yAxis: axisValue(unit), series: [lineSeries(name, values, color)] })
const pieOption = data => ({ ...chartAnimation, tooltip: tooltipItem('{b}: {c} ({d}%)'), legend: { bottom: 0, left: 'center', itemWidth: 10, itemHeight: 10, textStyle: { color: '#a8b6cf', fontSize: 11 } }, color: palette, series: [{ type: 'pie', radius: ['52%', '72%'], center: ['50%', '42%'], data, label: { color: '#dbeafe', fontSize: 11 }, itemStyle: { borderColor: '#07111f', borderWidth: 2 } }] })
const barOption = (labels, values, name, color, horizontal = false) => ({ ...chartAnimation, grid: { left: horizontal ? 86 : 56, right: 24, top: 28, bottom: 36 }, tooltip: tooltipAxis('shadow'), xAxis: horizontal ? axisValue('¥') : axisCategory(labels), yAxis: horizontal ? { ...axisCategory(labels), axisLabel: { color: '#b8c5dd', width: 74, overflow: 'truncate' } } : axisValue('¥'), series: [{ name, type: 'bar', data: values, barMaxWidth: 15, itemStyle: { color: barGradient(color), borderRadius: horizontal ? [0, 8, 8, 0] : [8, 8, 0, 0] } }] })
const barGradient = color => ({ type: 'linear', x: 0, y: 0, x2: 1, y2: 0, colorStops: [{ offset: 0, color }, { offset: 1, color: '#93c5fd' }] })
const tooltipAxis = (axisPointerType = 'line') => ({ trigger: 'axis', axisPointer: { type: axisPointerType }, backgroundColor: 'rgba(8,13,26,0.94)', borderColor: 'rgba(56,189,248,0.28)', textStyle: { color: '#e5edf7' } })
const tooltipItem = formatter => ({ trigger: 'item', formatter, backgroundColor: 'rgba(8,13,26,0.94)', borderColor: 'rgba(56,189,248,0.28)', textStyle: { color: '#e5edf7' } })
const legendStyle = () => ({ top: 0, right: 0, itemWidth: 12, itemHeight: 8, textStyle: { color: '#a8b6cf' } })
const axisCategory = data => ({ type: 'category', data, axisLine: { lineStyle: { color: 'rgba(148,163,184,0.28)' } }, axisTick: { show: false }, axisLabel: { color: '#b8c5dd', interval: 0 } })
const axisValue = unit => ({ type: 'value', minInterval: 1, splitLine: { lineStyle: { color: 'rgba(148,163,184,0.12)' } }, axisLine: { show: false }, axisTick: { show: false }, axisLabel: { color: '#8fa4c6', formatter: value => unit === '¥' ? `¥${value}` : `${value}${unit === '%' ? '%' : ''}` } })

const detailConfig = computed(() => {
  const map = {
    sales: { title: '销售窗口明细', columns: [{ key: 'timeRange', label: '窗口' }, { key: 'orderCount', label: '订单数' }, { key: 'totalAmount', label: '销售额', type: 'currency' }], rows: salesWindows.value },
    products: { title: '商品销售排行', columns: [{ key: 'rank', label: '排名' }, { key: 'productName', label: '商品' }, { key: 'categoryName', label: '类目' }, { key: 'salesCount', label: '销量' }, { key: 'salesAmount', label: '销售额', type: 'currency' }], rows: hotProducts.value.map((item, index) => ({ ...item, rank: index + 1 })) },
    regions: { title: '区域销售地图', columns: [{ key: 'provinceName', label: '省份' }, { key: 'orderCount', label: '订单数' }, { key: 'salesAmount', label: '销售额', type: 'currency' }, { key: 'share', label: '占比', suffix: '%' }], rows: regionBreakdown.value },
    category: { title: '类目流量明细', columns: [{ key: 'categoryName', label: '类目' }, { key: 'pvCount', label: 'PV' }, { key: 'uvCount', label: 'UV' }], rows: categoryStats.value },
    funnel: { title: '转化漏斗明细', columns: [{ key: 'stepName', label: '环节' }, { key: 'userCount', label: '用户数' }, { key: 'conversionRate', label: '转化率', suffix: '%' }], rows: conversionFunnel.value.slice().sort((a, b) => Number(a.stepOrder || 0) - Number(b.stepOrder || 0)) },
    orders: { title: '订单结构详情', columns: [{ key: 'name', label: '维度' }, { key: 'count', label: '订单数' }, { key: 'share', label: '占比', suffix: '%' }, { key: 'amount', label: '销售额', type: 'currency' }], rows: [...orderStatusRows.value.map(item => ({ name: item.statusName, count: item.orderCount, share: item.share, amount: item.salesAmount })), ...paymentRows.value.map(item => ({ name: item.paymentMethod, count: item.orderCount, share: item.share, amount: item.salesAmount }))] },
    daily: { title: '用户行为日报', columns: [{ key: 'statDate', label: '日期' }, { key: 'totalPv', label: 'PV' }, { key: 'totalUv', label: 'UV' }, { key: 'bounceRate', label: '跳出率', suffix: '%' }], rows: dailyReports.value },
    offlineProducts: { title: '商品销售明细', columns: [{ key: 'productName', label: '商品' }, { key: 'categoryName', label: '类目' }, { key: 'salesCount', label: '销量' }, { key: 'salesAmount', label: '销售额', type: 'currency' }], rows: productSales.value.slice(0, 30) },
    forecast: { title: '销售预测详情', columns: [{ key: 'forecastDate', label: '日期' }, { key: 'predictedAmount', label: '预测金额', type: 'currency' }, { key: 'lowerBound', label: '下限', type: 'currency' }, { key: 'upperBound', label: '上限', type: 'currency' }], rows: forecastRows.value },
    retention: { title: '用户留存详情', columns: [{ key: 'statDate', label: '日期' }, { key: 'cohortSize', label: '用户规模' }, { key: 'retainedUsers', label: '留存用户' }, { key: 'retentionRate', label: '留存率', suffix: '%' }], rows: retentionRows.value }
  }
  return map[detailType.value] || { title: '数据详情', columns: [], rows: [] }
})
const detailTitle = computed(() => detailConfig.value.title)
const detailColumns = computed(() => detailConfig.value.columns)
const detailRows = computed(() => detailConfig.value.rows)
const openDetail = type => {
  detailType.value = type
  detailVisible.value = true
  if (type === 'regions') nextTick(initRegionMapDetailChart)
}
const closeDetail = () => {
  detailVisible.value = false
  regionMapChart?.dispose()
  regionMapChart = null
}
const formatDetailCell = (row, column) => {
  const value = row[column.key]
  if (column.type === 'currency') return formatCurrency(value)
  return `${value ?? ''}${column.suffix || ''}`
}

const resizeCharts = () => [salesTrendChart, categoryPieChart, regionChart, funnelChart, offlineTrendChart, forecastChart, offlineProductChart, retentionChart, regionMapChart].forEach(chart => chart?.resize())
const disposeCharts = () => {
  ;[salesTrendChart, categoryPieChart, regionChart, funnelChart, offlineTrendChart, forecastChart, offlineProductChart, retentionChart, regionMapChart].forEach(chart => chart?.dispose())
  salesTrendChart = categoryPieChart = regionChart = funnelChart = offlineTrendChart = forecastChart = offlineProductChart = retentionChart = regionMapChart = null
}

let refreshTimer = null
onMounted(() => {
  loginForDashboard().finally(fetchData)
  refreshTimer = setInterval(fetchData, 12000)
  window.addEventListener('resize', resizeCharts)
})
onUnmounted(() => {
  if (refreshTimer) clearInterval(refreshTimer)
  window.removeEventListener('resize', resizeCharts)
  disposeCharts()
})
</script>

<style>
* { margin: 0; padding: 0; box-sizing: border-box; }
body {
  background: #050814;
  color: #f8fafc;
  font-family: Arial, "Microsoft YaHei", "PingFang SC", sans-serif;
  overflow: hidden;
}

.dashboard {
  height: 100vh;
  width: 100vw;
  min-width: 0;
  padding: 14px 18px 16px;
  display: grid;
  grid-template-rows: 76px 112px minmax(0, 1fr);
  gap: 12px;
  overflow: hidden;
  background:
    linear-gradient(115deg, rgba(20, 184, 166, 0.12), transparent 30%),
    linear-gradient(245deg, rgba(124, 58, 237, 0.12), transparent 34%),
    linear-gradient(180deg, rgba(245, 158, 11, 0.06), transparent 42%),
    repeating-linear-gradient(90deg, rgba(148, 163, 184, 0.025) 0 1px, transparent 1px 72px),
    repeating-linear-gradient(0deg, rgba(148, 163, 184, 0.025) 0 1px, transparent 1px 72px),
    #050814;
}

.topbar {
  display: grid;
  grid-template-columns: minmax(460px, 0.92fr) minmax(500px, 0.58fr);
  gap: 12px;
  min-height: 0;
}

.brand,
.meta-card,
.run-state,
.kpi-card,
.panel,
.detail-dialog {
  border: 1px solid rgba(125, 211, 252, 0.18);
  background: rgba(8, 18, 34, 0.82);
  box-shadow: 0 24px 72px rgba(0, 0, 0, 0.28);
  backdrop-filter: blur(14px);
}

.brand {
  position: relative;
  overflow: hidden;
  border-radius: 8px;
  padding: 12px 24px;
  background:
    linear-gradient(90deg, rgba(15, 23, 42, 0.96), rgba(14, 116, 144, 0.18), rgba(124, 58, 237, 0.12)),
    rgba(8, 18, 34, 0.82);
}

.brand::after {
  display: none;
}

.overline,
.panel-title b {
  color: #67e8f9;
  font-size: 12px;
  font-weight: 800;
  letter-spacing: 0;
}

.brand h1 {
  margin-top: 4px;
  font-size: clamp(28px, 2.1vw, 36px);
  line-height: 1;
  letter-spacing: 0;
}

.brand p {
  margin-top: 5px;
  color: #a8b6cf;
  font-size: 13px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.topbar-meta {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  grid-template-rows: 1fr;
  gap: 8px;
}

.meta-card,
.run-state {
  border-radius: 8px;
  padding: 7px 12px;
}

.meta-card.wide { grid-column: span 1; }
.meta-card span,
.kpi-card span,
.kpi-card small,
.panel-title span {
  color: #90a4c6;
  font-size: 12px;
}

.meta-card strong {
  display: block;
  margin-top: 3px;
  font-size: 15px;
  line-height: 1.2;
  text-align: right;
}

.run-state {
  position: absolute;
  right: 24px;
  top: 50%;
  width: clamp(220px, 22vw, 280px);
  height: 34px;
  padding: 0 14px;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  color: #dbeafe;
  font-weight: 800;
  transform: translateY(-50%);
  background: rgba(15, 23, 42, 0.52);
  border-color: rgba(52, 211, 153, 0.22);
  box-shadow: 0 14px 34px rgba(0, 0, 0, 0.22);
}

.run-state i {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: #34d399;
  box-shadow: 0 0 18px #34d399;
}

.kpi-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 12px;
  min-height: 0;
}

.kpi-card {
  position: relative;
  overflow: visible;
  border-radius: 8px;
  padding: 14px 18px;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
}

.kpi-card::before {
  content: '';
  position: absolute;
  inset: 0;
  background: linear-gradient(135deg, var(--accent-soft, rgba(56, 189, 248, 0.16)), transparent 56%);
  pointer-events: none;
}

.kpi-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  position: relative;
}

.kpi-head b {
  min-width: 42px;
  height: 24px;
  padding: 0 8px;
  display: grid;
  place-items: center;
  border-radius: 6px;
  background: var(--badge-bg, rgba(56, 189, 248, 0.13));
  color: #bae6fd;
  font-size: 12px;
}

.kpi-card > strong {
  position: relative;
  margin-top: 10px;
  font-size: clamp(25px, 2.05vw, 36px);
  line-height: 1.1;
  white-space: nowrap;
  overflow: visible;
  text-overflow: clip;
}

.kpi-card small {
  position: relative;
  margin-top: 6px;
}

.kpi-card:nth-child(1) {
  --accent-soft: rgba(56, 189, 248, 0.18);
  --badge-bg: rgba(56, 189, 248, 0.16);
}

.kpi-card:nth-child(2) {
  --accent-soft: rgba(45, 212, 191, 0.18);
  --badge-bg: rgba(45, 212, 191, 0.15);
}

.kpi-card:nth-child(3) {
  --accent-soft: rgba(245, 158, 11, 0.18);
  --badge-bg: rgba(245, 158, 11, 0.16);
}

.kpi-card:nth-child(4) {
  --accent-soft: rgba(168, 85, 247, 0.18);
  --badge-bg: rgba(168, 85, 247, 0.16);
}

.kpi-track {
  position: relative;
  height: 5px;
  margin-top: 10px;
  border-radius: 999px;
  background: rgba(148, 163, 184, 0.16);
  overflow: hidden;
}

.kpi-track i {
  display: block;
  height: 100%;
  border-radius: inherit;
  background: linear-gradient(90deg, #38bdf8, #2dd4bf, #fbbf24);
  transition: width 1.2s ease;
}

.screen-grid {
  min-height: 0;
  display: grid;
  gap: 12px;
}

.focused-grid {
  grid-template-columns: minmax(0, 1.08fr) minmax(430px, 0.92fr);
  grid-template-rows: minmax(0, 1fr) minmax(230px, 0.74fr);
}

.panel {
  min-width: 0;
  min-height: 0;
  overflow: hidden;
  border-radius: 8px;
  padding: 14px 18px;
  display: flex;
  flex-direction: column;
  position: relative;
}

.panel::before {
  content: '';
  position: absolute;
  inset: 0;
  border-top: 2px solid var(--panel-accent, rgba(103, 232, 249, 0.3));
  pointer-events: none;
}

.primary-panel {
  grid-row: 1 / 2;
  --panel-accent: rgba(56, 189, 248, 0.8);
}

.table-panel,
.action-panel {
  min-height: 0;
}

.table-panel:nth-of-type(2) {
  grid-column: 2;
  grid-row: 1;
  --panel-accent: rgba(45, 212, 191, 0.78);
}

.table-panel:nth-of-type(3) {
  grid-column: 1;
  grid-row: 2;
  --panel-accent: rgba(245, 158, 11, 0.78);
}

.action-panel {
  grid-column: 2;
  grid-row: 2;
  --panel-accent: rgba(168, 85, 247, 0.78);
}
.panel-title {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 14px;
  margin-bottom: 8px;
}

.panel-title h3 {
  font-size: clamp(18px, 1.28vw, 22px);
  line-height: 1.1;
  margin-bottom: 7px;
}

.chart {
  width: 100%;
  min-height: 0;
  flex: 1;
}

.hero-summary {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 8px;
  margin-bottom: 8px;
}

.hero-summary div {
  min-width: 0;
  padding: 9px 11px;
  border: 1px solid rgba(148, 163, 184, 0.14);
  border-radius: 8px;
  background: rgba(15, 23, 42, 0.42);
}

.hero-summary span {
  display: block;
  color: #90a4c6;
  font-size: 11px;
  margin-bottom: 5px;
}

.hero-summary strong {
  display: block;
  color: #f8fafc;
  font-size: clamp(15px, 1.1vw, 20px);
  line-height: 1.1;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.detail-btn {
  align-self: flex-end;
  flex: 0 0 30px;
  position: relative;
  z-index: 2;
  height: 30px;
  margin-top: 10px;
  padding: 0 14px;
  border: 1px solid rgba(103, 232, 249, 0.28);
  border-radius: 6px;
  background: rgba(14, 165, 233, 0.14);
  color: #bfdbfe;
  cursor: pointer;
  font-weight: 800;
}

.detail-btn:hover { background: rgba(14, 165, 233, 0.22); }

.empty-state {
  flex: 1;
  display: grid;
  place-items: center;
  gap: 14px;
  color: #a8b6cf;
  text-align: center;
}

.empty-state strong {
  color: #f8fafc;
  font-size: 24px;
}

.window-stats {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 10px;
  width: min(720px, 100%);
}

.window-stats b,
.rank-summary div,
.structure-grid section,
.summary-grid div {
  border: 1px solid rgba(148, 163, 184, 0.14);
  border-radius: 8px;
  background: rgba(15, 23, 42, 0.48);
}

.window-stats b {
  padding: 14px 10px;
  color: #e0f2fe;
}

.rank-summary {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 8px;
  margin-bottom: 12px;
}

.rank-summary div {
  padding: 12px;
}

.rank-summary span,
.summary-grid span {
  display: block;
  margin-bottom: 7px;
  color: #90a4c6;
  font-size: 12px;
}

.rank-summary strong,
.summary-grid strong {
  color: #f8fafc;
  font-size: 20px;
}

.rank-list {
  flex: 1;
  min-height: 0;
  display: grid;
  gap: 5px;
  overflow: hidden;
}

.rank-row {
  display: grid;
  grid-template-columns: 30px 1fr 60px;
  align-items: center;
  gap: 9px;
  min-height: 31px;
  border-bottom: 1px solid rgba(148, 163, 184, 0.1);
  color: #cbd5e1;
}

.main-rank .rank-row {
  min-height: 34px;
}

.table-panel .rank-list,
.table-panel .data-table {
  padding-bottom: 4px;
}

.data-table {
  flex: 1;
  min-height: 0;
  display: grid;
  align-content: start;
  gap: 6px;
  overflow: hidden;
}

.scroll-data-table {
  overflow-y: auto;
  padding-right: 6px;
  scrollbar-width: thin;
  scrollbar-color: rgba(45, 212, 191, 0.62) rgba(15, 23, 42, 0.28);
}

.scroll-data-table::-webkit-scrollbar {
  width: 6px;
}

.scroll-data-table::-webkit-scrollbar-track {
  background: rgba(15, 23, 42, 0.28);
  border-radius: 999px;
}

.scroll-data-table::-webkit-scrollbar-thumb {
  background: rgba(45, 212, 191, 0.62);
  border-radius: 999px;
}

.data-row {
  min-height: 34px;
  display: grid;
  grid-template-columns: 126px minmax(148px, 1fr) minmax(120px, 0.86fr);
  gap: 14px;
  align-items: center;
  padding: 0 10px 7px 2px;
  border-bottom: 1px solid rgba(148, 163, 184, 0.1);
  color: #cbd5e1;
}

.ranking-data-row {
  grid-template-columns: 30px minmax(126px, 0.68fr) minmax(148px, 1fr) minmax(92px, 0.64fr);
  padding-left: 0;
}

.data-row span,
.data-row strong,
.data-row em {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.data-row strong {
  color: #e0f2fe;
  text-align: left;
  font-style: normal;
}

.data-row em {
  color: #fbbf24;
  text-align: left;
  font-style: normal;
}

.diagnosis-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
  margin-bottom: 14px;
}

.diagnosis-grid div {
  min-width: 0;
  min-height: 74px;
  padding: 13px;
  border: 1px solid rgba(148, 163, 184, 0.14);
  border-radius: 8px;
  background: rgba(15, 23, 42, 0.44);
}

.diagnosis-grid span {
  display: block;
  margin-bottom: 10px;
  color: #90a4c6;
  font-size: 12px;
}

.diagnosis-grid strong {
  display: block;
  color: #f8fafc;
  font-size: clamp(16px, 1.35vw, 24px);
  line-height: 1.15;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.detail-actions {
  margin-top: auto;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
}

.detail-actions button {
  height: 38px;
  border: 1px solid rgba(103, 232, 249, 0.28);
  border-radius: 8px;
  background: rgba(14, 165, 233, 0.14);
  color: #dbeafe;
  cursor: pointer;
  font-weight: 800;
}

.detail-actions button:hover {
  background: rgba(14, 165, 233, 0.24);
}

.rank-row b,
.ranking-data-row b {
  width: 24px;
  height: 24px;
  display: grid;
  place-items: center;
  border-radius: 6px;
  background: linear-gradient(135deg, #0ea5e9, #14b8a6);
  color: #fff;
  font-size: 12px;
}

.rank-row span,
.mini-row span,
.summary-grid strong {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.rank-row strong,
.mini-row strong,
.change-row strong {
  color: #6ee7b7;
  text-align: right;
}

.structure-grid {
  flex: 1;
  min-height: 0;
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
}

.structure-grid section {
  min-width: 0;
  padding: 14px;
}

.structure-grid h4 {
  margin-bottom: 10px;
  color: #dbeafe;
  font-size: 15px;
}

.mini-row {
  display: grid;
  grid-template-columns: 1fr 68px;
  gap: 10px;
  min-height: 30px;
  align-items: center;
  color: #cbd5e1;
  border-bottom: 1px solid rgba(148, 163, 184, 0.09);
}

.change-list {
  flex: 1;
  display: grid;
  align-content: center;
  gap: 14px;
}

.change-row {
  display: grid;
  grid-template-columns: 1fr 96px;
  gap: 8px;
  color: #cbd5e1;
}

.change-row i {
  grid-column: 1 / -1;
  height: 5px;
  border-radius: 999px;
  background: linear-gradient(90deg, #38bdf8, #2dd4bf);
}

.summary-grid {
  flex: 1;
  min-height: 0;
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 12px;
  align-content: center;
}

.summary-grid div {
  min-width: 0;
  padding: 16px;
}

.up { color: #6ee7b7; }
.down { color: #fca5a5; }

.detail-mask {
  position: fixed;
  inset: 0;
  display: grid;
  place-items: center;
  background: rgba(2, 6, 23, 0.76);
  z-index: 20;
}

.detail-dialog {
  width: min(980px, calc(100vw - 80px));
  max-height: min(720px, calc(100vh - 80px));
  border-radius: 8px;
  padding: 20px;
  display: grid;
  grid-template-rows: auto 1fr;
}

.map-detail-dialog {
  width: min(1180px, calc(100vw - 48px));
  max-height: min(760px, calc(100vh - 48px));
}

.detail-dialog header {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  margin-bottom: 14px;
}

.detail-dialog header span {
  color: #67e8f9;
  font-size: 12px;
  font-weight: 800;
}

.detail-dialog header h2 {
  margin-top: 6px;
  font-size: 22px;
}

.detail-dialog button {
  width: 34px;
  height: 34px;
  border: 1px solid rgba(148, 163, 184, 0.24);
  border-radius: 6px;
  background: rgba(15, 23, 42, 0.72);
  color: #e5edf7;
  font-size: 24px;
  cursor: pointer;
}

.detail-content {
  min-height: 0;
  overflow: auto;
}

.map-detail-dialog .detail-content {
  overflow: hidden;
}

.region-map-view {
  height: min(580px, calc(100vh - 190px));
  min-height: 420px;
  display: grid;
  grid-template-columns: minmax(0, 1fr) 250px;
  gap: 16px;
}

.region-map-stage {
  position: relative;
  min-width: 0;
  min-height: 0;
  overflow: hidden;
  border: 1px solid rgba(56, 189, 248, 0.22);
  border-radius: 8px;
  background:
    radial-gradient(circle at 56% 42%, rgba(14, 165, 233, 0.22), transparent 34%),
    radial-gradient(circle at 36% 64%, rgba(20, 184, 166, 0.18), transparent 30%),
    linear-gradient(135deg, rgba(15, 23, 42, 0.94), rgba(2, 6, 23, 0.98));
}

.region-map-stage::before {
  content: '';
  position: absolute;
  inset: 0;
  background:
    linear-gradient(rgba(148, 163, 184, 0.035) 1px, transparent 1px),
    linear-gradient(90deg, rgba(148, 163, 184, 0.035) 1px, transparent 1px);
  background-size: 44px 44px;
  mask-image: linear-gradient(120deg, transparent, #000 18%, #000 82%, transparent);
  pointer-events: none;
}

.region-map-chart {
  position: absolute;
  inset: 0;
  z-index: 1;
  width: 100%;
  height: 100%;
}

.china-map-halo {
  fill: rgba(14, 165, 233, 0.14);
  stroke: rgba(103, 232, 249, 0.9);
  stroke-width: 8;
  filter: url(#mapGlow);
}

.china-map-body {
  fill: url(#mapFill);
  stroke: rgba(125, 211, 252, 0.94);
  stroke-width: 3;
}

.china-map-line {
  fill: none;
  stroke: rgba(125, 211, 252, 0.28);
  stroke-width: 2;
}

.province-marker {
  position: absolute;
  z-index: 2;
  display: grid;
  grid-template-columns: 28px auto;
  align-items: end;
  gap: 6px;
  transform: translate(-12px, -100%);
}

.province-bars {
  width: 24px;
  height: 58px;
  display: flex;
  align-items: flex-end;
  justify-content: center;
  gap: 3px;
}

.province-bars i,
.map-legend i {
  display: block;
  width: 7px;
  min-height: 8px;
  border-radius: 4px 4px 0 0;
}

.sales-bar {
  background: linear-gradient(180deg, #67e8f9, #0ea5e9);
  box-shadow: 0 0 12px rgba(56, 189, 248, 0.58);
}

.orders-bar {
  background: linear-gradient(180deg, #fde68a, #f59e0b);
  box-shadow: 0 0 12px rgba(245, 158, 11, 0.52);
}

.province-label {
  min-width: 108px;
  padding: 6px 8px;
  border: 1px solid rgba(103, 232, 249, 0.28);
  border-radius: 6px;
  background: rgba(8, 18, 34, 0.86);
  box-shadow: 0 10px 28px rgba(0, 0, 0, 0.32);
}

.province-label strong,
.province-label span,
.province-label em {
  display: block;
  line-height: 1.25;
  white-space: nowrap;
}

.province-label strong {
  color: #e0f2fe;
  font-size: 13px;
}

.province-label span {
  margin-top: 3px;
  color: #67e8f9;
  font-size: 12px;
}

.province-label em {
  margin-top: 2px;
  color: #fbbf24;
  font-size: 11px;
  font-style: normal;
}

.region-map-side {
  min-width: 0;
  display: grid;
  grid-template-rows: repeat(3, auto) auto minmax(0, 1fr);
  gap: 10px;
}

.region-map-side section {
  padding: 12px;
  border: 1px solid rgba(103, 232, 249, 0.16);
  border-radius: 8px;
  background: rgba(15, 23, 42, 0.58);
}

.region-map-side span {
  color: #90a4c6;
  font-size: 12px;
}

.region-map-side strong {
  display: block;
  margin-top: 6px;
  color: #f8fafc;
  font-size: 18px;
}

.map-legend {
  display: flex;
  gap: 12px;
  padding: 10px 12px;
  border: 1px solid rgba(103, 232, 249, 0.16);
  border-radius: 8px;
  background: rgba(15, 23, 42, 0.42);
}

.map-legend span {
  display: inline-flex;
  align-items: center;
  gap: 6px;
}

.region-side-list {
  min-height: 0;
  overflow: auto;
  padding-right: 4px;
}

.region-side-list div {
  min-height: 32px;
  display: grid;
  grid-template-columns: 24px 1fr 48px;
  gap: 8px;
  align-items: center;
  border-bottom: 1px solid rgba(148, 163, 184, 0.1);
  color: #cbd5e1;
}

.region-side-list b {
  width: 22px;
  height: 22px;
  display: grid;
  place-items: center;
  border-radius: 6px;
  background: linear-gradient(135deg, #0ea5e9, #14b8a6);
  color: #fff;
  font-size: 11px;
}

.region-side-list strong {
  margin: 0;
  color: #fbbf24;
  font-size: 13px;
  text-align: right;
}

.detail-table {
  width: 100%;
  border-collapse: collapse;
}

.detail-table th,
.detail-table td {
  padding: 11px 10px;
  border-bottom: 1px solid rgba(148, 163, 184, 0.12);
  text-align: left;
  color: #cbd5e1;
  font-size: 13px;
}

.detail-table th {
  color: #93c5fd;
  background: rgba(15, 23, 42, 0.88);
  position: sticky;
  top: 0;
}

.empty-detail {
  height: 240px;
  display: grid;
  place-items: center;
  color: #90a4c6;
}

@media (max-width: 1280px) {
  .dashboard {
    padding: 12px;
    grid-template-rows: 74px 108px minmax(0, 1fr);
    gap: 10px;
  }
  .topbar {
    grid-template-columns: minmax(390px, 0.9fr) minmax(430px, 0.62fr);
    gap: 10px;
  }
  .brand {
    padding: 11px 18px;
  }
  .brand h1 {
    font-size: 28px;
  }
  .brand p {
    font-size: 13px;
  }
  .topbar-meta {
    grid-template-columns: minmax(0, 1fr);
    grid-template-rows: 1fr;
  }
  .meta-card strong {
    font-size: 13px;
  }
  .run-state {
    right: 14px;
    width: 190px;
    height: 30px;
    font-size: 12px;
  }
  .kpi-grid,
  .screen-grid {
    gap: 10px;
  }
  .focused-grid {
    grid-template-columns: minmax(0, 1fr) minmax(390px, 0.92fr);
    grid-template-rows: minmax(0, 1fr) minmax(200px, 0.72fr);
  }
  .kpi-card {
    padding: 12px 14px;
  }
  .kpi-card > strong {
    font-size: 25px;
  }
  .panel {
    padding: 12px;
  }
  .rank-summary {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
  .data-row {
    grid-template-columns: 116px minmax(142px, 1fr) minmax(112px, 0.86fr);
    gap: 10px;
  }
  .ranking-data-row {
    grid-template-columns: 30px minmax(108px, 0.68fr) minmax(132px, 1fr) minmax(84px, 0.64fr);
  }
}
</style>
