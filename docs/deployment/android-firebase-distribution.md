# Hướng Dẫn Thiết Lập Tự Động Đẩy APK Lên Firebase App Distribution (OTA Update)

Tài liệu này hướng dẫn cấu hình một lần duy nhất để mỗi khi `git push` lên nhánh `main` (hoặc bấm **Run workflow** trên GitHub), hệ thống tự động build `app-release.apk` có chữ ký cố định, tự tăng `versionCode` và phát hành qua **Firebase App Distribution** (ứng dụng **App Tester** trên điện thoại Android).

---

## Bước 1: Tạo khóa ký APK cố định (`upload-keystore.jks`) ngay trên Linux

Chạy lệnh sau tại một thư mục riêng ngoài dự án (ví dụ `~/ocop-keys`, **không lưu khóa vào Git**):

```bash
mkdir -p ~/ocop-keys && cd ~/ocop-keys

keytool -genkey -v \
  -keystore upload-keystore.jks \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload
```

- Nhập mật khẩu cho Keystore (ví dụ đặt mật khẩu mạnh bạn dễ nhớ, dùng chung cho cả Keystore password và Key password).
- Điền tên / tổ chức (`OCOP-Trust`) rồi gõ `yes` để xác nhận.
- Xuất chuỗi **Base64** (trên 1 dòng duy nhất) để lát nữa dán vào GitHub Secret:

```bash
base64 -w 0 ~/ocop-keys/upload-keystore.jks > ~/ocop-keys/keystore.b64
cat ~/ocop-keys/keystore.b64
echo ""
```

---

## Bước 2: Tạo ứng dụng Android trên Firebase & Nhóm Tester

1. Truy cập [Firebase Console](https://console.firebase.google.com/) ➔ **Create a project** (ví dụ: `ocop-trust-mobile`, có thể tắt Google Analytics cho gọn).
2. Tại trang tổng quan Project, bấm biểu tượng **Android** để thêm ứng dụng:
   - **Android package name:** nhập chính xác `com.ocoptrust.ocop_trust_mobile` (khớp với `applicationId` trong `android/app/build.gradle.kts`).
   - Bấm **Register app** ➔ Bỏ qua các bước tải `google-services.json` và SDK (phát hành qua App Distribution không bắt buộc nhúng SDK vào code).
3. Vào **Project Settings (biểu tượng bánh răng) ➔ General ➔ Your apps**:
   - Sao chép giá trị **App ID** (có dạng `1:1234567890:android:abcdef1234567890`). Đây là `FIREBASE_ANDROID_APP_ID`.
4. Ở menu trái, mở **Release & Monitor ➔ App Distribution**:
   - Bấm **Get started**.
   - Chuyển sang tab **Testers & Groups** ➔ Bấm **Add group**:
     - Đặt tên nhóm là `Testers` (Firebase sẽ sinh alias là **`testers`** — khớp với mặc định trong workflow).
     - Thêm địa chỉ **Gmail trên điện thoại Android của bạn** (và các thành viên trong nhóm) vào group `testers`.

---

## Bước 3: Lấy khóa JSON Service Account cấp quyền cho GitHub Actions

1. Trong Firebase Console, vào **Project Settings (bánh răng) ➔ Service accounts** ➔ Bấm link mở **Google Cloud Console (All service accounts)** (hoặc vào thẳng `https://console.cloud.google.com/iam-admin/iam` chọn đúng project Firebase vừa tạo).
2. Vào **IAM & Admin ➔ Service Accounts ➔ + CREATE SERVICE ACCOUNT**:
   - **Service account name:** `github-actions-distributor` ➔ Bấm **Create and Continue**.
   - **Select a role:** tìm và chọn quyền **`Firebase App Distribution Admin`** ➔ Bấm **Continue** ➔ **Done**.
3. Bấm vào Service Account vừa tạo ➔ mở tab **Keys** ➔ **Add Key ➔ Create new key ➔ JSON ➔ Create**.
   - Trình duyệt sẽ tải về 1 file `.json`. Mở file đó bằng trình soạn thảo văn bản và copy toàn bộ nội dung JSON bên trong.

---

## Bước 4: Khai báo 6 Secrets trên GitHub Repository

Mở repo `ocop-trust-mobile` trên GitHub ➔ **Settings ➔ Secrets and variables ➔ Actions ➔ New repository secret** và thêm đủ 6 biến sau:

| Tên Secret trên GitHub | Giá trị cần điền |
| :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | Chuỗi Base64 từ file `~/ocop-keys/keystore.b64` ở Bước 1 |
| `ANDROID_KEYSTORE_PASSWORD` | Mật khẩu Keystore bạn đã đặt ở Bước 1 |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | Mật khẩu Key (trùng với mật khẩu Keystore nếu bạn bấm Enter ở Bước 1) |
| `FIREBASE_ANDROID_APP_ID` | Mã App ID dạng `1:xxxx:android:xxxx` ở Bước 2 |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Toàn bộ nội dung file `.json` Service Account tải về ở Bước 3 |

---

## Bước 5: Đẩy Code & Tải Bản Cập Nhật Trên Điện Thoại

1. Commit và đẩy code lên nhánh `main` (hoặc vào tab **Actions ➔ Android APK — Firebase App Distribution ➔ Run workflow**):
   - Lưu ý: Workflow tự bỏ qua khi commit chỉ sửa file `.md` hoặc thư mục `ios/`. Khi vừa thêm workflow lần đầu, bạn có thể bấm nút **Run workflow** trên tab Actions để kích hoạt ngay.
2. Sau khi workflow báo xanh (~3–5 phút):
   - Mở hộp thư **Gmail trên điện thoại Android**, bấm vào email mời từ **Firebase App Distribution** ➔ bấm **Accept invitation** và tải ứng dụng **App Tester**.
   - Những lần cập nhật code sau: bạn chỉ cần `git push`, điện thoại sẽ nhận thông báo có bản mới — mở **App Tester** và bấm **Update** để cập nhật đè lên app cũ ngay lập tức!
