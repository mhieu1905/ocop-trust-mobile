# CLAUDE.md — Mobile Agent Context & Rules (ocop-trust-mobile)

Bạn đang làm việc trong dự án Mobile **`ocop-trust-mobile`** (Flutter 3 + Dart 3 + Riverpod + GoRouter + Dio + FlutterSecureStorage).
**BẮT BUỘC ĐỌC VÀ TUÂN THỦ TẤT CẢ CÁC QUY TẮC DƯỚI ĐÂY TRƯỚC KHI VIẾT BẤT KỲ DÒNG CODE NÀO.**

---

## 1. Bản Chất Dự Án & Nguồn Sự Thật (Single Source of Truth)

**OCOP-Trust Mobile** là ứng dụng di động đa nền tảng (Android & iOS) phục vụ **Người tiêu dùng (Consumer)** thuộc hệ sinh thái sàn thương mại điện tử nông sản **OCOP-Trust**:
- Mua sắm nông sản OCOP 3★–5★, giỏ hàng đa gian hàng, thanh toán VietQR PayOS, theo dõi đơn hàng & đánh giá.
- **Quét mã QR bằng Camera** để xác thực truy xuất nguồn gốc **SHA-256** tức thì.
- **Trợ lý AI tư vấn nông sản OCOP** tích hợp trực tiếp.

### Nguồn tham chiếu bắt buộc:
- **Backend API Contract:** Luôn đối chiếu trực tiếp tại `../ocop-trust/PROJECT_STATE.md` (envelope `{ success: true, data, meta }`).
- **Cơ chế xác thực Mobile (Token-based):**
  - Backend `ocop-trust` hỗ trợ sẵn **Hybrid Authentication**: `AuthGuard` và `OptionalAuthGuard` ưu tiên đọc `Authorization: Bearer <accessToken>` trước khi fallback sang Cookie.
  - `POST /auth/login`, `POST /auth/register`, `POST /auth/verify-email`, `POST /auth/refresh` đều trả về `accessToken`, `accessTokenExpires`, `refreshToken`, `refreshTokenExpires`, `user` trong JSON body.
  - `POST /auth/refresh` và `POST /auth/logout` nhận `{ refreshToken }` trực tiếp trong request body.

---

## 2. 🚫 MUST-NEVER (Quy Tắc Bất Biến)

1. **CẤM lưu `accessToken` hoặc `refreshToken` vào `SharedPreferences` hoặc file plain text**:
   - Bắt buộc lưu qua `TokenStorage` (`lib/core/storage/token_storage.dart`) sử dụng `FlutterSecureStorage` (Android Keystore / iOS Keychain).
   - CẤM `print()` hoặc `debugPrint()` token, mật khẩu, hoặc PII nhạy cảm.
2. **CẤM phá vỡ Design System `OCOP-Trust`**:
   - **Màu chính (Primary):** Forest Green `#15803D` (`AppColors.brandPrimary`). CẤM dùng màu xanh dương cho nút CTA chính.
   - **Màu nhấn OCOP (Accent):** Harvest Gold `#D97706` / `#FEF3C7` (`AppColors.brandGold`) cho huy hiệu sao `OCOP 3★ / 4★ / 5★`.
   - **Nền (Surface):** `#F8FAFC` (`AppColors.surfaceCanvas`), thẻ `#FFFFFF`, viền `#E2E8F0`.
   - **Font chữ:** **Inter** (`google_fonts`). Dùng font monospace cho mã băm SHA-256.
3. **CẤM gọi `Dio` trực tiếp trong Widget/Screen**:
   - Tách lớp chuẩn: `Screen/Widget -> Riverpod Provider/Controller -> Feature API (*.dart) -> ApiClient`.
4. **CẤM viết tiếng Việt trong code logic (ENGLISH ONLY IN CODE)**:
   - Toàn bộ comments, Dartdoc, tên file, class, biến, hàm và test descriptions phải là **100% Tiếng Anh**.
   - Chỉ nhãn UI hiển thị cho người dùng cuối mới dùng Tiếng Việt.

---

## 3. ✅ ALWAYS (Luôn Luôn Phải Làm)

1. **Xử lý đủ 4 trạng thái UI:** `Loading`, `Empty`, `Error` (có nút "Thử lại"), và `Success` (định dạng VND `195.000đ` và ngày `dd/MM/yyyy`).
2. **Kiểm chứng trước khi bàn giao:** Chạy `flutter analyze` (0 issues) và `flutter test` trước khi chốt tính năng.
3. **Cập nhật `PROJECT_STATE.md`** ngay khi hoàn thành màn hình hoặc module mới.
