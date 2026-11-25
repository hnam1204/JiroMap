# BUMP TRACKER (Android & iOS)

Ứng dụng theo dõi vị trí và tốc độ di chuyển ($km/h$) thời gian thực giữa bạn bè, phong cách tối giản kiểu Bump / Zenly.
* **Chi phí bản đồ**: 0đ vĩnh viễn (Sử dụng MapLibre + OpenFreeMap Positron).
* **Nền tảng**: Android (APK) & iOS (IPA qua Sideload).

---

## Cấu trúc dự án

```
.
├── server/               # Backend WebSocket siêu nhẹ (Node.js)
│   ├── server.js         # Xử lý kết nối, định tuyến tọa độ + tốc độ
│   └── package.json
├── client/               # Mã nguồn Flutter (Android + iOS)
│   ├── lib/main.dart     # Toàn bộ logic Bản đồ, GPS, Tốc độ km/h, Socket
│   └── pubspec.yaml
└── .github/workflows/    # CI/CD tự động build file .apk và .ipa khi push code
```

---

## 1. Khởi động Backend (Máy chủ)

Mở terminal tại thư mục gốc:

```powershell
cd server
npm start
```
*Server sẽ lắng nghe tại cổng `ws://localhost:8080` (hoặc cổng gán bởi biến môi trường `PORT`).*

---

## 2. Chạy ứng dụng trên Android (Máy ảo hoặc Máy thật)

Mở một terminal mới:

```powershell
cd client
flutter run
```

* **Lưu ý cấu hình IP Server**:
  * Nếu chạy trên **Android Emulator**: Nhấn icon Cài đặt (bánh răng) ở góc trên, nhập server: `ws://10.0.2.2:8080`.
  * Nếu chạy trên **Điện thoại thật**: Nhập địa chỉ IP Wi-Fi của máy tính (ví dụ: `ws://192.168.1.15:8080`).

---

## 3. Xuất file cài đặt (Build Release)

### Xuất file APK cho Android:
```powershell
cd client
flutter build apk --release
```
*File xuất xưởng nằm tại*: `client/build/app/outputs/flutter-apk/app-release.apk`.

### Xuất file IPA cho iOS (Tự động qua GitHub Actions):
1. Đẩy code lên repository GitHub của He:
   ```powershell
   git add .
   git commit -m "feat: release v1.0.0"
   git tag v1.0.0
   git push origin main --tags
   ```
2. Máy chủ GitHub macOS sẽ tự động biên dịch và tạo sẵn file `app-release.ipa` trong mục **Releases** trên GitHub.
3. Người dùng tải file `.ipa` về và cài vào iPhone bằng **Sideloadly**, **AltStore** hoặc **TrollStore**.
