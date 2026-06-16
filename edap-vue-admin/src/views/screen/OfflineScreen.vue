<template>
  <div class="screen-overview">
    <section class="overview-hero">
      <div>
        <p>EDAP SCREEN CENTER</p>
        <h3>数据大屏</h3>
        <span>查看实时分析大屏与离线分析大屏概览，点击入口后在新窗口打开完整大屏。</span>
      </div>
    </section>

    <section class="screen-grid">
      <article class="screen-card realtime-card">
        <div class="card-header">
          <div class="screen-icon">
            <el-icon><DataLine /></el-icon>
          </div>
          <div>
            <h4>实时分析大屏</h4>
            <p>面向实时经营监控，跟踪销售窗口、区域分布、热销商品和转化漏斗。</p>
          </div>
        </div>

        <div class="preview-metrics">
          <div>
            <span>监控频率</span>
            <strong>秒级刷新</strong>
          </div>
          <div>
            <span>核心场景</span>
            <strong>实时运营</strong>
          </div>
          <div>
            <span>展示方式</span>
            <strong>新窗口</strong>
          </div>
        </div>

        <div class="mini-preview">
          <i style="height: 68%"></i>
          <i style="height: 84%"></i>
          <i style="height: 56%"></i>
          <i style="height: 92%"></i>
          <i style="height: 74%"></i>
        </div>

        <el-button type="primary" size="large" @click="openRealtimeScreen">进入实时分析大屏</el-button>
      </article>

      <article class="screen-card offline-card">
        <div class="card-header">
          <div class="screen-icon">
            <el-icon><Monitor /></el-icon>
          </div>
          <div>
            <h4>离线分析大屏</h4>
            <p>面向历史经营复盘，聚合日报趋势、商品销售贡献、预测区间和留存概览。</p>
          </div>
        </div>

        <div class="preview-metrics">
          <div>
            <span>分析周期</span>
            <strong>日级汇总</strong>
          </div>
          <div>
            <span>核心场景</span>
            <strong>经营复盘</strong>
          </div>
          <div>
            <span>展示方式</span>
            <strong>新窗口</strong>
          </div>
        </div>

        <div class="trend-preview">
          <span></span>
        </div>

        <el-button type="success" size="large" @click="openOfflineScreen">进入离线分析大屏</el-button>
      </article>
    </section>
  </div>
</template>

<script setup>
const realtimeScreenUrl = 'http://127.0.0.1:8080/'
const offlineScreenUrl = 'http://127.0.0.1:8080/?view=offline'

const openRealtimeScreen = () => {
  window.open(realtimeScreenUrl, '_blank')
}

const openOfflineScreen = () => {
  window.open(offlineScreenUrl, '_blank')
}
</script>

<style scoped>
.screen-overview {
  min-height: calc(100vh - 122px);
}

.overview-hero {
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
  min-height: 160px;
  padding: 28px 32px;
  color: #fff;
  background: linear-gradient(135deg, #0f172a 0%, #1d4ed8 100%);
  border-radius: 8px;
  overflow: hidden;
}

.overview-hero p {
  margin: 0 0 8px;
  color: #bfdbfe;
  font-size: 12px;
}

.overview-hero h3 {
  margin: 0;
  font-size: 30px;
}

.overview-hero span {
  display: block;
  margin-top: 10px;
  color: #dbeafe;
  font-size: 14px;
}

.screen-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(360px, 1fr));
  gap: 20px;
  margin-top: 20px;
}

.screen-card {
  display: flex;
  flex-direction: column;
  gap: 22px;
  min-height: 520px;
  padding: 24px;
  background: #fff;
  border: 1px solid #e6ebf2;
  border-radius: 8px;
  box-shadow: 0 12px 28px rgba(15, 23, 42, 0.08);
}

.card-header {
  display: flex;
  gap: 16px;
  align-items: flex-start;
}

.screen-icon {
  width: 48px;
  height: 48px;
  display: grid;
  place-items: center;
  flex: 0 0 auto;
  color: #fff;
  background: #2563eb;
  border-radius: 8px;
  font-size: 24px;
}

.offline-card .screen-icon {
  background: #059669;
}

.card-header h4 {
  margin: 0;
  color: #111827;
  font-size: 22px;
}

.card-header p {
  margin: 8px 0 0;
  color: #667085;
  line-height: 1.7;
}

.preview-metrics {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 12px;
}

.preview-metrics div {
  padding: 14px;
  background: #f8fafc;
  border: 1px solid #edf1f7;
  border-radius: 8px;
}

.preview-metrics span {
  display: block;
  color: #667085;
  font-size: 12px;
  margin-bottom: 8px;
}

.preview-metrics strong {
  color: #1f2937;
  font-size: 16px;
}

.mini-preview,
.trend-preview {
  flex: 1;
  min-height: 200px;
  padding: 22px;
  background: #0f172a;
  border-radius: 8px;
  border: 1px solid #1e293b;
}

.mini-preview {
  display: flex;
  align-items: flex-end;
  gap: 18px;
}

.mini-preview i {
  flex: 1;
  display: block;
  background: linear-gradient(180deg, #60a5fa, #2563eb);
  border-radius: 6px 6px 0 0;
}

.trend-preview {
  position: relative;
  overflow: hidden;
}

.trend-preview::before,
.trend-preview::after,
.trend-preview span {
  content: '';
  position: absolute;
  left: 24px;
  right: 24px;
  height: 3px;
  border-radius: 999px;
}

.trend-preview::before {
  top: 56px;
  background: linear-gradient(90deg, #10b981 12%, transparent 12%, transparent 20%, #10b981 20%, #10b981 54%, transparent 54%, transparent 62%, #10b981 62%);
}

.trend-preview::after {
  top: 112px;
  background: linear-gradient(90deg, #38bdf8 20%, transparent 20%, transparent 28%, #38bdf8 28%, #38bdf8 70%, transparent 70%, transparent 78%, #38bdf8 78%);
}

.trend-preview span {
  top: 168px;
  background: linear-gradient(90deg, #f59e0b 18%, transparent 18%, transparent 26%, #f59e0b 26%, #f59e0b 64%, transparent 64%, transparent 74%, #f59e0b 74%);
}

@media (max-width: 1100px) {
  .screen-grid {
    grid-template-columns: 1fr;
  }
}
</style>
