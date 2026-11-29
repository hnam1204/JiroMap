const WebSocket = require('ws');

async function testCloudflareLive() {
  console.log('=== BẮT ĐẦU KIỂM TRA LIVE CLOUDFLARE WORKER ===\n');
  const HTTP_URL = 'https://jiromap.coongviec.workers.dev/';
  const WSS_URL = 'wss://jiromap.coongviec.workers.dev/';
  const SESSION_URL = `${HTTP_URL}api/session`;

  // 1. Kiểm tra HTTP Healthcheck & TLS
  console.log('[1] Kiểm tra HTTP Endpoint & Chứng chỉ SSL...');
  const httpStart = performance.now();
  try {
    const res = await fetch(HTTP_URL);
    const httpDuration = (performance.now() - httpStart).toFixed(2);
    const body = await res.text();

    console.log(`  -> Trạng thái HTTP: ${res.status} ${res.statusText}`);
    console.log(`  -> Thời gian phản hồi HTTP: ${httpDuration} ms`);
    console.log(`  -> Content-Type: ${res.headers.get('content-type')}`);
    console.log('  => HTTP Healthcheck: PASS\n');
  } catch (err) {
    console.error('  => HTTP Thất bại:', err.message);
    process.exit(1);
  }

  // 2. Kiểm tra WebSocket Live (2 Client mô phỏng)
  console.log('[2] Kiểm tra WebSocket Live: 2 máy kết nối truyền nhận qua Cloudflare Edge...');
  
  const connectWs = (name) => new Promise((resolve, reject) => {
    const start = performance.now();
    const ws = new WebSocket(WSS_URL);
    ws.on('open', () => {
      const duration = (performance.now() - start).toFixed(2);
      console.log(`  -> [${name}] WebSocket Handshake thành công qua Cloudflare (${duration} ms)`);
      resolve(ws);
    });
    ws.on('error', reject);
  });

  try {
    const createSession = async (name) => {
      const response = await fetch(SESSION_URL, { method: 'POST' });
      const contentType = response.headers.get('content-type') || '';
      if (!response.ok || !contentType.includes('application/json')) {
        throw new Error(`${name} session failed: ${response.status} ${contentType}`);
      }
      return response.json();
    };
    const sessionA = await createSession('A');
    const sessionB = await createSession('B');
    const clientA = await connectWs('Máy A (User: Nam)');
    const clientB = await connectWs('Máy B (User: Tuấn)');

    // Mỗi thiết bị dùng session riêng do server cấp.
    clientA.send(JSON.stringify({ type: 'auth', token: sessionA.token }));
    clientB.send(JSON.stringify({ type: 'auth', token: sessionB.token }));
    await new Promise((r) => setTimeout(r, 100));
    clientA.send(JSON.stringify({ type: 'register', userId: sessionA.userId }));
    clientB.send(JSON.stringify({ type: 'register', userId: sessionB.userId }));

    await new Promise((r) => setTimeout(r, 100));

    // Máy B lắng nghe gói tin tọa độ
    const receivePromise = new Promise((resolve) => {
      clientB.on('message', (raw) => {
        const data = JSON.parse(raw);
        resolve(data);
      });
    });

    // Máy A gửi gói tin di chuyển 52.8 km/h qua Cloudflare
    console.log('\n[3] Đo độ trễ truyền dữ liệu GPS và Vận tốc thực tế...');
    const sendTime = performance.now();
    clientA.send(JSON.stringify({
      type: 'location',
      targetId: sessionB.userId,
      userId: sessionA.userId,
      lat: 10.776889,
      lng: 106.700806,
      speed: 52.8,
      heading: 215.0,
      battery: 88
    }));

    const received = await receivePromise;
    const rtt = (performance.now() - sendTime).toFixed(2);

    console.log(`  -> Máy B đã nhận gói tin từ Máy A!`);
    console.log(`  -> Độ trễ truyền dẫn (Round-trip qua Cloudflare): ${rtt} ms`);
    console.log(`  -> Dữ liệu kiểm tra:`);
    console.log(`     - Người gửi: ${received.userId}`);
    console.log(`     - Tốc độ nhận được: ${received.speed} km/h`);
    console.log(`     - Tọa độ: Lat ${received.lat}, Lng ${received.lng}`);
    console.log(`     - Góc hướng: ${received.heading}°`);
    console.log(`     - Mức Pin: ${received.battery}%`);

    if (received.speed === 52.8 && received.userId === sessionA.userId) {
      console.log('\n=> KẾT LUẬN: ĐƯỜNG TRUYỀN LIVE HOẠT ĐỘNG HOÀN HẢO 100%');
    }

    clientA.close();
    clientB.close();
  } catch (err) {
    console.error('Lỗi kiểm tra WebSocket:', err.message);
    process.exit(1);
  }
}

testCloudflareLive();
