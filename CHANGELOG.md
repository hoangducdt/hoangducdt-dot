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
- Module mới: KDE Connect (tắt sẵn) — nối điện thoại; cổng 1714–1764 chỉ mở cho mạng riêng.
- fastfetch: logo chọn ngẫu nhiên giữa ảnh của bạn trong `~/.config/fastfetch/logo` và logo động shell
  sinh theo màu theme (GIF chuyển động trong kitty); hàm nằm ở `~/.config/fish/functions/fastfetch.fish`.
- `install.sh --plan` và ô "Thay đổi trên hệ thống" trong hai giao diện: liệt kê mọi tệp, thư mục, dịch vụ,
  nhóm, shell đăng nhập, luật tường lửa sẽ đổi trước khi cài.
- Tuỳ chọn `QS_BUILD`: chọn Quickshell bản phát hành 0.3.2 hoặc `quickshell-git` (AUR); máy có sẵn
  `quickshell-git` không còn bị dừng.

### Đổi

- Giấy phép đổi từ AGPL-3.0 sang MIT; bỏ ảnh logo fastfetch không phải của dự án.
- Lần cài đầu hỏi có duyệt PKGBUILD gói AUR trước khi build không (Enter = có); giao diện chữ luôn hỏi lại
  `[y/N]` sau danh sách thay đổi.

### Sửa

- Một bộ cài tại một thời điểm (chạy song song bị từ chối).
- Log che mật khẩu / token, giữ 10 bản mới nhất; danh sách gói trước / sau mỗi lần cài.
- Mirror được xếp lại khi danh sách cũ; lô gói rớt mạng được thử lại.
- fstab: kiểm cú pháp trước khi ghi, ổ phụ không giữ khởi động quá 10 giây.
- `--restore` xoá cả thư mục cha rỗng mà lần cài tạo ra cho tệp mới (vd `/etc/sddm.conf.d`).
- `--update` không để dấu xung đột trong tệp khi có sửa đổi cục bộ; nhóm gói tuỳ chọn mới của shell
  được cài; Qt lệch với quickshell được báo ngay.
- Sao lưu trong `~/.dotfiles-backup` thuộc người dùng; `--update` / `--restore` thu hồi vé sudo.
- Màn hình đăng nhập: root chạy bản helper `sddm-install` trong `/usr/lib/hoangducdt` (gỡ được bằng
  `--restore`), không chạy script trong thư mục shell của người dùng.
- Máy đã cài trước đây: `config.fish` chép từ bản cũ không còn giữ hàm fastfetch cũ (trước đó mất logo);
  bản cũ vẫn trong thư mục sao lưu.
