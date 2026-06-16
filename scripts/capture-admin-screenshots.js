const fs = require('fs')
const path = require('path')
const { spawn } = require('child_process')

const root = path.resolve(__dirname, '..')
const screenshotDir = path.join(root, 'docs', 'screenshots')
const edgePath = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe'
const debugPort = 9223
const userDataDir = path.join(root, '.tmp-edge-profile')
const adminBase = 'http://127.0.0.1:3000'
const apiBase = 'http://127.0.0.1:5000/api/v1'

const pages = [
  { url: `${adminBase}/dashboard`, file: '01-dashboard.png', waitMs: 2500 },
  { url: `${adminBase}/analysis/business`, file: '02-business-analysis.png', waitMs: 4500 },
  { url: `${adminBase}/analysis/ab-test`, file: '03-ab-test-analysis.png', waitMs: 4500 },
  { url: `${adminBase}/admin/users`, file: '04-user-management.png', waitMs: 2500 }
]

const sleep = (ms) => new Promise(resolve => setTimeout(resolve, ms))

const requestJson = async (url, options = {}) => {
  const response = await fetch(url, options)
  if (!response.ok) {
    throw new Error(`${url} returned ${response.status}`)
  }
  return response.json()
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
        for (const handler of this.events.get(message.method)) {
          handler(message.params || {})
        }
      }
    })
  }

  async send(method, params = {}) {
    await this.ready
    const id = this.nextId++
    this.ws.send(JSON.stringify({ id, method, params }))
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject })
    })
  }

  once(method, timeoutMs = 10000) {
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        reject(new Error(`Timed out waiting for ${method}`))
      }, timeoutMs)

      const handler = (params) => {
        clearTimeout(timer)
        const handlers = this.events.get(method) || []
        this.events.set(method, handlers.filter(item => item !== handler))
        resolve(params)
      }

      const handlers = this.events.get(method) || []
      handlers.push(handler)
      this.events.set(method, handlers)
    })
  }

  close() {
    this.ws.close()
  }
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
  if (!fs.existsSync(edgePath)) {
    throw new Error(`Edge executable not found: ${edgePath}`)
  }

  fs.mkdirSync(screenshotDir, { recursive: true })

  const edge = spawn(edgePath, [
    '--headless=new',
    '--disable-gpu',
    '--hide-scrollbars',
    `--remote-debugging-port=${debugPort}`,
    `--user-data-dir=${userDataDir}`,
    '--window-size=1440,1000',
    'about:blank'
  ], {
    detached: true,
    stdio: 'ignore'
  })

  edge.unref()
  await waitForDevtools()
  return edge
}

const login = async () => {
  const payload = await requestJson(`${apiBase}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ username: 'admin', password: 'admin123' })
  })
  return payload.data
}

const createPageClient = async () => {
  const target = await requestJson(`http://127.0.0.1:${debugPort}/json/new?${encodeURIComponent(`${adminBase}/login`)}`, {
    method: 'PUT'
  })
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
  return client
}

const navigateAndWait = async (client, url, waitMs) => {
  const load = client.once('Page.loadEventFired').catch(() => null)
  await client.send('Page.navigate', { url })
  await load
  await sleep(waitMs)
}

const saveScreenshot = async (client, filename) => {
  const result = await client.send('Page.captureScreenshot', {
    format: 'png',
    captureBeyondViewport: true
  })
  fs.writeFileSync(path.join(screenshotDir, filename), Buffer.from(result.data, 'base64'))
}

const main = async () => {
  await launchEdge()
  const auth = await login()
  const client = await createPageClient()

  await client.send('Runtime.evaluate', {
    expression: `
      localStorage.setItem('accessToken', ${JSON.stringify(auth.accessToken)});
      localStorage.setItem('user', ${JSON.stringify(JSON.stringify(auth.user))});
      true;
    `,
    awaitPromise: true
  })

  for (const page of pages) {
    await navigateAndWait(client, page.url, page.waitMs)
    await saveScreenshot(client, page.file)
    console.log(`saved ${path.join(screenshotDir, page.file)}`)
  }

  await client.send('Browser.close').catch(() => null)
  client.close()
}

main().catch(error => {
  console.error(error)
  process.exit(1)
})
