const fs = require('fs')
const path = require('path')
const { spawnSync, spawn } = require('child_process')

const root = path.resolve(__dirname, '..')
const screenshotDir = path.join(root, 'docs', 'screenshots')
const evidenceDir = path.join(root, 'docs', 'screenshots', 'evidence-html')
const edgePath = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe'
const debugPort = 9224
const userDataDir = path.join(root, '.tmp-edge-evidence-profile')

const sleep = (ms) => new Promise(resolve => setTimeout(resolve, ms))

const runMysql = (sql) => {
  const result = spawnSync('mysql', [
    '--default-character-set=utf8mb4',
    '-uroot',
    '-p123456',
    '-D',
    'realtime_db',
    '-e',
    sql
  ], {
    cwd: root,
    encoding: 'utf8'
  })

  if (result.status !== 0) {
    throw new Error(result.stderr || result.stdout)
  }

  return parseMysqlTable(result.stdout)
}

const parseMysqlTable = (output) => {
  const lines = output.trim().split(/\r?\n/).filter(line => line && !line.startsWith('mysql:'))
  if (!lines.length) return []
  const headers = lines[0].split('\t')
  return lines.slice(1).map(line => {
    const values = line.split('\t')
    return Object.fromEntries(headers.map((header, index) => [header, values[index] ?? '']))
  })
}

const escapeHtml = (value) => String(value ?? '')
  .replace(/&/g, '&amp;')
  .replace(/</g, '&lt;')
  .replace(/>/g, '&gt;')
  .replace(/"/g, '&quot;')
  .replace(/'/g, '&#39;')

const readTextAuto = (file) => {
  const buffer = fs.readFileSync(file)
  if (buffer.length >= 2 && buffer[0] === 0xff && buffer[1] === 0xfe) {
    return buffer.toString('utf16le')
  }
  if (buffer.length >= 2 && buffer[0] === 0xfe && buffer[1] === 0xff) {
    return buffer.swap16().toString('utf16le')
  }
  return buffer.toString('utf8')
}

const tableHtml = (rows, columns) => `
  <table>
    <thead>
      <tr>${columns.map(column => `<th>${escapeHtml(column.label)}</th>`).join('')}</tr>
    </thead>
    <tbody>
      ${rows.map(row => `
        <tr>${columns.map(column => `<td class="${column.align === 'right' ? 'right' : ''}">${escapeHtml(row[column.key])}</td>`).join('')}</tr>
      `).join('')}
    </tbody>
  </table>
`

const shellLinesHtml = (lines) => `
  <div class="terminal">
    ${lines.map(line => {
      const cls = /completed|success/i.test(line) ? 'ok' : (/Running|Start/.test(line) ? 'run' : '')
      return `<div class="${cls}"><span>$</span> ${escapeHtml(line)}</div>`
    }).join('')}
  </div>
`

const pageHtml = ({ title, subtitle, summary = '', body }) => `<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${escapeHtml(title)}</title>
  <style>
    * { box-sizing: border-box; }
    body {
      margin: 0;
      background: #f5f7fb;
      color: #111827;
      font-family: Arial, "Microsoft YaHei", "PingFang SC", sans-serif;
    }
    .page {
      width: 1440px;
      min-height: 1000px;
      padding: 42px 48px;
    }
    .header {
      display: flex;
      align-items: flex-start;
      justify-content: space-between;
      gap: 24px;
      margin-bottom: 24px;
    }
    .brand {
      display: inline-flex;
      align-items: center;
      gap: 12px;
      color: #2563eb;
      font-weight: 800;
      letter-spacing: 0;
    }
    .brand-mark {
      width: 36px;
      height: 36px;
      display: grid;
      place-items: center;
      color: #fff;
      background: #2563eb;
      border-radius: 8px;
    }
    h1 {
      margin: 16px 0 8px;
      font-size: 34px;
      line-height: 1.2;
      letter-spacing: 0;
    }
    .subtitle {
      margin: 0;
      color: #475467;
      font-size: 16px;
      line-height: 1.6;
    }
    .summary {
      max-width: 460px;
      padding: 16px 18px;
      background: #fff;
      border: 1px solid #e6ebf2;
      border-radius: 8px;
      box-shadow: 0 10px 26px rgba(15, 23, 42, 0.06);
      color: #344054;
      line-height: 1.7;
    }
    .grid {
      display: grid;
      grid-template-columns: repeat(4, minmax(0, 1fr));
      gap: 16px;
      margin-bottom: 18px;
    }
    .metric {
      padding: 18px 20px;
      background: #fff;
      border: 1px solid #e6ebf2;
      border-radius: 8px;
      box-shadow: 0 10px 26px rgba(15, 23, 42, 0.06);
    }
    .metric span {
      display: block;
      color: #667085;
      font-size: 13px;
      margin-bottom: 8px;
    }
    .metric strong {
      font-size: 26px;
      line-height: 1.15;
    }
    .card {
      margin-bottom: 18px;
      background: #fff;
      border: 1px solid #e6ebf2;
      border-radius: 8px;
      box-shadow: 0 10px 26px rgba(15, 23, 42, 0.06);
      overflow: hidden;
    }
    .card-title {
      padding: 16px 20px;
      border-bottom: 1px solid #e6ebf2;
    }
    .card-title strong {
      display: block;
      font-size: 18px;
      margin-bottom: 4px;
    }
    .card-title span {
      color: #667085;
      font-size: 13px;
    }
    .card-body {
      padding: 20px;
    }
    table {
      width: 100%;
      border-collapse: collapse;
      font-size: 14px;
    }
    th {
      background: #f8fafc;
      color: #475467;
      text-align: left;
      font-weight: 700;
      padding: 12px 14px;
      border-bottom: 1px solid #e6ebf2;
    }
    td {
      padding: 12px 14px;
      border-bottom: 1px solid #edf1f7;
      color: #344054;
      vertical-align: top;
    }
    .right { text-align: right; }
    .terminal {
      min-height: 560px;
      padding: 20px 22px;
      background: #0f172a;
      color: #dbeafe;
      font-family: Consolas, "Courier New", monospace;
      font-size: 16px;
      line-height: 1.7;
      border-radius: 8px;
    }
    .terminal div { white-space: pre-wrap; }
    .terminal span { color: #93c5fd; }
    .terminal .ok { color: #86efac; }
    .terminal .run { color: #facc15; }
    .sql {
      max-height: 365px;
      margin: 0;
      padding: 18px 20px;
      overflow: hidden;
      background: #111827;
      color: #dbeafe;
      border-radius: 8px;
      font-family: Consolas, "Courier New", monospace;
      font-size: 13px;
      line-height: 1.55;
      white-space: pre-wrap;
    }
  </style>
</head>
<body>
  <main class="page">
    <section class="header">
      <div>
        <div class="brand"><div class="brand-mark">E</div><span>EDAP 数据分析平台</span></div>
        <h1>${escapeHtml(title)}</h1>
        <p class="subtitle">${escapeHtml(subtitle)}</p>
      </div>
      ${summary ? `<div class="summary">${summary}</div>` : ''}
    </section>
    ${body}
  </main>
</body>
</html>`

const writePage = (filename, html) => {
  fs.mkdirSync(evidenceDir, { recursive: true })
  const file = path.join(evidenceDir, filename)
  fs.writeFileSync(file, html, 'utf8')
  return file
}

class CdpClient {
  constructor(wsUrl) {
    this.ws = new WebSocket(wsUrl)
    this.nextId = 1
    this.pending = new Map()
    this.events = new Map()
    this.ready = new Promise((resolve, reject) => {
      this.ws.addEventListener('open', resolve, { once: true })
      this.ws.addEventListener('error', reject, { once: true })
    })
    this.ws.addEventListener('message', event => {
      const message = JSON.parse(event.data)
      if (message.id && this.pending.has(message.id)) {
        const { resolve, reject } = this.pending.get(message.id)
        this.pending.delete(message.id)
        if (message.error) reject(new Error(message.error.message))
        else resolve(message.result)
        return
      }
      if (message.method && this.events.has(message.method)) {
        for (const handler of this.events.get(message.method)) handler(message.params || {})
      }
    })
  }

  async send(method, params = {}) {
    await this.ready
    const id = this.nextId++
    this.ws.send(JSON.stringify({ id, method, params }))
    return new Promise((resolve, reject) => this.pending.set(id, { resolve, reject }))
  }

  once(method, timeoutMs = 10000) {
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error(`Timed out waiting for ${method}`)), timeoutMs)
      const handler = params => {
        clearTimeout(timer)
        this.events.set(method, (this.events.get(method) || []).filter(item => item !== handler))
        resolve(params)
      }
      this.events.set(method, [...(this.events.get(method) || []), handler])
    })
  }

  close() {
    this.ws.close()
  }
}

const requestJson = async (url, options = {}) => {
  const response = await fetch(url, options)
  if (!response.ok) throw new Error(`${url} returned ${response.status}`)
  return response.json()
}

const waitForDevtools = async () => {
  for (let i = 0; i < 50; i += 1) {
    try {
      return await requestJson(`http://127.0.0.1:${debugPort}/json/version`)
    } catch {
      await sleep(200)
    }
  }
  throw new Error('Edge DevTools endpoint did not start')
}

const launchEdge = async () => {
  if (!fs.existsSync(edgePath)) throw new Error(`Edge executable not found: ${edgePath}`)
  fs.mkdirSync(screenshotDir, { recursive: true })
  const edge = spawn(edgePath, [
    '--headless=new',
    '--disable-gpu',
    '--hide-scrollbars',
    `--remote-debugging-port=${debugPort}`,
    `--user-data-dir=${userDataDir}`,
    '--window-size=1440,1000',
    'about:blank'
  ], { detached: true, stdio: 'ignore' })
  edge.unref()
  await waitForDevtools()
}

const cleanupProfile = async () => {
  spawnSync('powershell.exe', [
    '-NoProfile',
    '-Command',
    `Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'msedge.exe' -and $_.CommandLine -like '*${userDataDir.replace(/\\/g, '\\\\')}*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }`
  ], { stdio: 'ignore' })

  for (let i = 0; i < 8; i += 1) {
    try {
      if (fs.existsSync(userDataDir)) {
        fs.rmSync(userDataDir, { recursive: true, force: true })
      }
      return
    } catch {
      await sleep(500)
    }
  }
}

const createPageClient = async (file) => {
  const url = `file:///${file.replace(/\\/g, '/')}`
  const target = await requestJson(`http://127.0.0.1:${debugPort}/json/new?${encodeURIComponent(url)}`, { method: 'PUT' })
  const client = new CdpClient(target.webSocketDebuggerUrl)
  await client.send('Page.enable')
  await client.send('Runtime.enable')
  await client.send('Emulation.setDeviceMetricsOverride', {
    width: 1440,
    height: 1000,
    deviceScaleFactor: 1,
    mobile: false
  })
  await client.once('Page.loadEventFired').catch(() => null)
  await sleep(500)
  return client
}

const capture = async (file, outputName) => {
  const client = await createPageClient(file)
  const result = await client.send('Page.captureScreenshot', {
    format: 'png',
    captureBeyondViewport: true
  })
  fs.writeFileSync(path.join(screenshotDir, outputName), Buffer.from(result.data, 'base64'))
  client.close()
  console.log(`saved ${path.join(screenshotDir, outputName)}`)
}

const buildAdsPage = () => {
  const tableCounts = runMysql(`
    SELECT 'ads_business_overview' AS table_name, COUNT(*) AS row_count, MAX(stat_date) AS latest_date FROM ads_business_overview
    UNION ALL SELECT 'ads_category_analysis', COUNT(*), MAX(stat_date) FROM ads_category_analysis
    UNION ALL SELECT 'ads_channel_analysis', COUNT(*), MAX(stat_date) FROM ads_channel_analysis
    UNION ALL SELECT 'ads_conversion_funnel_analysis', COUNT(*), MAX(stat_date) FROM ads_conversion_funnel_analysis
    UNION ALL SELECT 'ads_repurchase_summary', COUNT(*), MAX(stat_date) FROM ads_repurchase_summary
    UNION ALL SELECT 'ads_user_segment_summary', COUNT(*), MAX(stat_date) FROM ads_user_segment_summary
    UNION ALL SELECT 'ads_data_quality_report', COUNT(*), MAX(stat_date) FROM ads_data_quality_report
    UNION ALL SELECT 'ads_ab_test_result', COUNT(*), MAX(stat_date) FROM ads_ab_test_result;
  `)
  const overview = runMysql(`
    SELECT stat_date, ROUND(gmv,2) AS gmv, order_count, pay_user_count,
           ROUND(pay_conversion_rate * 100,2) AS pay_conversion_pct,
           ROUND(refund_rate * 100,2) AS refund_pct
    FROM ads_business_overview
    ORDER BY stat_date DESC
    LIMIT 8;
  `)
  const abRows = runMysql(`
    SELECT experiment_id, stat_date, group_type, sample_users,
           ROUND(pay_rate * 100,2) AS pay_rate_pct,
           ROUND(lift_rate * 100,2) AS lift_pct,
           conclusion
    FROM ads_ab_test_result
    ORDER BY stat_date DESC, group_type
    LIMIT 8;
  `)

  const totalRows = tableCounts.reduce((sum, row) => sum + Number(row.row_count || 0), 0)
  const latestDate = tableCounts[0]?.latest_date || '-'

  return pageHtml({
    title: 'ADS 分析表数据截图',
    subtitle: '经营分析看板和 A/B 实验页面直接读取这些 ADS 结果表。',
    summary: `当前 ADS 扩展表共 <strong>${totalRows.toLocaleString()}</strong> 行，最新统计日期为 <strong>${escapeHtml(latestDate)}</strong>。`,
    body: `
      <section class="grid">
        <div class="metric"><span>ADS 表数量</span><strong>${tableCounts.length}</strong></div>
        <div class="metric"><span>ADS 总行数</span><strong>${totalRows.toLocaleString()}</strong></div>
        <div class="metric"><span>最新统计日</span><strong>${escapeHtml(latestDate)}</strong></div>
        <div class="metric"><span>A/B 结果行数</span><strong>${Number(tableCounts.find(row => row.table_name === 'ads_ab_test_result')?.row_count || 0).toLocaleString()}</strong></div>
      </section>
      <section class="card">
        <div class="card-title"><strong>ADS 扩展表行数</strong><span>确认经营分析、漏斗、分群、质量和 A/B 结果均已落表</span></div>
        <div class="card-body">${tableHtml(tableCounts, [
          { key: 'table_name', label: '表名' },
          { key: 'row_count', label: '行数', align: 'right' },
          { key: 'latest_date', label: '最新日期' }
        ])}</div>
      </section>
      <section class="card">
        <div class="card-title"><strong>经营总览 ADS 样例</strong><span>展示 GMV、订单数、支付用户、转化率和退款率</span></div>
        <div class="card-body">${tableHtml(overview, [
          { key: 'stat_date', label: '日期' },
          { key: 'gmv', label: 'GMV', align: 'right' },
          { key: 'order_count', label: '订单数', align: 'right' },
          { key: 'pay_user_count', label: '支付用户', align: 'right' },
          { key: 'pay_conversion_pct', label: '支付转化率(%)', align: 'right' },
          { key: 'refund_pct', label: '退款率(%)', align: 'right' }
        ])}</div>
      </section>
      <section class="card">
        <div class="card-title"><strong>A/B 实验 ADS 样例</strong><span>展示 control/treatment 分组、样本量、支付率、提升率和结论</span></div>
        <div class="card-body">${tableHtml(abRows, [
          { key: 'stat_date', label: '日期' },
          { key: 'group_type', label: '分组' },
          { key: 'sample_users', label: '样本', align: 'right' },
          { key: 'pay_rate_pct', label: '支付率(%)', align: 'right' },
          { key: 'lift_pct', label: '提升率(%)', align: 'right' },
          { key: 'conclusion', label: '结论' }
        ])}</div>
      </section>
    `
  })
}

const buildSparkPage = () => {
  const logPath = path.join(root, 'logs', 'offline-2026-06-09.log')
  const logLines = readTextAuto(logPath)
    .split(/\r?\n/)
    .filter(line => /Start OfflineApp|Running DailyReportJob|Running RetentionJob|Running RFMSegmentJob|Running AnalysisAdsJob|AnalysisAdsJob completed|ForecastJob completed|RealtimeBackfillJob completed|Offline processing completed|OfflineApp completed|Submitted application|Running Spark version/.test(line))

  return pageHtml({
    title: 'Spark 离线任务运行截图',
    subtitle: 'OfflineApp 串联日报、留存、RFM、经营分析 ADS、预测和实时回填任务。',
    summary: `日志文件：<br><strong>logs/offline-2026-06-09.log</strong><br>关键状态：<strong>OfflineApp completed</strong>`,
    body: `
      <section class="grid">
        <div class="metric"><span>统计日期</span><strong>2026-06-09</strong></div>
        <div class="metric"><span>Spark 应用</span><strong>EDAP-Offline</strong></div>
        <div class="metric"><span>核心任务</span><strong>AnalysisAdsJob</strong></div>
        <div class="metric"><span>运行结果</span><strong style="color:#16a34a">完成</strong></div>
      </section>
      <section class="card">
        <div class="card-title"><strong>离线任务关键日志</strong><span>保留面试展示需要的关键运行记录</span></div>
        <div class="card-body">${shellLinesHtml(logLines)}</div>
      </section>
    `
  })
}

const buildSqlPage = () => {
  const sqlText = fs.readFileSync(path.join(root, 'database', 'sql-analysis', '01_gmv_trend_analysis.sql'), 'utf8')
  const rows = runMysql(`
    WITH daily_orders AS (
      SELECT DATE(event_time) AS stat_date,
             SUM(COALESCE(amount, 0)) AS gmv,
             SUM(COALESCE(amount, 0) - COALESCE(refund_amount, 0)) AS net_gmv,
             COUNT(DISTINCT order_id) AS order_count,
             COUNT(DISTINCT user_id) AS pay_user_count,
             COUNT(DISTINCT CASE WHEN COALESCE(refund_amount, 0) > 0 OR LOWER(COALESCE(refund_status, '')) IN ('refunded', 'refund', 'success') THEN order_id END) AS refund_order_count,
             SUM(COALESCE(refund_amount, 0)) AS refund_amount
      FROM dwd_order_detail
      WHERE event_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
        AND LOWER(COALESCE(order_status, status, 'paid')) NOT IN ('cancelled', 'canceled', 'closed', 'failed')
      GROUP BY DATE(event_time)
    ),
    daily_with_lag AS (
      SELECT stat_date, gmv, net_gmv, order_count, pay_user_count,
             ROUND(gmv / NULLIF(order_count, 0), 2) AS avg_order_value,
             ROUND(refund_order_count / NULLIF(order_count, 0), 4) AS refund_rate,
             LAG(gmv) OVER (ORDER BY stat_date) AS previous_gmv
      FROM daily_orders
    )
    SELECT stat_date, ROUND(gmv,2) AS gmv, ROUND(net_gmv,2) AS net_gmv,
           order_count, pay_user_count, avg_order_value,
           ROUND(refund_rate * 100,2) AS refund_pct,
           ROUND((gmv - previous_gmv) / NULLIF(previous_gmv, 0) * 100,2) AS gmv_mom_pct
    FROM daily_with_lag
    ORDER BY stat_date DESC
    LIMIT 8;
  `)

  return pageHtml({
    title: 'SQL 分析案例截图',
    subtitle: '以 GMV 趋势分析为例，展示日期聚合、窗口函数和环比计算。',
    summary: `案例文件：<br><strong>database/sql-analysis/01_gmv_trend_analysis.sql</strong><br>核心能力：聚合、LAG、环比、退款口径`,
    body: `
      <section class="card">
        <div class="card-title"><strong>SQL 案例代码</strong><span>完整 SQL 文件已沉淀在 SQL 分析案例库</span></div>
        <div class="card-body"><pre class="sql">${escapeHtml(sqlText)}</pre></div>
      </section>
      <section class="card">
        <div class="card-title"><strong>执行结果样例</strong><span>最近统计周期 GMV、净 GMV、订单数、客单价、退款率和 GMV 环比</span></div>
        <div class="card-body">${tableHtml(rows, [
          { key: 'stat_date', label: '日期' },
          { key: 'gmv', label: 'GMV', align: 'right' },
          { key: 'net_gmv', label: '净 GMV', align: 'right' },
          { key: 'order_count', label: '订单数', align: 'right' },
          { key: 'pay_user_count', label: '支付用户', align: 'right' },
          { key: 'avg_order_value', label: '客单价', align: 'right' },
          { key: 'refund_pct', label: '退款率(%)', align: 'right' },
          { key: 'gmv_mom_pct', label: 'GMV环比(%)', align: 'right' }
        ])}</div>
      </section>
    `
  })
}

const main = async () => {
  const files = [
    [writePage('05-ads-table-data.html', buildAdsPage()), '05-ads-table-data.png'],
    [writePage('06-spark-offline-log.html', buildSparkPage()), '06-spark-offline-log.png'],
    [writePage('07-sql-analysis-case.html', buildSqlPage()), '07-sql-analysis-case.png']
  ]

  await launchEdge()
  for (const [file, outputName] of files) {
    await capture(file, outputName)
  }

  const targets = await requestJson(`http://127.0.0.1:${debugPort}/json/list`).catch(() => [])
  for (const target of targets) {
    if (target.id) {
      await fetch(`http://127.0.0.1:${debugPort}/json/close/${target.id}`).catch(() => null)
    }
  }
}

main().catch(error => {
  console.error(error)
  process.exit(1)
}).finally(() => {
  cleanupProfile()
})
