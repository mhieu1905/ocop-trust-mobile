# OCOP-Trust Mobile (Flutter)

Ứng dụng di động đa nền tảng (Android & iOS) cho sàn thương mại điện tử nông sản **OCOP-Trust** — hỗ trợ mua sắm nông sản OCOP 3★–5★, quét mã QR xác thực truy xuất nguồn gốc **SHA-256**, thanh toán **VietQR PayOS** và trợ lý AI tư vấn nông sản.

## Yêu cầu môi trường

- Flutter SDK `>= 3.24` (Dart `>= 3.5`)
- Backend `ocop-trust` đang chạy tại cổng `9000` (`http://127.0.0.1:9000/api`)

## Thiết lập lần đầu (sau khi cài Flutter SDK)

```bash
cd /home/lvmhieu1/project/ocop-trust-mobile

# 1. Sinh thư mục nền tảng android/ và ios/ (giữ nguyên toàn bộ code trong lib/ và pubspec.yaml)
flutter create . --org com.ocoptrust --project-name ocop_trust_mobile --platforms=android,ios

# 2. Cài đặt dependencies
flutter pub get

# 3. Kiểm tra static analysis
flutter analyze

# 4. Chạy ứng dụng (Android Emulator mặc định trỏ http://10.0.2.2:9000/api)
flutter run

# Hoặc truyền URL backend cụ thể (ví dụ máy thật cùng mạng LAN):
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:9000/api
```

## Cơ chế xác thực (Token-based)

Ứng dụng sử dụng **JWT Bearer Token + Refresh Token Rotation** tương thích trực tiếp với Backend `ocop-trust`:
- `accessToken` và `refreshToken` được lưu mã hóa trong **Android Keystore / iOS Keychain** (`FlutterSecureStorage`).
- Mọi request đi qua `ApiClient` được tự động gắn header `Authorization: Bearer <accessToken>`.
- Khi nhận HTTP `401`, `AuthInterceptor` tự động gọi `POST /auth/refresh` với `{ "refreshToken": "..." }` (có cơ chế khóa single-flight tránh gọi trùng lặp), lưu cặp token mới và thử lại request ban đầu.
