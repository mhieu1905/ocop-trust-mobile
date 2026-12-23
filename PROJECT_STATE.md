# Hiện Trạng Triển Khai Mobile (PROJECT_STATE — ocop-trust-mobile)

> **Mục đích:** Theo dõi tiến độ triển khai ứng dụng di động Flutter **OCOP-Trust Mobile** và mức độ đấu nối API Token-based với Backend `ocop-trust`.

---

## 1. Hạ Tầng Nền Tảng (Foundation)

| Hạng mục | Trạng thái | Ghi chú |
| :--- | :---: | :--- |
| Cấu trúc dự án Flutter 3 + `pubspec.yaml` + `analysis_options.yaml` | ✅ Done | Cấu trúc Feature-first chuẩn Riverpod + GoRouter + Dio |
| Design System (`AppColors`, `AppTheme`) | ✅ Done | Đồng bộ 100% với `ocop-trust-web`: `#15803D`, `#D97706`, `#F8FAFC`, `Inter` + nâng cấp Organic Biophilic UI/UX (rounded 18–22px, soft shadows, floating SnackBar, BottomSheet, Dialog, TabBar themes) |
| Secure Token Storage (`TokenStorage`) | ✅ Done | Lưu `accessToken` & `refreshToken` bằng `FlutterSecureStorage` (Keystore/Keychain) |
| HTTP Client (`ApiClient` + `AuthInterceptor` + `ApiEnvelope` + Binary Stream) | ✅ Done | Mặc định trỏ về `https://api.ocop-trust.online/api` (override qua `--dart-define=API_BASE_URL`), single-flight `POST /auth/refresh` khi gặp `401` (Token Rotation), bóc envelope `{ statusCode, message, data, pagination }`, hỗ trợ tải chứng từ PDF an toàn (`downloadBinary` + chống Path Traversal + kiểm tra magic bytes `%PDF-`) |
| Upload Media Presigned URL (`MediaUploadService`) | ✅ Done | Luồng 3 bước `POST /media/presign` → PUT trực tiếp lên S3/MinIO → `POST /media/:id/confirm` (`AVATAR`, `REVIEW`, `RETURN_EVIDENCE`, `CHAT`) |
| Điều hướng (`GoRouter` + Bottom Navigation Shell) | ✅ Done | 5 tab chính với `HapticFeedback`, pill indicator mượt, nút Quét QR trung tâm nổi bật + đầy đủ routes `/login`, `/register`, `/verify-email`, `/forgot-password`, `/security/password`, `/products/:id`, `/shops/:id`, `/favorites`, `/traceability/:hash`, `/traceability/batch/:hash`, `/checkout`, `/checkout/payos`, `/orders`, `/orders/:id`, `/reviews`, `/chats`, `/chats/:id`, `/ocop-map`, `/assistant`, `/addresses`, `/profile/edit`, `/notifications` |
| Shared UI & Formatters (`formatVnd`, `formatDate`, `maskBankAccount`, `formatFileSize`, `OcopStarBadge`, `StateViews`, `SurfaceCard`, `ShimmerSkeleton`) | ✅ Done | Chuẩn tiền tệ `195.000đ`, ngày `dd/MM/yyyy`, che số tài khoản PII `****6789`, shimmer skeleton loading thuần Flutter |
| CI/CD Phát Hành OTA Android APK (`GitHub Actions` + `Firebase App Distribution`) | ✅ Done | Cấu hình ký Release cố định trong `android/app/build.gradle.kts`, tự tăng `versionCode` theo `github.run_number` và đẩy thẳng lên **Firebase App Tester** qua `.github/workflows/android-firebase-distribution.yml` (kèm hướng dẫn tại `docs/deployment/android-firebase-distribution.md`) |

---

## 2. Danh Mục Màn Hình & Phân Hệ Đã Triển Khai (Phân hệ Consumer)

| # | Màn hình / Tính năng | Route | API Backend chính | Trạng thái |
| :-: | :--- | :--- | :--- | :---: |
| 1 | Đăng Nhập, Đăng Ký, Xác Thực OTP, Quên & Đổi Mật Khẩu | `/login`, `/register`, `/verify-email`, `/forgot-password`, `/security/password` | `POST /auth/login`, `POST /auth/register`, `POST /auth/verify-email`, `POST /auth/resend-verification-otp`, `POST /auth/forgot-password`, `POST /auth/reset-password`, `PATCH /auth/change-password`, `POST /auth/refresh`, `POST /auth/logout`, `GET /auth/me` | ✅ Done (Đợt 1 + Đợt 6) |
| 2 | Trang Chủ OCOP-Trust | `/` | `GET /categories`, `GET /products` | ✅ Done (Đợt 1) |
| 3 | Danh Mục & Tìm Kiếm Nông Sản | `/catalog` | `GET /categories`, `GET /products` | ✅ Done (Đợt 1) |
| 4 | Chi Tiết Sản Phẩm, Biến Thể, Thẻ Gian Hàng & Đánh Giá | `/products/:id` | `GET /products/:id`, `GET /products/:id/reviews`, `POST /cart/items`, `POST/DELETE /me/wishlist/:productId`, `POST/DELETE /me/following-shops/:shopId` | ✅ Done (Đợt 1 + Đợt 4) |
| 5 | Quét Mã QR & Xác Thực Sản Phẩm / Lô Sản Xuất Blockchain v2 | `/scan`, `/traceability/:hash`, `/traceability/batch/:hash` | `GET /traceability/verify/:hash`, `GET /traceability/batches/verify/:hash` (Timeline 5 chặng, `fileSha256` chứng nhận gốc, `scanStats` chống giả) | ✅ Done (Đợt 2 + Đợt 4) |
| 6 | Giỏ Hàng Đa Gian Hàng | `/cart` | `GET/PATCH/DELETE /cart/*` | ✅ Done (Đợt 2) |
| 7 | Thanh Toán, Kho Voucher, Chọn Gói ViettelPost & VietQR PayOS | `/checkout`, `/checkout/payos` | `GET /me/addresses`, `POST /orders/preview-shipping`, `GET /vouchers/available`, `POST /vouchers/preview`, `POST /orders/checkout`, `GET /orders/:id` | ✅ Done (Đợt 2 + Đợt 4) |
| 8 | Danh Sách Đơn Mua & Trung Tâm Chi Tiết Vòng Đời Đơn Hàng | `/orders`, `/orders/:id` | `GET /orders`, `GET /orders/:id`, `GET /orders/:id/tracking`, `PATCH /orders/:id/cancel`, `PATCH /orders/:id/complete`, `GET /orders/:id/invoice` (PDF A4), `POST /reviews`, `POST /orders/:id/return-requests`, `POST /return-requests/:id/cancel`, `PATCH /return-requests/:id/ship`, `POST /return-requests/:id/escalate` | ✅ Done (Đợt 3 + Đợt 4) |
| 9 | Trợ Lý AI Tư Vấn Nông Sản | `/assistant` | `POST /chatbot/sessions`, `POST /chatbot/sessions/:id/messages` | ✅ Done (Đợt 3) |
| 10 | Tài Khoản, Hồ Sơ, Sổ Địa Chỉ & Cảnh Báo Thông Báo (`BATCH_RECALLED`) | `/account`, `/profile/edit`, `/addresses`, `/notifications` | `GET/PATCH /me`, `/me/addresses/*`, `/me/notifications/*`, `GET /notifications/stream` (SSE), `/media/*` | ✅ Done (Đợt 3 + Đợt 4) |
| 11 | Gian Hàng Công Khai OCOP (`Public Shop Storefront`) | `/shops/:id` | `GET /shops/:id`, `GET /shops/:id/products`, `POST/DELETE /me/following-shops/:shopId` | ✅ Done (Đợt 4) |
| 12 | Danh Sách Sản Phẩm Yêu Thích & Gian Hàng Theo Dõi | `/favorites` | `GET /me/wishlist`, `POST /me/wishlist/check`, `POST/DELETE /me/wishlist/:productId`, `GET /me/following-shops`, `POST /me/following-shops/check`, `POST/DELETE /me/following-shops/:shopId` | ✅ Done (Đợt 4) |
| 13 | Gợi Ý Thông Minh (`pgvector`), Lịch Sử AI & Đánh Giá Của Tôi | `/`, `/products/:id`, `/assistant`, `/reviews` | `GET /recommendations/for-you`, `/recommendations/products/:id/similar`, `/recommendations/products/:id/bought-together`, `GET/DELETE /chatbot/sessions*`, `GET /me/reviews/pending`, `GET /me/reviews`, `PATCH /reviews/:id` | ✅ Done (Đợt 7) |
| 14 | Nhắn Tin Trực Tiếp Buyer ↔ Seller (Chat 1-1) | `/chats`, `/chats/:id` | `POST/GET /conversations`, `GET /conversations/unread-count`, `GET/POST /conversations/:id/messages` (polling `?after=`), `PATCH /conversations/:id/read`, `MediaPurpose.CHAT` | ✅ Done (Đợt 8) |
| 15 | Bản Đồ Nông Sản OCOP Việt Nam 34 Tỉnh/Thành Tương Tác | `/ocop-map` | `GET /ocop-map/summary`, `GET /products?provinceCode=...` | ✅ Done (Đợt 9) |
| 16 | Đăng Ký Gian Hàng OCOP (`Seller Onboarding`), Kho Voucher Độc Lập, QR Gallery/Lịch Sử & Chia Sẻ | `/seller/onboarding`, `/vouchers`, `/scan` | `GET /seller/status`, `POST /seller/register`, `PUT /seller/application`, `GET /vouchers/available`, `MediaPurpose.BUSINESS_LICENSE` | ✅ Done (Đợt 10 — Nhóm 1) |

---

## 3. Lịch Sử Đồng Bộ Contract Với Backend (`ocop-trust`)

- **Đăng nhập (`POST /auth/login`):** Chuyển payload từ `email` sang `login` (hỗ trợ đồng thời tên đăng nhập, email hoặc SĐT) và bỏ ràng buộc bắt buộc `@` trên `LoginScreen`.
- **Khiếu nại / Trả hàng hoàn tiền (`POST /orders/:orderId/return-requests`):** Đồng bộ đủ 6 giá trị `ReturnReason` (`DAMAGED_PRODUCT`, `WRONG_PRODUCT`, `EXPIRED_OR_POOR_QUALITY`, `MISSING_ITEMS`, `COUNTERFEIT_OCOP`, `OTHER`), bổ sung trường bắt buộc `requestedAmount` (tối thiểu `1000` VND) và bắt buộc `description`.
- **Yêu thích & Theo dõi gian hàng (`GET /me/wishlist`, `GET /me/following-shops`):** Giảm `limit` tối đa từ `100` xuống `50` khớp `@Max(50)` của `SocialPaginationQueryDto`.
- **Trợ lý AI Chatbot (`POST /chatbot/sessions` & `/messages`):** Lưu `guestToken` khi tạo phiên ở chế độ khách và gửi kèm header `X-Chatbot-Guest-Token`.
- **Cập nhật hồ sơ (`PATCH /me`):** Bỏ qua trường `phone` khi để trống để không kích hoạt lỗi `@IsVietnamPhone()`.

---

## 4. Nâng Cấp UI/UX Organic Commerce (Đợt 5)

- **Design System & Màu sắc (`AppColors`, `AppTheme`):** Chuyển sang nền trắng ngà dịu (`#F6FAF7`), xanh rừng trầm (`#1B5E3F`), giá tiền đỏ trầm (`#C81E1E`) tách biệt hoàn toàn với màu brand, nút CTA mua hàng vàng đồng (`#F5C84C`). Nhúng trực tiếp bộ font **`Be Vietnam Pro`** (5 độ đậm 400–800 trong `assets/fonts/`) thay cho `GoogleFonts.inter().fontFamily`, khắc phục triệt để lỗi tô đậm giả (fake bold) dấu tiếng Việt.
- **Floating Pill Bottom Navigation (`AppShell`):** Thanh điều hướng nổi bo tròn hiện đại kèm nút Quét QR tròn tách biệt bên phải.
- **Thẻ Sản Phẩm (`ProductCard`) & Trang Chủ (`HomeScreen`):** Ảnh 1:1 gọn gàng, loại bỏ khoảng trắng chết (`mainAxisExtent: 262`), badge `OCOP X★` nhỏ gọn, nút giỏ hàng tròn mờ trên ảnh, header gradient pastel kèm lời chào theo khung giờ.
- **Chi Tiết Sản Phẩm (`ProductDetailScreen`) & Giỏ Hàng (`CartScreen`):** Dải 4 cam kết OCOP Việt Nam, giá đỏ đậm nổi bật, nút CTA vàng đồng ấm (`Thêm vào giỏ` / `Thanh toán`).
- **Địa Chỉ Giao Hàng Chuẩn Địa Giới 2 Cấp (`LocationApi` + `AddressFormSheet`):** Loại bỏ `AlertDialog` gõ tay chật chội tại Thanh toán và Sổ địa chỉ; thay bằng BottomSheet rộng toàn chiều ngang với chọn tìm kiếm `Tỉnh / Thành phố` → `Phường / Xã` đấu nối trực tiếp `GET /locations/provinces` và `GET /locations/wards`.

---

## 5. Bảo Mật Tài Khoản & Chọn Món Thanh Toán / Mua Ngay (Đợt 6)

- **Quên mật khẩu OTP 6 số (`ForgotPasswordScreen`, `/forgot-password`):** Luồng 2 bước gửi OTP (`POST /auth/forgot-password`, đếm ngược 60s gửi lại mã) và đặt lại mật khẩu mới (`POST /auth/reset-password`), gắn link **"Quên mật khẩu?"** trực tiếp trên `LoginScreen`.
- **Bảo mật & Đổi mật khẩu (`ChangePasswordScreen`, `/security/password`):** Đấu nối `PATCH /auth/change-password` từ `AccountScreen`, tự động xóa token cục bộ và đưa về màn hình đăng nhập sau khi Backend thu hồi toàn bộ phiên cũ.
- **Tự điền và nhãn mật khẩu:** Đăng nhập, Đăng ký, Quên mật khẩu và Đổi mật khẩu cung cấp gợi ý tự điền theo từng trường, gồm mã OTP ở bước đặt lại mật khẩu. Các nút **Hiện/Ẩn mật khẩu** có nhãn tiếng Việt theo trạng thái và phân biệt mật khẩu hiện tại, mật khẩu mới và mật khẩu xác nhận. Ứng dụng chỉ đề nghị hệ điều hành lưu tự điền sau khi thao tác thành công.
- **Chọn món thanh toán trong Giỏ hàng (`CartScreen` + `CheckoutScreen`):** Bổ sung checkbox chọn từng sản phẩm, từng gian hàng và **"Tất cả"**, tính tạm tính theo tập món đã chọn và truyền `cartItemIds` sang `POST /orders/preview-shipping` & `POST /orders/checkout`.
- **Luồng "Mua ngay" (`ProductDetailScreen`):** Bổ sung nút **"Mua ngay"** song song với **"Thêm giỏ"**; tự động thêm biến thể đã chọn vào giỏ và điều hướng thẳng `/checkout` với đúng `cartItemIds` của món vừa chọn mà không ảnh hưởng các món khác trong giỏ.

---

## 6. AI Gợi Ý `pgvector`, Nhắn Tin Buyer ↔ Seller & Bản Đồ OCOP 34 Tỉnh/Thành (Đợt 7 – Đợt 9)

- **Đợt 7 — Gợi ý thông minh, Lịch sử AI & Đánh giá:**
  - Kệ gợi ý dùng lại `ProductRecommendationShelf` trên `HomeScreen` (*Gợi ý dành riêng cho bạn*) và `ProductDetailScreen` (*Thường được mua cùng nhau*, *Sản phẩm OCOP tương tự*) kèm badge minh bạch chiến lược `pgvector`/co-purchase.
  - Bổ sung BottomSheet lịch sử phiên chat trên `AssistantScreen` (`GET /chatbot/sessions`, `GET /chatbot/sessions/:id/messages`, `DELETE /chatbot/sessions/:id`).
  - Tạo trung tâm đánh giá `MyReviewsScreen` (`/reviews`) gồm 2 tab **Chờ đánh giá** & **Đã đánh giá**, hỗ trợ tạo đánh giá kèm ảnh Presigned URL và chỉnh sửa đánh giá trong hạn 30 ngày (`PATCH /reviews/:id`).
  - **Trình đọc màn hình:** Bộ chọn quy cách đọc tên, tồn kho và trạng thái chọn. Quy cách hết hàng không có thao tác chọn. Bộ chọn sao dùng chung ở các biểu mẫu tạo và sửa đánh giá đọc nhãn **1 sao** đến **5 sao**, với đúng một mức được đánh dấu là đang chọn.
- **Đợt 8 — Nhắn tin trực tiếp Buyer ↔ Seller (`/chats`, `/chats/:id`):**
  - Đấu nối trọn bộ 6 API `/conversations/*` với REST polling `?after=<ISO>` mỗi 5 giây, đếm tin chưa đọc, tải ảnh `MediaPurpose.CHAT`, gửi & nhấn mở thẻ ngữ cảnh Sản phẩm / Đơn hàng ngay trong bong bóng chat.
  - Gắn nút **"Nhắn tin"** từ `ProductDetailScreen`, `ShopStorefrontScreen`, `OrderDetailScreen` và hộp thư có badge chưa đọc tại `AccountScreen`.
- **Đợt 9 — Bản đồ Nông sản OCOP 34 Tỉnh/Thành (`/ocop-map`):**
  - Chuyển bộ đường biên GIS chính thức 34 tỉnh/TP + Quần đảo Hoàng Sa (Đà Nẵng) & Trường Sa (Khánh Hòa) sang thuần Flutter `CustomPainter` + `InteractiveViewer` (0 dependency bản đồ ngoài, hỗ trợ phóng to/kéo và hit-test chạm chính xác từng tỉnh).
  - Lọc theo 3 miền và hạng sao (3★–5★), chạm tỉnh mở BottomSheet xem thống kê sao, gian hàng tiêu biểu, đặc sản thực tế và nút chuyển thẳng sang `CatalogScreen` lọc sẵn `provinceCode`; gắn banner khám phá trên `HomeScreen`.

## 7. Tinh chỉnh giao diện mua sắm trên thiết bị Android

- **Trang chủ:** Thu gọn banner và dùng ảnh từ sản phẩm nổi bật. Đưa một hàng sản phẩm lên ngay sau banner, giữ bộ lọc sao khi mở danh mục và đưa bản đồ xuống dưới phần khám phá. Bỏ các thẻ ưu đãi cố định. Các voucher thực tế tiếp tục được chọn trong luồng thanh toán.
- **Tương phản và vùng chạm ở Trang chủ, Giỏ hàng:** Nhãn **Đặt trước** ở Trang chủ và chữ trên nút **Mua** khi chưa chọn món dùng màu chữ hiện có với độ tương phản cao hơn. Nút Trợ lý AI, Thông báo, bộ lọc sao, các ô chọn trong giỏ và nút tăng, giảm, xóa sản phẩm có vùng chạm tối thiểu 48 điểm ảnh logic. Cụm thao tác trong giỏ có thể xuống dòng trên màn hình hẹp.
- **Danh mục và thẻ sản phẩm:** Mở bàn phím khi vào từ ô tìm kiếm Trang chủ. Dùng nhãn tìm kiếm ngắn, hiển thị trọn giá bán và cho giá gốc xuống dòng khi cần. Dùng chung kích thước thẻ theo cỡ chữ, giảm bóng và mở rộng vùng chạm thêm nhanh.
- **Thanh điều hướng và chi tiết:** Hiển thị nhãn cho cả năm mục, đặt Quét QR ở giữa và giảm viền, bóng trang trí. Đưa cụm tên, giá và quy cách lên ngay dưới ảnh, đặt dải cam kết bên dưới và làm rõ số lượng còn hàng.
- **Chi tiết sản phẩm:** Đặt bộ ảnh trong khung bo góc cùng lề ngang với các thẻ thông tin. Giữ thanh quay lại, yêu thích và giỏ hàng khi cuộn. Hiển thị tối đa bốn dòng cho mô tả và câu chuyện nguồn gốc, kèm nút **Đọc thêm / Thu gọn** khi nội dung vượt giới hạn.
- **Thanh toán:** Đọc trường `estimatedTime` từ báo giá vận chuyển và hiện thời gian giao dự kiến dưới tên từng gói, kể cả khi gian hàng chỉ có một gói. Chỉ hiển thị thời gian khi API có dữ liệu.

---

## 8. Đợt 10 (Nhóm 1 Consumer) — Seller Onboarding, Kho Voucher, QR Gallery/Lịch Sử & Chia Sẻ

- **Đăng ký gian hàng OCOP (`/seller/onboarding`):** Đấu nối `GET /seller/status`, `POST /seller/register`, `PUT /seller/application`, bổ sung `ApiClient.put` & `MediaPurpose.businessLicense` để tải ảnh giấy phép kinh doanh qua Presigned URL, chọn địa chỉ kho 2 cấp (`provincesProvider` / `wardsByProvinceProvider`), hiển thị trạng thái duyệt (`pending_review`, `approved`, `rejected`, `suspended`) và tự động điền lại dữ liệu khi bị từ chối để nộp lại.
- **Kho ưu đãi & Voucher OCOP (`/vouchers`):** Màn hình độc lập tải `GET /vouchers/available`, lọc theo nhóm (`Tất cả`, `Freeship`, `Voucher Sàn`, `Voucher Shop`), sao chép mã nhanh và chuyển thẳng sang giỏ hàng.
- **Quét QR từ ảnh thư viện & Lịch sử quét (`QrScannerScreen` + `ScanHistoryStorage`):** Chọn ảnh QR từ thư viện ảnh phân tích bằng `MobileScannerController.analyzeImage`, lưu tối đa 20 lượt quét gần nhất cục bộ trên thiết bị và tự động đồng bộ tên sản phẩm/mã lô sau khi xác thực.
- **Khi quyền camera bị từ chối:** Màn Quét QR hiển thị hướng dẫn cấp lại quyền bằng tiếng Việt theo Android hoặc iOS. Người dùng có thể chọn ảnh QR, nhập mã thủ công, xem lịch sử hoặc kiểm tra lại quyền ngay trên màn hình này.
- **Chia sẻ chứng thư & liên kết (`ShareHelper`):** BottomSheet chia sẻ liên kết công khai (sao chép link, sao chép tin nhắn đầy đủ, mở trình duyệt) gắn trực tiếp trên màn hình kết quả truy xuất sản phẩm & lô sản xuất.

---

## 9. Đợt 11 (Nhóm 2 Native Mobile) — Deep Linking, Offline Recovery, Live Notification Banner & Sinh Trắc Học

- **Deep Linking (`AndroidManifest.xml`, `Info.plist`, `DeepLinkParser`, `router.dart`):** Cấu hình Android App Links (`https://www.ocop-trust.online`, `https://ocop-trust.online`), iOS Universal Links & custom scheme `ocoptrust://`, tự động chuyển hướng `/traceability/verify/:hash` → `/traceability/:hash` và màn hình fallback an toàn cho liên kết lỗi.
- **Trạng thái mất mạng & Tự khôi phục (`NetworkStatusNotifier`, `OfflineConnectivityBanner`):** Móc trực tiếp vào `ApiClient` interceptor để phát hiện mất kết nối tức thì, hiện banner toàn ứng dụng với nút **Thử lại**, tự thăm dò khôi phục định kỳ khi offline và tự ẩn sau khi kết nối lại.
- **Thông báo nổi thời gian thực toàn ứng dụng (`UnreadNotificationCountNotifier`, `InAppNotificationBanner`):** Nâng cấp luồng SSE `GET /notifications/stream` tự động parse `NotificationModel`, tự reconnect với exponential backoff khi rớt mạng/có mạng trở lại, hiển thị floating banner toàn app (giao diện đỏ khẩn cấp cho `BATCH_RECALLED`) và chạm điều hướng thẳng tới đúng màn hình đích.
- **Bảo vệ sinh trắc học (`local_auth`, `BiometricGuardService`, `MainActivity` → `FlutterFragmentActivity`):** Bổ sung công tắc bật/tắt **Vân tay / Face ID** trên `AccountScreen` và yêu cầu xác thực sinh trắc học (khi người dùng bật) trước khi cập nhật tài khoản ngân hàng hoàn tiền (`EditProfileScreen`) hoặc đổi mật khẩu (`ChangePasswordScreen`).

## 10. Hoàn thiện trạng thái PayOS và theo dõi trả hàng, hoàn tiền

- **Báo giá vận chuyển tại Thanh toán:** Đổi địa chỉ sẽ xóa phí và lựa chọn vận chuyển cũ. Màn hình bỏ qua phản hồi của yêu cầu đã bị thay thế và chỉ mở nút đặt hàng khi có báo giá hợp lệ cho địa chỉ hiện tại, đủ các nhóm giao hàng. Khi báo giá lỗi hoặc thiếu nhóm giao hàng, người mua có thể chọn **Thử lại**.
- **Mục tiêu nghiệp vụ:** Giúp người mua biết khi nào có thể tiếp tục thanh toán và theo dõi các yêu cầu hậu mãi từ Tài khoản.
- **Database/Entity:** Dùng dữ liệu đơn hàng và yêu cầu trả hàng hiện có.
- **API (người mua):** `GET /orders/:id` cho trạng thái PayOS. `GET /me/return-requests` cho danh sách phân trang và `GET /me/return-requests/:id` cho chi tiết.
- **PayOS:** Kiểm tra trạng thái các đơn trong phiên ngay khi mở màn hình và khi ứng dụng trở về tiền cảnh. Dừng truy vấn định kỳ khi đã thanh toán, hết hạn, bị hủy, thất bại hoặc chuyển sang xử lý hoàn tiền.
- **Tài khoản:** Mục **Trả hàng và hoàn tiền** mở `/return-requests`, từ đó người mua xem hồ sơ tại `/return-requests/:id` và mở đơn tương ứng để thao tác.
- **Phân trang Đơn mua, Thông báo và Danh sách hội thoại:** Nút **Tải thêm** nối trang kế tiếp theo bộ lọc hiện tại và ẩn khi hết kết quả. Nếu trang sau lỗi, danh sách giữ dữ liệu đã tải và cho phép **Thử lại** đúng trang đó. Làm mới bắt đầu lại từ trang đầu. Thông tin phân trang dùng các trường do Backend trả về.
- **Thử lại khi tải một phần màn hình:** Danh mục giữ sản phẩm đã tải và cho thử lại đúng trang kế tiếp bị lỗi. Chi tiết đơn mua chỉ tải lại hành trình vận đơn của đơn đang xem. Bảng đặc sản trên Bản đồ OCOP chỉ tải lại danh sách của tỉnh và hạng sao đã chọn.
- **Tương phản chữ phụ ở Đơn mua, Thông báo và Kho voucher:** Mã và ngày tạo đơn, thời điểm thông báo, lượt voucher còn lại và hạn dùng sử dụng màu chữ phụ hiện có của Design System. Các nhãn đạt tỷ lệ tương phản tối thiểu 4,5:1 trên nền thẻ, kể cả thông báo chưa đọc và cảnh báo thu hồi.

## 11. Hoàn thiện liên kết mua hàng, hậu mãi và tem QR trên Android

- **Mục tiêu nghiệp vụ:** Từ đơn mua, người mua có thể tiếp tục PayOS, gửi và theo dõi yêu cầu hậu mãi. Tem QR mở đúng màn hình sản phẩm hoặc lô từ camera Android.
- **Database/Entity:** Dùng dữ liệu đơn, hạn PayOS và yêu cầu trả hàng hiện có.
- **API:** Người mua dùng `POST /orders/checkout`, `GET /orders/:id`, `POST /orders/:id/return-requests` và `GET /me/return-requests/:id`. API xác thực sản phẩm và lô giữ phạm vi công khai.
- **PayOS:** Chặn gửi checkout trùng, hiển thị hạn lấy từ đơn, ghép yêu cầu kiểm tra thủ công vào lượt kiểm tra đang chạy, và kiểm tra lại sau khi trở về ứng dụng.
- **Hậu mãi:** Danh sách và chi tiết đơn dùng cùng biểu mẫu với thông tin ngân hàng và ảnh bằng chứng. Sau khi gửi, ứng dụng mở đúng hồ sơ vừa tạo. Đơn đã giao vẫn trong 48 giờ có thể gửi lại sau khi rút yêu cầu.
- **QR:** App Links dùng tên miền chính `www.ocop-trust.online`. Liên kết truy xuất hợp lệ được chuẩn hóa và liên kết sai định dạng chuyển đến máy quét trong ứng dụng. Xác minh tự động còn cần website phục vụ tệp Digital Asset Links của chứng thư ký bản phát hành.

## 12. Điều hướng Back bằng cử chỉ hệ thống

- **Mục tiêu nghiệp vụ:** Quay lại màn hình trước khi người dùng vuốt từ mép trên Android. Nếu mở từ liên kết ngoài, Back từ màn đích đưa người dùng về Trang chủ trong ứng dụng. Back ở tab gốc khác cũng về Trang chủ.
- **Điều hướng:** Các màn toàn trang hiển thị trên navigator gốc và có Trang chủ làm màn nền khi vào trực tiếp. Các màn được mở bằng thao tác trong ứng dụng vẫn giữ màn gọi trên ngăn xếp.
- **PayOS:** Sau khi tạo đơn, màn PayOS thay màn checkout và giữ màn đã mở checkout. Người mua có thể quay lại mà không mở lại biểu mẫu đã gửi.
- **Database và API:** Không có thay đổi.

## 13. Sửa thanh tiến trình và thông báo chi tiết đơn hàng

- **Thanh tiến trình:** Căn ngang sáu mốc và đường nối theo mép trên, kể cả khi nhãn xuống dòng trên màn hình hẹp.
- **Thông báo:** Việt hóa lý do PayOS quá hạn trên các đơn đã hủy, giữ nội dung lý do do người dùng hoặc gian hàng nhập. Màn chi tiết hiển thị lỗi tiếng Việt theo mã lỗi hoặc thao tác tương ứng.
- **Vận chuyển:** Ẩn thẻ hành trình với đơn đã hủy chưa có mã vận đơn. Với đơn đã có vận đơn, người mua vẫn xem được lịch sử giao hàng.

## 14. Kênh Người bán trên mobile

- **Điểm vào:** Tài khoản → Kênh Người bán hoặc hồ sơ đăng ký đã duyệt. Các tuyến `/seller`, `/seller/products/new`, `/seller/products/:id`, `/seller/products/:id/edit` và `/seller/orders/:id` kiểm tra hồ sơ đã duyệt và gian hàng đang hoạt động qua `GET /seller/status`.
- **Sản phẩm:** Xem và lọc danh sách phân trang, tạo bản nháp, cập nhật nội dung và quy cách, tải ảnh sản phẩm và ảnh chứng nhận OCOP, rồi gửi xét duyệt. API `GET/POST /seller/products`, `GET/PATCH /seller/products/:id`, `POST /seller/products/:id/submit` và quy trình tải tệp hiện có với mục đích `PRODUCT` hoặc `OCOP_CERTIFICATE`. Chỉ bản nháp và sản phẩm bị từ chối có thể chỉnh sửa theo quy tắc backend.
- **Đơn bán:** Xem và lọc đơn phân trang, mở chi tiết đơn và hành trình vận chuyển, xác nhận, đóng gói tạo vận đơn, tùy chọn gắn lô sản xuất, hoặc hủy kèm lý do. Dùng `GET /seller/orders`, `GET /seller/orders/:id`, `PATCH /seller/orders/:id/status`, `GET /seller/products/:productId/batches` và `GET /orders/:id/tracking`. Với ViettelPost, trạng thái đang giao và đã giao do hãng vận chuyển cập nhật. Đơn PayOS cần thanh toán trước khi xác nhận hoặc đóng gói.
- **Dữ liệu:** Dùng hợp đồng API và cơ sở dữ liệu hiện có.

## 15. Cách gọi người bán và loại hình đăng ký

- Giao diện dùng **gian hàng** hoặc **người bán** khi đề cập chung, bao gồm Trang chủ, sản phẩm, đơn mua, tin nhắn, đánh giá, bản đồ và truy xuất.
- Biểu mẫu đăng ký mới yêu cầu chọn loại hình trước khi nộp. Hồ sơ đã lưu vẫn điền lại loại hình hợp lệ. **Hợp tác xã** tiếp tục là một lựa chọn với giá trị API `cooperative`.

## 2026-12-22 — Sản Phẩm Đặt Hàng Trước (Pre-Order Products — Mobile)

- **Models & API:** Mở rộng `ProductModel`, `CatalogProductQuery` (`isPreOrder`), `CartItemModel`, `ShopShippingPreviewModel` (`groupKey`, `effectiveGroupKey`, `isPreOrder`, `preOrderLeadDays`, `expectedShipDate`), `OrderModel`, và `OrderItemModel`.
- **Seller Channel:** Bổ sung công tắc bật/tắt **Hàng đặt trước (Pre-order)** và ô nhập số ngày chuẩn bị `2–30` ngày trên `SellerProductEditor`, hiển thị nhãn đặt trước trên `SellerProductScreen` và `SellerOrderScreen`.
- **Consumer Flow:** Hiển thị badge đặt trước trên `ProductCard`, `ProductDetailScreen`, `CartScreen`, bổ sung bộ lọc nhanh **Đặt trước / Có sẵn** trên `CatalogScreen`, hiển thị tách nhóm vận chuyển theo `effectiveGroupKey` & ngày dự kiến gửi trên `CheckoutScreen`, và hiển thị badge/banner đặt trước trên `OrdersScreen` & `OrderDetailScreen`.
- **Kiểm thử:** `flutter analyze` đạt `0 errors / 0 warnings`; `flutter test` đạt **59/59 tests PASS** (bao gồm `test/preorder_feature_test.dart`).

## Tổng quan vận hành Kênh người bán

- **Điều hướng:** Các màn thêm, xem và chỉnh sửa sản phẩm cùng màn chi tiết đơn bán mở trên navigator gốc. Khi quay lại, người bán trở về đúng màn hình đã mở tác vụ.
- **Giao diện:** Kênh người bán mở ở mục **Tổng quan** với tên gian hàng, nút thêm và quản lý sản phẩm, ba nhóm đơn cần xử lý và tối đa ba đơn gần đây. Thanh điều hướng chuyển giữa **Tổng quan**, **Sản phẩm** và **Đơn bán**.
- **Quản lý đơn:** Các nhóm **Chờ xác nhận**, **Chờ đóng gói** và **Chờ lấy hàng** lấy số lượng theo phân trang của `GET /seller/orders` và mở danh sách đã lọc theo `PENDING`, `CONFIRMED` và `PROCESSING`. Mục đơn gần đây mở trực tiếp chi tiết để xử lý theo quyền và trạng thái đơn. Kéo xuống để làm mới dữ liệu tổng quan.

## Vận hành gian hàng trên mobile

- **Tổng quan:** Hiển thị đơn và doanh thu gộp trong 7 ngày, điểm đánh giá và tỷ lệ giao thành công qua `GET /seller/analytics/overview`. Có lối tắt tới thông báo, tin nhắn, sản phẩm, đơn bán và các công việc chờ xử lý.
- **Cảnh báo sản phẩm:** `GET /seller/inventory-alerts` cung cấp cảnh báo quy cách tồn thấp, hết hàng và lô sắp hết hoặc đã hết hạn. Người bán có thể mở chi tiết sản phẩm tương ứng.
- **Đánh giá và hậu mãi:** Người bán lọc đánh giá chưa trả lời, gửi phản hồi qua `PATCH /seller/reviews/:id/reply`, xem yêu cầu trả hàng cùng bằng chứng, phản hồi hoặc xác nhận đã nhận hàng qua `PATCH /seller/return-requests/:id/respond` và `PATCH /seller/return-requests/:id/confirm-received`.
- **Hồ sơ và đối soát:** Thay đổi tên, giới thiệu, ảnh đại diện và ảnh bìa bằng `GET/PATCH /seller/my-shop` và tải tệp `SHOP_ASSET`. Xem lịch sử đối soát, chi tiết phí, tiền thực nhận và đơn trong kỳ qua `GET /seller/payouts` và `GET /seller/payouts/:id`.

- **Bố cục vận hành:** Tổng quan ưu tiên hàng đợi xử lý và đơn gần đây. Tab Gian hàng tập trung thống kê, hồ sơ, đối soát và cảnh báo kho. Danh sách và chi tiết đơn bán dùng ảnh từ sản phẩm tương ứng, có biểu tượng thay thế khi ảnh không khả dụng.
- **Phân cấp chữ:** Danh sách đơn và sản phẩm dùng tên cỡ 15 vừa, thông tin phụ cỡ 13 thường, số tiền cỡ 16 bán đậm. Có bộ lọc trạng thái dạng thẻ ngang, ảnh bìa và ảnh đại diện trong màn hồ sơ.
- **Thiết kế lại giao diện Kênh Người bán (22/12/2026):** Áp dụng phong cách thoáng, ít chữ và hiện đại theo chuẩn OCOP-Trust (xanh rừng `#1B5E3F`/`#0E3523`, nền mint dịu `#E3F3EA`, viền mảnh `#E4EBE6`):
  - **Thanh điều hướng nổi:** Pill bar bo tròn kèm nút tròn chuyển về tài khoản mua hàng.
  - **Tổng quan:** Header nhận diện gian hàng, dải KPI 3 cột nền mint (`Đơn 7 ngày` · `Doanh thu` · `Đánh giá`), 3 thẻ hàng đợi đơn trực quan, cặp thẻ gọn `Trả hàng` / `Đánh giá`, banner cảnh báo kho màu hổ phách và danh sách đơn gần đây.
  - **Sản phẩm:** Bộ lọc pill cuộn ngang, nút chuyển chế độ Danh sách / Lưới, banner cảnh báo sản phẩm cần chú ý, thẻ sản phẩm có ảnh bo góc kèm huy hiệu sao OCOP, giá đỏ nổi bật, trạng thái tồn kho và nút hành động nhanh, kèm FAB nổi `+ Thêm sản phẩm`.
  - **Đơn hàng:** Bộ lọc trạng thái pill, thẻ đơn phân màu ngữ nghĩa theo trạng thái và màn hình trống tối giản với biểu tượng tròn viền vàng.
  - **Gian hàng:** Ảnh bìa hero toàn màn hình có lớp phủ gradient tối, avatar tròn chồng viền trắng có nút máy ảnh, nhãn `ĐANG HOẠT ĐỘNG`, dải KPI 3 cột và nhóm menu `Thông tin & quản lý` trong một thẻ trắng duy nhất chia dòng mảnh.

## Phân trang gian hàng, mục đã lưu và lịch sử chat

- **Hai nút P2 còn lại:** Nút xóa ảnh chờ gửi trong phòng chat có nhãn “Xóa ảnh đính kèm” và vùng chạm 48×48, giữ biểu tượng hiện có. Nút quay lại trên chứng thư nguồn gốc sản phẩm có nhãn “Quay lại”. Kiểm thử riêng trong `test/remaining_p2_controls_test.dart` xác nhận chạm mép vùng nút xóa ảnh và quay lại màn gọi.

- **Rà soát UI bổ sung:** Sửa tiêu đề Trợ lý AI tràn ở màn hình hẹp bằng bố cục co giãn, giới hạn dòng và chiều cao thanh tiêu đề theo cỡ chữ. Thêm nhãn đóng lịch sử tư vấn. Ngày hội thoại, thời gian tin nhắn nhận, ngày tham gia gian hàng và thông tin lịch sử QR dùng màu `textSecondary` hiện có để tăng tương phản. Kiểm thử màn hình rộng 320 điểm ảnh với chữ 150%, thao tác tạo cuộc trò chuyện mới và độ tương phản thời gian tin nhắn nhận tối thiểu 4,5:1.

- **Nhãn thao tác bổ sung:** Phòng nhắn tin có nhãn tiếng Việt cho nút gửi tin và bỏ nội dung đính kèm; nút bỏ đính kèm giữ vùng chạm tiêu chuẩn. Gian hàng công khai có nhãn cho nút xóa từ khóa. Kiểm thử xác nhận bỏ nội dung đính kèm và xóa từ khóa vẫn giữ bộ lọc sao.

- **Gian hàng công khai:** Tải thêm sản phẩm theo trang, giữ nguyên từ khóa tìm kiếm và bộ lọc sao OCOP khi tải hoặc thử lại; gộp trang theo ID để loại mục trùng.
- **Yêu thích và Theo dõi:** Tải thêm sản phẩm đã yêu thích và gian hàng đã theo dõi bằng metadata phân trang, đồng thời giữ các thao tác gỡ mục áp dụng cho mọi trang đã tải.
- **Phòng nhắn tin:** Tải các tin nhắn cũ hơn, thử lại đúng trang khi lỗi, loại tin trùng và giữ vị trí đang đọc bằng điểm neo danh sách. Poll tin mới không kéo người dùng khỏi lịch sử.
- **Kiểm thử:** `test/shop_chat_history_pagination_test.dart` bao phủ bộ lọc và thử lại sản phẩm, tải/gỡ mục đã lưu ở trang sau, và giữ vị trí đọc khi tải lịch sử chat.

## Điều chỉnh biểu mẫu sản phẩm và hồ sơ gian hàng

- **Thêm/chỉnh sửa sản phẩm:** Danh sách chọn danh mục và hạng OCOP dùng kiểu chữ nội dung thường. Bộ đếm ký tự của tên, thông tin chứng nhận, tỉnh/thành và quy cách nằm bên trong ô nhập, cập nhật theo ký tự hiển thị; giữ giới hạn nhập hiện tại.
- **Hồ sơ gian hàng:** Ảnh bìa có khung 16:9 và nút đổi ảnh bên dưới để không che ảnh. Logo có khung tròn 80 px, nền và viền rõ ràng, dùng chế độ vừa khung và nút “Đổi logo” riêng. Bộ đếm tên gian hàng nằm trong ô nhập.
- **Kiểm thử:** `test/seller_form_presentation_test.dart` đạt 2/2, kiểm tra độ đậm danh mục, bộ đếm bên trong ô và cập nhật với emoji, bố cục ảnh bìa trên màn rộng 320 px. Giữ nguyên Design System và API.

## Rà soát UI/UX Kênh Người bán (23/12/2026)

- **Design Tokens (`AppColors`):** Bổ sung `AppColors.headerMintTop` (`#E7F4EC`) và `AppColors.statusWarningTint` (`#FFF4E8`), thay thế các mã màu hardcode lặp lại trên `seller_channel_screen.dart` và `seller_dashboard_cards.dart`.
- **Tương phản WCAG AA:** Đổi chữ/biểu tượng cảnh báo trên nền kem/vàng sang `AppColors.brandGoldDark` (tỷ lệ 5,15:1), lỗi trên nền đỏ nhạt sang `AppColors.priceRed`, và nhãn phụ ở menu `Gian hàng` cùng placeholder chọn địa giới ở `seller_onboarding_screen.dart` sang `AppColors.textSecondary` (6,31:1).
- **Trợ năng & vùng chạm:** Bổ sung `Semantics` và thay `GestureDetector` rời rạc bằng `InkWell` cho thanh nhận diện gian hàng (Tổng quan), avatar gian hàng (tab Gian hàng) và mục điều hướng nổi; mở rộng vùng chạm tối thiểu 48×48 cho `_CircleHeaderButton`.
- **Phản hồi & cỡ chữ:** Thêm `HapticFeedback.selectionClick()` khi chuyển tab Kênh Người bán và nâng các nhãn nhỏ dưới 11–12 px lên tối thiểu 11–12 px để dễ đọc khi tăng cỡ chữ hệ thống.

## Tinh chỉnh thẻ sản phẩm, thẻ chat và hồ sơ gian hàng (23/12/2026)

- **Thẻ sản phẩm (`ProductCard`):** Đổi `mainAxisAlignment` từ `spaceBetween` sang `start` để loại bỏ khoảng trống chết giữa tên sản phẩm và giá.
- **Thẻ sản phẩm trong chat (`_ChatProductContextCard`):** Bổ sung ảnh thu nhỏ 60×60 và giá VND (đọc trực tiếp từ `ChatContextProductModel` nếu API có trả về hoặc tự lấy qua `productDetailProvider(productId)` đã cache trong Riverpod) kèm hiệu ứng chạm mở trang chi tiết.
- **Hồ sơ gian hàng (`SellerShopEditorScreen`):** Tăng chiều cao khung ảnh bìa từ tỷ lệ `16/9` lên `16/10`; làm nổi bật khung logo 84×84 bằng nền tint, viền và đổ bóng nhẹ, đồng thời nhấn mạnh nút `Đổi ảnh bìa` và `Đổi logo` bằng nền mint dịu (`AppColors.brandPrimarySoft`).
