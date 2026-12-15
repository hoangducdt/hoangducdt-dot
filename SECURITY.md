<div align="right">
  <a href="SECURITY.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="SECURITY.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="SECURITY.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Chính sách bảo mật — Hoàng Đức Dot

## Phiên bản được hỗ trợ

Chỉ bản mới nhất trên nhánh `main` được sửa lỗi bảo mật. Hãy cập nhật (`~/dotfiles/install.sh --update`)
trước khi báo lỗi.

## Báo lỗi riêng tư

**Đừng mở issue công khai cho lỗi bảo mật.** Dùng tính năng báo lỗi riêng tư của GitHub:

1. Vào tab **Security** của repo
   [hoangducdt-dot](https://github.com/hoangducdt/hoangducdt-dot/security).
2. Chọn **Report a vulnerability** (Security Advisories) và gửi báo cáo.

Nên có: phiên bản (commit), các bước tái hiện, tác động (ai làm được gì), và cách sửa nếu bạn đã
nghĩ ra. Đừng đính kèm log chưa xoá thông tin riêng (log có địa chỉ mạng, tên ổ, tên card). Viết bằng
tiếng Việt hoặc tiếng Anh đều được.

Lỗi của shell (bar, Settings, helper `pkexec`, khoá API của tab AI) báo ở repo
[hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell/security).

## Phạm vi

Trong phạm vi:

- **Cách bộ cài dùng quyền root**: `install.sh` (`sudo -v` một lần, giữ phiên, `sudo -k` khi kết thúc),
  mọi lệnh `as_root` trong `modules/*.sh`, gắn tạm ổ chỉ đọc để duyệt thư mục, thư mục chạy và FIFO
  giữa bộ cài và giao diện.
- **Script ghi file hệ thống và cấu hình**: `/etc/pacman.conf`, `/etc/fstab`, cấu hình SDDM, mạng
  (`/etc/systemd/network`, NetworkManager), tường lửa, dịch vụ systemd, `lib/common.sh`
  (`link_home`, `backup`, `root_write`), `scripts/restore.sh`, `scripts/onedrive.sh`,
  `scripts/steam-libraries.sh`.
- **Mã và gói tải về**: gói AUR (build không có vé sudo, PKGBUILD không hiện ra), fisher, trình cài Claude Code, clone shell
  (`SELL_REPO`/`SELL_REF`) và repo hình nền.
- **Dữ liệu riêng**: log trong `~/.local/state/hoangducdt-dot/logs/`, bản sao lưu trong `~/.dotfiles-backup/`.

Ngoài phạm vi: lỗi trong CachyOS, niri, Quickshell, SDDM hay các gói AUR (báo cho dự án đó); rủi ro đã
ghi rõ trong tài liệu và trong cảnh báo của từng phần (ví dụ nhóm `docker` tương đương root, PKGBUILD
AUR không được hiện ra khi cài).

## Thời gian phản hồi

Đây là dự án do một người duy trì ngoài giờ. Mục tiêu: xác nhận đã nhận trong khoảng 7 ngày, đánh giá
trong khoảng 14 ngày, và sửa lỗi nghiêm trọng sớm nhất có thể. Bạn sẽ được báo khi bản sửa lên `main`;
advisory được công bố sau đó, ghi công bạn nếu bạn muốn.

## Thiết kế bảo mật

- **Vé sudo không cho mã tải về dùng lại.** Mật khẩu chỉ nhập một lần trên TTY; vé sudo gắn với terminal đó, được giữ
  khi `install.sh` còn chạy và huỷ (`sudo -k`) khi kết thúc. Mã của bên thứ ba tải từ Internet (gói AUR khi build, trình
  cài Claude Code, fisher, rustup) chạy tách khỏi TTY (`untrusted`: phiên riêng, không stdin, không nhận các biến `DOT*`
  của bộ cài) nên không dùng được vé đó; khi nó trả về, mọi tiến trình nó còn để lại trong phiên (và trong scope systemd
  riêng của nó, khi có systemd của người dùng) bị dừng. Mã đó vẫn chạy bằng chính tài khoản của bạn, nên có thể sửa mọi
  tệp của bạn — vì vậy ngay sau khi nhập mật khẩu, trước module đầu tiên, bộ cài chép chính nó sang một thư mục chỉ root
  ghi được trong `/run` rồi chạy tiếp từ bản đó: TTY giữ vé không bao giờ source, chạy hay chép bằng root một tệp mà tài
  khoản của bạn sửa được sau khi mã tải về đã chạy (`install.sh --update` làm như vậy ngay sau khi kéo bản mới). Bộ cài
  của shell (dự án anh em) chạy với vé vì nó cài gói — nhưng từ một bản do root tự tải đúng commit của bản clone từ
  `SELL_REPO`, không phải từ bản clone trong thư mục nhà; ghim nó bằng `SELL_REF`. Mọi lệnh git của bộ cài chạy tách khỏi
  TTY và bỏ qua cấu hình git của bạn (`~/.gitconfig`: hook, `core.hooksPath`, `core.fsmonitor`, template). Gói AUR:
  PKGBUILD chỉ chạy trong `makepkg` tách khỏi TTY, không `--syncdeps`; gói phụ thuộc lấy từ repo theo `.SRCINFO`, và chính
  bộ cài `pacman -U` gói đã build — một PKGBUILD xấu chỉ có quyền người dùng khi build (gói cài vào thì vẫn là mã bạn
  tin: scriptlet của nó chạy bằng root).
- **Giới hạn.** Một tiến trình của mã tải về tự thoát ra ngoài (qua D-Bus / `systemd-run --user`) vẫn có thể sửa tệp của
  bạn trong lúc cài, nhưng không chạm được bản sao root mà TTY chạy. Mã đã chạy bằng tài khoản của bạn có thể ảnh hưởng
  tới lần chạy sau do chính bạn khởi động (ví dụ đổi cấu hình shell đăng nhập để bắt mật khẩu sudo) — nếu nghi một gói
  AUR hay chương trình đã cài là độc, coi tài khoản đó như đã bị xâm nhập.
- **Dịch vụ root tự build lại quickshell.** Hook pacman `/etc/pacman.d/hooks/hoangducdt-quickshell-qt.hook`
  chạy `hoangducdt-quickshell-rebuild.service` (root, không hỏi mật khẩu) khi Qt được cập nhật mà
  quickshell còn build trên Qt cũ. Root không dùng gì do tài khoản đăng nhập kiểm soát: `git`/`makepkg`
  chạy bằng `nobody` trong thư mục mới của root; PKGBUILD lấy đúng tag của phiên bản đang cài; tên gói
  phụ thuộc được kiểm rồi mới đưa cho pacman (sau `--`); gói build ra chỉ được cài khi đúng tên
  `quickshell`, không có scriptlet, mọi tệp nằm dưới `/usr`, không có tệp setuid/setgid.
- **Ghim phiên bản và kiểm tra sha256.** fisher được ghim một phiên bản và kiểm tra sha256 trước khi
  chạy; model whisper do shell tải cũng được kiểm tra sha256. SDK .NET của Microsoft (module Lập trình) được
  kiểm sha512 theo danh sách phát hành của Microsoft (cùng máy chủ với tệp tải về — chỉ bắt tệp hỏng / bị cắt,
  không thay được chữ ký) và tải qua `https` có giới hạn thời gian; bộ cài không chạy chương trình nào trong
  `~/.dotnet`, Claude Code hay Codex trong thư mục nhà khi đang giữ vé sudo. `SELL_REF` (tag hoặc commit) cho phép cài
  đúng bản shell đã phát hành thay vì mã mới nhất trên nhánh.
- **Sao lưu những gì có thể hoàn tác.** File trong `$HOME` bị thay được chuyển sang
  `~/.dotfiles-backup/<thời-gian>/`, file hệ thống được lưu trước lần sửa đầu tiên của mỗi lần cài, và
  cả hai ghi vào `manifest.tsv`; `install.sh --restore` hoàn tác theo danh sách đó. **Không** được sao
  lưu: gói đã cài/gỡ và các thay đổi trong danh sách "không hoàn tác" của README (display manager,
  tường lửa, nhóm docker, shell đăng nhập, dịch vụ, phần cài riêng của shell). `--dry-run` chỉ in ra, không đổi gì.
- **Giá trị nhập được kiểm tra trước khi dùng.** Nơi gắn ổ chỉ trong `/mnt` hoặc `/media`, UUID chỉ gồm
  ký tự hex, tên card và địa chỉ IP được kiểm tra; ổ Windows (NTFS/BitLocker) không tự gắn.
- **Dữ liệu riêng được bảo vệ.** Thư mục log chỉ chủ tài khoản đọc được (`700`); thư mục chạy tạm tạo
  bằng `mktemp -d` (tên ngẫu nhiên, chỉ chủ tài khoản truy cập), không dùng đường dẫn đoán được; ổ gắn tạm để duyệt là
  `ro,nosuid,nodev,noexec` và được gỡ trước khi cài.
- **Không có bí mật trong repo.** Không có khoá, token hay mật khẩu nào được commit; `config.env` chỉ
  chứa giá trị mặc định, phần riêng của máy (`home.local`) không được liên kết.
