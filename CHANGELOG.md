# Thay đổi — hoangducdt-dot

Thay đổi người dùng thấy được, mới nhất ở trên. Phiên bản = tag phát hành (gắn cùng tên ở repo shell,
`CONTRIBUTING.md` → Phát hành); `install.sh --version` cho biết bản đang dùng.

## Chưa phát hành

### Thêm

- `install.sh --resume`: chạy tiếp các phần chưa xong của lần cài gần nhất.
- `install.sh --config <tệp>`: cài không hỏi gì theo tệp (`MODULES=…` + tuỳ chọn).
- `install.sh --report`: tệp báo cáo để gửi khi báo lỗi, đã che thông tin riêng.
- `install.sh --version`.
- Snapshot snapper trước khi cài (máy btrfs).
- Kiểm máy trước khi cài: dung lượng, RAM, pin, UEFI.
- `--update` cho xem trước các thay đổi và hỏi trước khi cập nhật.
- `--doctor` và cuối lần cài: bảng kiểm SDDM, mạng, unit lỗi, fstab, tệp `.pacnew`.
- Module mới: Máy in (CUPS), Ngôn ngữ / giờ / bàn phím, Laptop: nắp máy.
- Dịch vụ hệ thống: TRIM SSD, theo dõi SMART, kiểm firmware (fwupd), chống treo khi hết RAM, zram khi
  chưa có swap — chỉ khi máy còn thiếu.
- Microcode theo CPU, firmware âm thanh Intel, công cụ khách khi chạy trong máy ảo.
- NVIDIA: dịch vụ giữ hình ảnh qua suspend / hibernate.
- Thời gian từng phần: cạnh mỗi phần (giao diện và bản chữ) và tóm tắt cuối lần cài; ảnh màn hình bộ cài lúc xong cạnh log.
- `install.sh --repair <id>`, `install.sh --uninstall` (hoàn tác mọi lần cài, liệt kê gói đã thêm).
- Module mới: Sao lưu định kỳ (restic), Secure Boot khoá riêng (sbctl, chỉ ở Setup Mode); tuỳ chọn kernel
  LTS dự phòng.

### Sửa

- Một bộ cài tại một thời điểm (chạy song song bị từ chối).
- Log che mật khẩu / token, giữ 10 bản mới nhất; danh sách gói trước / sau mỗi lần cài.
- Mirror được xếp lại khi danh sách cũ; lô gói rớt mạng được thử lại.
- fstab: kiểm cú pháp trước khi ghi, ổ phụ không giữ khởi động quá 10 giây.
- `--update` không để dấu xung đột trong tệp khi có sửa đổi cục bộ; nhóm gói tuỳ chọn mới của shell
  được cài; Qt lệch với quickshell được báo ngay.
- Sao lưu trong `~/.dotfiles-backup` thuộc người dùng; `--update` / `--restore` thu hồi vé sudo.
