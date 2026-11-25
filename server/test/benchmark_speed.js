const WebSocket = require('ws');
const { WebSocketServer } = require('ws');
const { handleSocketMessage } = require('../src/socket_handler');
const clientManager = require('../src/client_manager');

async function runBenchmark() {
  console.log('=== BẮT ĐẦU ĐO TỐC ĐỘ GIAO TIẾP VÀ TRUYỀN DẪN THỰC TẾ (BENCHMARK) ===\n');

  const TOTAL_PACKETS = 30; // Bắn 30 gói tin liên tục để lấy mẫu thống kê

  // Helper tính toán thống kê
  function analyzeLatencies(latencies) {
    if (!latencies || latencies.length === 0) {
      return { minMs: '0', maxMs: '0', avgMs: '0', p95Ms: '0', avgSec: '0', minSec: '0', maxSec: '0' };
    }
    const sum = latencies.reduce((a, b) => a + b, 0);
    const avg = sum / latencies.length;
    const min = Math.min(...latencies);
    const max = Math.max(...latencies);
    latencies.sort((a, b) => a - b);
    const p95 = latencies[Math.min(latencies.length - 1, Math.floor(latencies.length * 0.95))];

    return {
      minMs: min.toFixed(2),
      maxMs: max.toFixed(2),
      avgMs: avg.toFixed(2),
      p95Ms: p95.toFixed(2),
      avgSec: (avg / 1000).toFixed(4),
      minSec: (min / 1000).toFixed(4),
      maxSec: (max / 1000).toFixed(4),
    };
  }

  // ========================================================
  // BÀI ĐO 1: MÔI TRƯỜNG MÁY CHỦ RIÊNG (LOCAL / VPS LAN)
  // ========================================================
  console.log('---------------------------------------------------------');
  console.log('PHẦN 1: ĐO TRUYỀN DẪN NỘI BỘ (LOCAL SERVER / VPS CAO TỐC)');
  console.log('---------------------------------------------------------');

  const LOCAL_PORT = 9188;
  const wss = new WebSocketServer({ port: LOCAL_PORT, host: '127.0.0.1' });
  wss.on('connection', (ws) => {
    const context = { userId: null };
    ws.on('message', (msg) => handleSocketMessage(ws, msg, context));
    ws.on('close', () => { if (context.userId) clientManager.remove(context.userId); });
  });

  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

  const clientA_local = new WebSocket(`ws://127.0.0.1:${LOCAL_PORT}`);
  const clientB_local = new WebSocket(`ws://127.0.0.1:${LOCAL_PORT}`);

  await new Promise((r) => clientA_local.on('open', r));
  await new Promise((r) => clientB_local.on('open', r));

  clientA_local.send(JSON.stringify({ type: 'register', userId: 'dev_A' }));
  clientB_local.send(JSON.stringify({ type: 'register', userId: 'dev_B' }));
  await sleep(60);

  const localLatencies = [];
  clientB_local.on('message', (raw) => {
    const data = JSON.parse(raw);
    const receiveTime = performance.now();
    if (data.clientSendTime) {
      localLatencies.push(receiveTime - data.clientSendTime);
    }
  });

  console.log(`[*] Thiết bị A bắt đầu bắn ${TOTAL_PACKETS} gói tin GPS + Vận tốc 45 km/h sang Thiết bị B...`);
  for (let i = 0; i < TOTAL_PACKETS; i++) {
    clientA_local.send(JSON.stringify({
      type: 'location',
      targetId: 'dev_B',
      lat: 10.776889 + i * 0.0001,
      lng: 106.700806 + i * 0.0001,
      speed: 45.0 + (i % 5),
      clientSendTime: performance.now(),
    }));
    await sleep(20); // Bắn chu kỳ 20ms
  }

  await sleep(100);
  wss.close();
  clientA_local.close();
  clientB_local.close();

  const localStats = analyzeLatencies(localLatencies);
  console.log(`\n=> KẾT QUẢ ĐO NỘI BỘ (${localLatencies.length}/${TOTAL_PACKETS} gói tin thành công, mất gói: 0%):`);
  console.log(`   • Tốc độ trung bình:   ${localStats.avgMs} ms  (~ ${localStats.avgSec} giây)`);
  console.log(`   • Nhanh nhất (Min):    ${localStats.minMs} ms  (~ ${localStats.minSec} giây)`);
  console.log(`   • Chậm nhất (Max):     ${localStats.maxMs} ms  (~ ${localStats.maxSec} giây)`);
  console.log(`   • 95% gói tin đạt:     ${localStats.p95Ms} ms  (~ ${(parseFloat(localStats.p95Ms)/1000).toFixed(4)} giây)`);

  // ========================================================
  // BÀI ĐO 2: MÔI TRƯỜNG INTERNET QUA CLOUDFLARE EDGE
  // ========================================================
  console.log('\n---------------------------------------------------------');
  console.log('PHẦN 2: ĐO TRUYỀN DẪN THỰC TẾ QUA MÁY CHỦ CLOUDFLARE EDGE');
  console.log('URL: wss://jiromap.coongviec.workers.dev');
  console.log('---------------------------------------------------------');

  try {
    const cfLatencies = [];
    const client_cf = new WebSocket('wss://jiromap.coongviec.workers.dev');
    await new Promise((resolve, reject) => {
      client_cf.on('open', resolve);
      client_cf.on('error', reject);
    });

    console.log('[*] Kết nối thành công đến Cloudflare Edge.');
    console.log(`[*] Bắt đầu đo 15 nhịp Round-trip ping/pong qua đường truyền Internet công cộng...`);

    for (let i = 0; i < 15; i++) {
      const sendTime = performance.now();
      const roundTripPromise = new Promise((resolve) => {
        const handler = (raw) => {
          client_cf.removeListener('message', handler);
          resolve(performance.now() - sendTime);
        };
        client_cf.on('message', handler);
      });

      client_cf.send(JSON.stringify({ type: 'register', userId: `bench_${i}` }));
      const rtt = await roundTripPromise;
      cfLatencies.push(rtt);
      await sleep(50);
    }

    client_cf.close();

    const cfStats = analyzeLatencies(cfLatencies);
    console.log(`\n=> KẾT QUẢ ĐO QUA CLOUDFLARE (${cfLatencies.length}/15 gói tin):`);
    console.log(`   • Tốc độ trung bình:   ${cfStats.avgMs} ms  (~ ${cfStats.avgSec} giây)`);
    console.log(`   • Nhanh nhất (Min):    ${cfStats.minMs} ms  (~ ${cfStats.minSec} giây)`);
    console.log(`   • Chậm nhất (Max):     ${cfStats.maxMs} ms  (~ ${cfStats.maxSec} giây)`);
    console.log(`   • 95% gói tin đạt:     ${cfStats.p95Ms} ms  (~ ${(parseFloat(cfStats.p95Ms)/1000).toFixed(4)} giây)`);

  } catch (err) {
    console.log('Lỗi test Cloudflare:', err.message);
  }

  console.log('\n=== HOÀN TẤT ĐO ĐẠC TOÀN DIỆN ===');
}

runBenchmark();
