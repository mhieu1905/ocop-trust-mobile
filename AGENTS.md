# AGENTS.md

Ngữ cảnh, quy chuẩn kiến trúc và luật thiết kế giao diện của dự án Mobile **`ocop-trust-mobile`** (Flutter) được quy định chi tiết tại **[`CLAUDE.md`](./CLAUDE.md)** — **BẮT BUỘC ĐỌC FILE ĐÓ ĐẦU TIÊN**.

Áp dụng cho tất cả các AI Agent: Antigravity, Claude Code, Cursor, Codex, Gemini...
Không tự suy diễn quy ước, không tự bịa API hay tự ý đổi Design System; luôn tuân thủ nghiêm ngặt `CLAUDE.md` và tài liệu Backend tại `../ocop-trust/PROJECT_STATE.md`.

**Quy tắc cốt lõi:**
- **Giao tiếp với người dùng:** 100% Tiếng Việt chuẩn mực, chuyên nghiệp.
- **Trong mã nguồn (Source Code):** 100% TIẾNG ANH (ENGLISH ONLY) cho toàn bộ comments, Dartdoc, tên file/biến/hàm/class, models, log messages và test descriptions. *(Chỉ riêng văn bản hiển thị trực tiếp trên giao diện UI cho người dùng Việt Nam mới dùng Tiếng Việt chuẩn).*
- **Tài liệu hóa lũy tiến (Living Documentation):** BẮT BUỘC cập nhật file [`PROJECT_STATE.md`](./PROJECT_STATE.md) ngay sau khi hoàn thành bất kỳ màn hình hoặc tính năng nào.
