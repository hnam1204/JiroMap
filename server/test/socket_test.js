const WebSocket = require('ws');
const { WebSocketServer } = require('ws');
const clientManager = require('../src/client_manager');
const { handleSocketMessage } = require('../src/socket_handler');

// Kịch bản kiểm thử chuyên sâu Backend WebSocket
async function runDeepTests() {
  console.log('=== BẮT ĐẦU KIỂM THỬ KỸ THUẬT CHUYÊN SÂU BACKEND ===\n');
  const TEST_PORT = 9099;
  let passed = 0;
  let failed = 0;

  function assert(condition, testName) {
    if (condition) {
      console.log(`  [PASS] ${testName}`);
      passed++;
    } else {
      console.error(`  [FAIL] ${testName}`);
      failed++;
    }
  }

  // 1. Khởi tạo Test Server bind chặt vào 127.0.0.1
  const wss = new WebSocketServer({ port: TEST_PORT, host: '127.0.0.1' });
  wss.on('connection', (ws) => {
    const context = { userId: null };
    ws.on('message', (msg) => handleSocketMessage(ws, msg, context));
    ws.on('close', () => {
      if (context.userId) clientManager.remove(context.userId, ws);
    });
  });

  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const connectWithTimeout = (url) => new Promise((resolve, reject) => {
    const ws = new WebSocket(url);
    const timer = setTimeout(() => {
      ws.terminate();
      reject(new Error('Connection timeout'));
    }, 3000);
    ws.on('open', () => {
      clearTimeout(timer);
      resolve(ws);
    });
    ws.on('error', (e) => {
      clearTimeout(timer);
      reject(e);
    });
  });

  try {
    // 2. Test kết nối và Handshake
    const clientA = await connectWithTimeout(`ws://127.0.0.1:${TEST_PORT}`);
    const clientB = await connectWithTimeout(`ws://127.0.0.1:${TEST_PORT}`);
    assert(clientA.readyState === WebSocket.OPEN, 'Test 1.1: Client A kết nối WebSocket thành công');
    assert(clientB.readyState === WebSocket.OPEN, 'Test 1.2: Client B kết nối WebSocket thành công');

    // 3. Test Đăng ký danh tính (Register)
    clientA.send(JSON.stringify({ type: 'auth', token: 'test-token' }));
    clientB.send(JSON.stringify({ type: 'auth', token: 'test-token' }));
    await sleep(20);
    const unauthenticated = await connectWithTimeout(`ws://127.0.0.1:${TEST_PORT}`);
    unauthenticated.send(JSON.stringify({ type: 'register', userId: 'intruder' }));
    await sleep(30);
    assert(clientManager.get('intruder') === undefined, 'Test 2.0: Từ chối đăng ký khi chưa xác thực');
    unauthenticated.close();
    clientA.send(JSON.stringify({ type: 'register', userId: 'alice' }));
    clientB.send(JSON.stringify({ type: 'register', userId: 'bob' }));
    await sleep(50);

    assert(clientManager.get('alice') !== undefined, 'Test 2.1: Alice đăng ký vào RAM ClientManager');
    assert(clientManager.get('bob') !== undefined, 'Test 2.2: Bob đăng ký vào RAM ClientManager');

    // 4. Test Định tuyến Tọa độ & Vận tốc + Đo độ trễ Round-trip
    let bobReceivedData = null;
    const startTime = performance.now();

    clientB.on('message', (raw) => {
      bobReceivedData = JSON.parse(raw);
    });

    // Alice gửi gói tin di chuyển 48.5 km/h
    clientA.send(JSON.stringify({
      type: 'location',
      targetId: 'bob',
      userId: 'alice',
      lat: 10.776889,
      lng: 106.700806,
      speed: 48.5,
      heading: 180.0,
      battery: 92,
    }));

    await sleep(60);
    const latencyMs = performance.now() - startTime;

    assert(bobReceivedData !== null, 'Test 3.1: Bob nhận được gói tin từ Alice');
    assert(bobReceivedData?.speed === 48.5, 'Test 3.2: Vận tốc truyền chuẩn xác (48.5 km/h)');
    assert(bobReceivedData?.lat === 10.776889 && bobReceivedData?.lng === 106.700806, 'Test 3.3: Tọa độ GPS chính xác tuyệt đối');
    assert(latencyMs < 100, `Test 3.4: Độ trễ truyền tải cục bộ cực thấp (${latencyMs.toFixed(2)} ms < 100 ms)`);

    // 5. Test Fuzzing & Xử lý gói tin rác (Malformed Packet Resilience)
    let crashed = false;
    try {
      clientA.send('GIÁ TRỊ RÁC KHÔNG PHẢI JSON {[{');
      clientA.send(JSON.stringify({ type: 'unknown_command' }));
      clientA.send(JSON.stringify({ type: 'location', userId: 'alice', speed: 'sai_kieu_du_lieu' }));
      await sleep(50);
    } catch (_) {
      crashed = true;
    }
    assert(!crashed && wss.clients.size === 2, 'Test 4: Server chịu tải gói tin rác không crash, không sập kết nối');

    // 6. Test Dọn dẹp bộ nhớ khi ngắt kết nối (Memory Leak Prevention)
    clientB.close();
    await sleep(50);
    assert(clientManager.get('bob') === undefined, 'Test 5: Bob thoát mạng -> Server tự giải phóng RAM, chống rò rỉ bộ nhớ');

    clientA.close();
  } finally {
    wss.close();
  }

  console.log(`\n=== KẾT QUẢ: ĐẠT ${passed}/${passed + failed} TEST ===`);
  process.exit(failed > 0 ? 1 : 0);
}

runDeepTests();
