<div align="right">
  <a href="ACCESSIBILITY.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="ACCESSIBILITY.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="ACCESSIBILITY.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Trợ năng — Hoàng Đức Dot

## Mục tiêu

Ai cũng cài được: không dùng được giao diện đồ hoạ thì vẫn cài được bằng chữ hoặc bằng tệp cấu hình. Dự án
**chưa** được kiểm định trợ năng độc lập và không tuyên bố đạt chuẩn nào.

Tài liệu này nói về **bộ cài**. Trợ năng của shell sau khi cài (chữ lớn, tương phản cao, giảm chuyển động,
Orca, kính lúp…): [hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell/blob/main/ACCESSIBILITY.md).

## Đang hỗ trợ

- **Giao diện chữ** (`install.sh --tui`): gõ số để bật / tắt từng phần, trả lời từng tuỳ chọn bằng bàn phím, không cần chuột.
- **Cài không hỏi** (`install.sh --config <tệp>` hoặc `--all`): chuẩn bị lựa chọn trước trong một tệp văn bản.
- **Xem trước** (`--dry-run`, `--plan`): in ra dạng chữ những gì sẽ đổi, không đổi gì.
- **Nhật ký dạng chữ** ở `~/.local/state/hoangducdt-dot/logs/`, đọc lại được bằng công cụ bạn quen dùng.
- **Ba ngôn ngữ**: tiếng Việt, tiếng Anh, tiếng Trung (`--lang vi|en|zh`).

## Môi trường

CachyOS mới cài, chạy từ TTY; cũng chạy được trong terminal của phiên đang dùng. Các lệnh trên chạy được qua
SSH, nên có thể cài từ một máy khác đã có sẵn công cụ trợ năng của bạn (**chưa kiểm chứng** với trình đọc màn hình).

## Hạn chế đã biết

- Giao diện đồ hoạ của bộ cài cần chuột: các nút chưa bấm được bằng bàn phím và chưa khai báo tên, vai trò cho trình đọc màn hình. Hãy dùng `--tui`.
- Giao diện đồ hoạ chưa có tuỳ chọn chữ lớn, tương phản cao hay giảm chuyển động.
- Bộ cài không cài sẵn trình đọc màn hình hay chữ nổi cho TTY. Orca cài được từ Cài đặt của shell sau khi đăng nhập.
- Màn hình đăng nhập chưa được kiểm với công cụ trợ năng.

## Báo rào cản

Gặp chỗ không dùng được: mở [issue trợ năng](https://github.com/hoangducdt/hoangducdt-dot/issues/new?template=accessibility.yml).
Nên có: việc bạn muốn làm, chỗ bị chặn, công cụ trợ năng đang dùng (tên, phiên bản). Viết bằng tiếng Việt,
tiếng Anh hoặc tiếng Trung đều được; không cần nói về tình trạng sức khoẻ của bạn.

Người bảo trì xem các báo cáo này; dự án do tình nguyện làm nên không hứa thời hạn sửa.

## Khi đóng góp

- Tuỳ chọn mới phải dùng được ở cả giao diện đồ hoạ, giao diện chữ và `--config`.
- Không truyền đạt thông tin chỉ bằng màu: kèm biểu tượng hoặc chữ.
- Đổi tính năng trợ năng thì cập nhật tài liệu này trong cùng commit.
