# Hiện Trạng Triển Khai Mobile (PROJECT_STATE — ocop-trust-mobile)

> **Mục đích:** Theo dõi tiến độ triển khai ứng dụng di động Flutter **OCOP-Trust Mobile** và mức độ đấu nối API Token-based với Backend `ocop-trust`.

---

## 1. Hạ Tầng Nền Tảng (Foundation)

| Hạng mục | Trạng thái | Ghi chú |
| :--- | :---: | :--- |
| Cấu trúc dự án Flutter 3 + `pubspec.yaml` + `analysis_options.yaml` | ✅ Done | Đã tạo sẵn cấu trúc Feature-first, cần chạy `flutter create .` để sinh thư mục `android/` và `ios/` sau khi cài Flutter SDK |
| Design System (`AppColors`, `AppTheme`) | ✅ Done | Đồng bộ 100% với `ocop-trust-web`: `#15803D`, `#D97706`, `#F8FAFC`, `Inter` |
| Secure Token Storage (`TokenStorage`) | ✅ Done | Lưu `accessToken` & `refreshToken` bằng `FlutterSecureStorage` (Keystore/Keychain) |
| HTTP Client (`ApiClient` + `AuthInterceptor`) | ✅ Done | Gắn `Authorization: Bearer <token>`, tự động single-flight `POST /auth/refresh` khi gặp `401` (Token Rotation), bóc envelope `{ success, data, meta }` |
| Điều hướng (`GoRouter` + Bottom Navigation Shell) | ✅ Done | 5 tab chính: Trang chủ, Nông sản, Quét QR, Giỏ hàng, Tài khoản + routes `/login`, `/register` |
| Shared UI & Formatters (`formatVnd`, `formatDate`, `OcopStarBadge`, `StateViews`) | ✅ Done | Chuẩn tiền tệ `195.000đ` và ngày `dd/MM/yyyy` |

---

## 2. Danh Mục Màn Hình MVP (Phân hệ Consumer)

| # | Màn hình | Route | API Backend chính | Trạng thái |
| :-: | :--- | :--- | :--- | :---: |
| 1 | Đăng Nhập & Đăng Ký (Token Auth) | `/login`, `/register` | `POST /auth/login`, `POST /auth/register`, `POST /auth/refresh`, `POST /auth/logout`, `GET /auth/me` | 🚧 Foundation Ready (Login/AuthController đã đấu nối API) |
| 2 | Trang Chủ OCOP-Trust | `/` | `GET /categories`, `GET /products` | ⏳ Pending (Shell Ready) |
| 3 | Danh Mục & Tìm Kiếm Nông Sản | `/catalog` | `GET /categories`, `GET /products` | ⏳ Pending (Shell Ready) |
| 4 | Chi Tiết Sản Phẩm, Biến Thể & Đánh Giá | `/products/:id` | `GET /products/:id`, `GET /products/:id/reviews`, `POST /cart/items` | ⏳ Pending |
| 5 | Quét Mã QR & Xác Thực SHA-256 | `/scan`, `/traceability/:hash` | `GET /traceability/verify/:hash` | ⏳ Pending (Scanner Shell Ready) |
| 6 | Giỏ Hàng Đa Gian Hàng | `/cart` | `GET/PATCH/DELETE /cart/*` | ⏳ Pending (Shell Ready) |
| 7 | Thanh Toán & VietQR PayOS | `/checkout` | `POST /orders/preview-shipping`, `POST /orders/checkout` | ⏳ Pending |
| 8 | Quản Lý Đơn Mua, Review & Khiếu Nại | `/orders` | `GET /orders`, `POST /orders/:id/cancel`, `POST /reviews` | ⏳ Pending |
| 9 | Trợ Lý AI Tư Vấn Nông Sản | `/assistant` | `POST /chatbot/chat` | ⏳ Pending |
| 10 | Tài Khoản, Sổ Địa Chỉ & Thông Báo | `/account` | `GET/PATCH /me/profile`, `/me/addresses/*` | ⏳ Pending (Shell Ready) |
