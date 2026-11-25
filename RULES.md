# QUY CHUẨN KIẾN TRÚC & PHÁT TRIỂN (PROJECT RULES)

Áp dụng cho toàn bộ dự án JiroMap / Bump Tracker (Client & Server). Mọi thay đổi mã nguồn phải tuân thủ nghiêm ngặt các nguyên tắc sau:

---

## 1. Nguyên tắc Tổ chức File (File Boundary Rules)
* **Quy tắc < 150 dòng**: Mỗi file source code không vượt quá 150 - 200 dòng. Nếu vượt quá, bắt buộc phải tách nhỏ ra thành component/widget/service độc lập.
* **Đơn nhiệm (Single Responsibility)**: Một file chỉ giải quyết đúng một việc:
  * File `service/` chỉ xử lý logic phần cứng/mạng, tuyệt đối KHÔNG chứa UI hay Widget.
  * File `widget/` chỉ vẽ giao diện và nhận callback, KHÔNG trực tiếp gọi API hay WebSocket.
  * File `model/` chỉ định nghĩa cấu trúc dữ liệu, `fromJson`, `toJson`.
* **Không Hardcode**: Toàn bộ URL, Port, màu sắc, tọa độ mặc định, chu kỳ timer phải đặt trong `core/constants/`.

---

## 2. Cấu trúc Thư mục Chuẩn

### A. Frontend Mobile (`client/lib/`)
```
lib/
├── main.dart                      # Bootstrap app, nạp theme
├── core/
│   ├── constants/
│   │   ├── app_constants.dart     # URLs, Tile Server, timer intervals
│   │   └── app_colors.dart        # Bảng màu UI phong cách Bump
│   └── utils/
│       └── formatters.dart        # Quy đổi đơn vị (m/s -> km/h, format text)
├── models/
│   ├── telemetry_data.dart        # Data model: vị trí, tốc độ, heading
│   └── connection_config.dart     # Config ID người dùng và URL server
├── services/
│   ├── location_service.dart      # Stream GPS, phân quyền vị trí
│   └── websocket_service.dart     # Kết nối, tự reconnect, dispatch gói tin
└── ui/
    ├── screens/
    │   └── map_screen.dart        # Màn hình bản đồ trung tâm (ghép nối các widget)
    └── widgets/
        ├── connection_badge.dart  # Pill báo trạng thái Online/Offline
        ├── speedometer_hud.dart   # Đồng hồ km/h góc trái
        ├── friend_status_card.dart# Thẻ thông tin bạn bè góc phải
        └── settings_dialog.dart   # Hộp thoại đổi ID và IP server
```

### B. Backend (`server/`)
```
server/
├── server.js                      # Entry point, khởi động HTTP/WS server
└── src/
    ├── config.js                  # Biến môi trường, port, heartbeat interval
    ├── client_manager.js          # Quản lý danh sách socket trong RAM (Map)
    ├── socket_handler.js          # Bộ phân loại gói tin ('register', 'location', 'chat')
    └── heartbeat.js               # Quét và dọn socket chết định kỳ
```

---

## 3. Quản lý Tài nguyên & Vòng đời (Lifecycle)
* Mọi `StreamSubscription`, `WebSocketChannel`, `Timer` tạo ra đều **BẮT BUỘC** phải có lệnh hủy trong `dispose()` hoặc `close()`.
* Chống rò rỉ bộ nhớ (Memory Leak): Khi user offline, server phải xóa ngay instance socket khỏi RAM.

---

## 4. Giao thức Truyền tin (Contract)
* Mọi gói tin truyền qua lại giữa Client và Server bắt buộc có trường `type`:
  * `type: "register"` -> Đăng ký danh tính.
  * `type: "location"` -> Tọa độ + tốc độ di chuyển.
  * `type: "friend_update"` -> Server bắn tọa độ bạn bè cho client.
