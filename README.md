<div align="center">

# ⚡ Jiro Map
### Real-Time Social Telemetry & Live Speedometer Platform

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Cloudflare Workers](https://img.shields.io/badge/Cloudflare-Edge%20Workers-F38020?logo=cloudflare&logoColor=white)](https://workers.cloudflare.com/)
[![MapLibre GL](https://img.shields.io/badge/Map-MapLibre%20GL-blue?logo=openstreetmap&logoColor=white)](https://maplibre.org/)
[![Tile Server](https://img.shields.io/badge/Tile%20Provider-OpenFreeMap%20(0$)-green)](https://openfreemap.org)
[![Tests](https://img.shields.io/badge/Tests-local%20gates%20verified-blue)](https://github.com/hnam1204/JiroMap)
[![License](https://img.shields.io/badge/License-MIT-purple.svg)](LICENSE)

*Ứng dụng theo dõi vị trí và tốc độ di chuyển ($km/h$) thời gian thực giữa các thiết bị, mang nhận diện độc lập của Jiro Map. Hỗ trợ **Android (APK)**, **iOS (IPA Sideload)** và **Trình duyệt Web**.*

[🌐 Live Web Admin Dashboard](https://jiromap.coongviec.workers.dev/) • [📦 Tải bản phát hành](https://github.com/hnam1204/Jiro Map/releases) • [📋 Quy chuẩn Kiến trúc](RULES.md)

</div>

---

## 🌟 Điểm nổi bật & Khác biệt Kỹ thuật

* 🗺️ **Bản đồ Google Maps Chính hãng ($0 chi phí)**: Sử dụng trực tiếp tile Google Maps Đường phố (Roadmap) và Google Maps Vệ tinh (Hybrid). Chi tiết 100% từng số nhà, ngõ ngách, địa danh tiếng Việt tại Việt Nam, render mượt mà trên nền MapLibre GPU.
* ⚡ **Động học Tức thời (Live Telemetry)**: Thu thập GPS trực tiếp từ phần cứng, chuyển đổi $m/s \rightarrow km/h$, tự động kích hoạt trạng thái `⚡ ĐANG LÁI XE` khi tốc độ $\ge 15\text{ km/h}$.
* 🎨 **Giao diện Gen Z Thương mại hóa**:
  * Huy hiệu **JIRO 3D** đổ bóng gradient.
  * Viên thuốc kính mờ hiển thị **"🔒 Lượt xem hôm nay"**.
  * **Bottom Dock** nổi: Nút Trò chuyện tròn trung tâm, Scratch Map (Bản đồ sương mù), Địa điểm thân quen, và Nút định vị.
  * Thẻ bạn bè kính mờ (Glassmorphism) hiển thị avatar xe máy, % pin và tốc độ xe chạy.
* ☁️ **Cloudflare Edge Serverless & Web Admin**:
  * Triển khai toàn cầu tại [jiromap.coongviec.workers.dev](https://jiromap.coongviec.workers.dev/).
  * Tích hợp sẵn **Web Admin Dashboard** theo dõi trực quan vị trí và telemetry của toàn bộ thiết bị online trên trình duyệt.
* 📱 **Đa nền tảng (Cross-Platform)**:
  * **Android**: Build trực tiếp file `.apk`.
  * **iOS**: Hỗ trợ xuất file `.ipa` để cài ngoài qua Sideloadly / AltStore / TrollStore (bỏ qua phí $99/năm của Apple).
  * **Web**: Chạy mượt mà trên Chrome/Edge.

---

## 🏗️ Kiến trúc Hệ thống (System Architecture)

```
[Mobile App / Web Client] (Flutter + MapLibre)
   │
   ├──> GPS Hardware Stream (Đo tốc độ m/s -> km/h, lọc nhiễu tĩnh)
   ├──> UI Layer (Header 3D, Bottom Dock, Speed HUD, Chat Sheet)
   │
   └───(WebSocket wss://) ──< Độ trễ < 70ms >──┐
                                               ▼
[Cloudflare Edge Worker / Node.js Engine] (jiromap.coongviec.workers.dev)
   │
   ├──> 🌐 Web Admin Dashboard (Trực quan hóa bản đồ & danh sách thiết bị)
   ├──> 📡 REST API Engine (/api/status, /api/telemetry)
   └──> ⚡ WebSocket In-Memory Dispatcher (Định tuyến tọa độ 1-1 & Broadcast)
```

---

## 📁 Cấu trúc Thư mục Module hóa (Clean Architecture)

Dự án tuân thủ nghiêm ngặt nguyên tắc [RULES.md](RULES.md) (mỗi component một file độc lập, không vượt quá 150 dòng):

```
Jiro Map/
├── client/                        # Ứng dụng Flutter (Android, iOS, Web)
│   ├── lib/
│   │   ├── main.dart              # Bootstrap ứng dụng, khởi tạo Theme
│   │   ├── core/
│   │   │   ├── constants/         # Bảng màu Gen Z (app_colors), Style URL (app_constants)
│   │   │   └── utils/             # Quy đổi m/s -> km/h, text formatters
│   │   ├── models/                # TelemetryData, ConnectionConfig
│   │   ├── services/              # LocationService (GPS), WebSocketService (Mạng)
│   │   └── ui/
│   │       ├── screens/           # map_screen.dart (Ghép nối trung tâm)
│   │       └── widgets/           # TopHeaderBar, BottomDock, SpeedometerHud, ChatSheet...
│   └── web/                       # Mã nguồn Web & nhúng MapLibre Web SDK
├── server/                        # Backend Node.js Stateful Server (Chạy Local/VPS)
│   ├── server.js                  # Entry point
│   ├── src/                       # ClientManager, SocketHandler, Heartbeat
│   └── test/                      # Test suite kiểm thử chịu tải
├── cloudflare/                    # Backend Serverless Edge (Deploy Cloudflare Worker)
│   └── index.js                   # Web Admin Dashboard + REST API + WebSocket
├── .github/workflows/             # CI/CD tự động xuất file .apk và .ipa
└── wrangler.toml                  # Cấu hình triển khai Cloudflare
```

---

## 🚀 Hướng dẫn Khởi chạy & Sử dụng

### 1. Trải nghiệm ngay trên Web Admin (Không cần cài đặt)
Truy cập: **[https://jiromap.coongviec.workers.dev/](https://jiromap.coongviec.workers.dev/)**
* Theo dõi các máy đang truyền GPS thời gian thực.
* Kiểm tra trạng thái máy chủ Cloudflare tại Việt Nam.

---

### 2. Chạy ứng dụng Client (Flutter)

```powershell
# Chuyển vào thư mục client
cd client

# Chạy trên trình duyệt Web (Chrome)
flutter run -d chrome

# Hoặc cắm cáp chạy trực tiếp trên điện thoại Android
flutter run
```

---

### 3. Xuất file Cài đặt (Release Build)

#### Xuất file APK cho Android:
```powershell
cd client
flutter build apk --release
```
*File xuất xưởng*: `client/build/app/outputs/flutter-apk/app-release.apk`.

#### Xuất file IPA cho iOS:
Đẩy mã nguồn có gắn tag lên GitHub:
```powershell
git tag v1.0.0
git push origin main --tags
```
Hệ thống **GitHub Actions** sẽ tự động dùng máy chủ macOS biên dịch và đưa file `app-release.ipa` vào mục [Releases](https://github.com/hnam1204/Jiro Map/releases). Dùng **Sideloadly** hoặc **AltStore** để cài vào iPhone.

---

## 🧪 Kiểm thử kỹ thuật

Các gate phải chạy lại theo từng thay đổi; kết quả trong README không thay thế
evidence của CI hoặc kiểm thử production. Bộ local hiện gồm Flutter tests,
backend socket tests, session parser tests, syntax checks và dependency audit.

---

## 📜 Giấy phép & Bản quyền

Dự án phát hành theo giấy phép [MIT License](LICENSE). Hoàn toàn mở cho mục đích học tập, nghiên cứu và phát triển thương mại.
