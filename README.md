<div align="right">
  <a href="README.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="README.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="README.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Hoàng Đức Dot

[![CI](https://github.com/hoangducdt/hoangducdt-dot/actions/workflows/ci.yml/badge.svg)](https://github.com/hoangducdt/hoangducdt-dot/actions/workflows/ci.yml)
![License](https://img.shields.io/badge/license-MIT-green)

> Cài **cả hệ thống** trên CachyOS "No Desktop" bằng một lệnh: niri + shell
[Hoàng Đức Sell](https://github.com/hoangducdt/hoangducdt-sell), kitty, fish, phông chữ, bộ gõ
tiếng Việt, ứng dụng, màn hình đăng nhập và màn khoá cùng một style. Bộ cài có giao diện đồ hoạ
từng bước (dự phòng giao diện chữ), tự nhận diện ổ đĩa, card mạng và GPU. Chạy xong, khởi động lại
là có hệ thống hoàn chỉnh.

| Chọn phần cần cài | Riêng của máy | Tóm tắt |
| --- | --- | --- |
| ![Bước 1](docs/screenshots/installer-step0.jpg) | ![Bước 3](docs/screenshots/installer-step2.jpg) | ![Tóm tắt](docs/screenshots/installer-step4.jpg) |

![Shell sau khi cài (mở trình mở ứng dụng, bảng điều khiển, bảng hệ thống)](https://raw.githubusercontent.com/hoangducdt/hoangducdt-sell/main/docs/screenshots/demo.gif)

## Yêu cầu

- **CachyOS**, bản được thử là **"No Desktop"** (`packages/base-reference.txt`). Kernel `linux-cachyos`,
  bootloader limine, btrfs + snapper được **khuyên dùng, không bắt buộc**: thiếu thì bộ cài chỉ cảnh báo và
  bỏ phần dựa vào chúng (snapshot trước khi cài, mục snapshot trong menu khởi động). Máy đã có giao diện
  khác thì bộ cài hỏi lại trước khi cài.
- Một tài khoản thường có quyền `sudo` (đừng chạy bằng root — bộ cài tự gọi sudo) và có mạng.
- Bộ cài tự cài những gì nó cần: **niri ≥ 26.04**, **Quickshell 0.3.2 bản trong repo** (hoặc
  `quickshell-git` từ AUR nếu bạn chọn, xem [`QS_BUILD`](#bản-quickshell-qs_build)), **paru** cho gói AUR (từ repo CachyOS; yay giữ nguyên trừ khi bạn chọn gỡ).
- Trước khi cài gì, bộ cài kiểm tra máy và liệt kê **mọi** thứ thiếu cùng lúc: dừng khi không phải
  CachyOS, không có pacman, niri trong repo cũ hơn 26.04, ổ `/` còn dưới 15 GB (lần cài đầu — máy đã cài thì `--repair` / `--resume` / `--config` chỉ cảnh báo); chỉ cảnh báo khi thiếu
  kernel `linux-cachyos`, limine, btrfs, snapper, RAM dưới 4 GB, chạy pin, khởi động BIOS. Vẫn muốn cài
  trên hệ khác (tự chịu rủi ro): `DOT_PREFLIGHT=warn ~/dotfiles/install.sh`.

## Trước khi cài: tạo snapshot

Bộ cài sửa nhiều file hệ thống (xem [Những gì thay đổi trên hệ thống](#những-gì-thay-đổi-trên-hệ-thống)).
`--restore` hoàn tác phần lớn, nhưng cách chắc nhất để quay lại là một snapshot btrfs. Máy có btrfs + snapper
(cấu hình `root`, có sẵn trên CachyOS cài btrfs) thì **bộ cài tự tạo snapshot** trước mỗi lần cài thật và ghi số
snapshot cạnh bản sao lưu; không có thì nó nói ra một lần rồi cài tiếp. Muốn tự tạo thêm một snapshot:

```sh
sudo snapper -c root create -d "trước hoangducdt-dot"
```

## Cài trên máy mới

1. Cài CachyOS, chọn **No Desktop**.
2. Đăng nhập TTY, có mạng (`nmtui` nếu dùng Wi-Fi), rồi:

   ```sh
   sudo pacman -S --needed git
   git clone https://github.com/hoangducdt/hoangducdt-dot ~/dotfiles
   ~/dotfiles/install.sh --dry-run    # xem trước, không đổi gì
   ~/dotfiles/install.sh
   ```

3. Nhập mật khẩu sudo một lần. Bộ cài đồ hoạ mở ra:
   - mỗi bước là một nhóm (**Hệ thống → Ứng dụng → Riêng của máy → AI**): bật/tắt từng phần, tuỳ
     chọn của phần đang bật hiện ngay bên dưới (ổ cần gắn, mạng, chọn gói, GPU, thư mục…);
   - ô thư mục có nút **Chọn** để duyệt các ổ (cả ổ chưa gắn — mở chỉ đọc để xem);
   - bước **Tóm tắt** liệt kê mọi thứ sẽ cài; bấm **Cài đặt** là chạy hết một lượt, có thanh tiến
     trình, trạng thái từng phần và nhật ký; xong bấm **Khởi động lại**.
4. Nhiều màn hình: kéo thanh tiêu đề (hoặc bấm mũi tên) để đưa bộ cài sang màn muốn dùng.

Không mở được giao diện đồ hoạ thì bộ cài tự chuyển sang **giao diện chữ** (gõ số để bật/tắt, rồi
trả lời từng tuỳ chọn; Enter = giữ mặc định).

| Lệnh | |
| --- | --- |
| `install.sh` | giao diện đồ hoạ (cage + Quickshell), dự phòng giao diện chữ |
| `install.sh --gui` | như `install.sh` (giao diện đồ hoạ, gọi tường minh) |
| `install.sh --tui` | giao diện chữ |
| `install.sh --all` | không hỏi, cài mọi phần bật sẵn với giá trị trong `config.env` |
| `install.sh --dry-run` | chỉ in ra những gì sẽ làm (kết hợp được với các lệnh trên); log riêng `dry-run-latest.log`, không đụng log của lần cài thật |
| `install.sh --lang en` | ngôn ngữ của bộ cài: `vi`, `en`, `zh` (mặc định theo `$LANG`; giao diện đồ hoạ và giao diện chữ cho chọn ở bước đầu) |
| `install.sh --list` | liệt kê các phần |
| `install.sh --plan [<id>,…]` | in danh sách mọi tệp, thư mục, dịch vụ, nhóm, tường lửa trên hệ thống mà các phần đó (mặc định: các phần bật sẵn) sẽ đổi; không đổi gì |
| `install.sh --update` | cập nhật repo và shell, liên kết lại cấu hình (xem [Cập nhật](#cập-nhật)) |
| `install.sh --rollback` | quay lại bản trước lần `--update` gần nhất (repo, shell, liên kết) |
| `install.sh --resume` | chạy tiếp các phần chưa xong của lần cài gần nhất (lỗi hoặc bị ngắt), với lựa chọn đã lưu |
| `install.sh --repair <id>` | chạy lại một hoặc vài phần (vd `login,home`, id ở `install.sh --list`) với lựa chọn đã lưu |
| `install.sh --repair <id> --set KEY=giá_trị` | đổi một tuỳ chọn đã lưu rồi chạy lại phần đó (vd `--repair onedrive --set ONEDRIVE_DIR=~/Cloud`) |
| `install.sh --config <tệp>` | cài không hỏi gì: tệp gồm dòng `MODULES=base,…` (id ở `install.sh --list`) và các dòng `TÊN=giá trị` của tuỳ chọn, `#` là chú thích |
| `install.sh --aur-review [<gói>…]` | đọc và duyệt PKGBUILD các gói AUR sẽ build (xem [Gói AUR](#gói-aur-build-không-có-vé-sudo-pkgbuild-duyệt-được-trước)) |
| `install.sh --report` | tạo tệp báo cáo để gửi khi báo lỗi (đã che tên máy, người dùng, IP, mật khẩu) |
| `install.sh --version` | phiên bản của bộ cài và của shell đã cài (thay đổi: `CHANGELOG.md`) |
| `install.sh --doctor` | kiểm tra nhanh niri, shell, Qt và gom cảnh báo trong log của shell |
| `install.sh --restore [<lần-cài>]` | hoàn tác một lần cài (xem [Gỡ / khôi phục](#gỡ--khôi-phục)) |
| `install.sh --uninstall` | gỡ phần của bộ cài và shell, hoàn tác mọi lần cài từ mới về cũ; gói các lần cài thêm chỉ được liệt kê kèm lệnh gỡ |

Nhật ký: `~/.local/state/hoangducdt-dot/logs/install-latest.log` (tiến trình: `~/.local/state/hoangducdt-dot/logs/install-events-latest.log`, giao diện đồ hoạ:
`~/.local/state/hoangducdt-dot/logs/installer-gui-latest.log`), chỉ tài khoản của bạn đọc được.

## Thử trong máy ảo

Muốn xem trước mà không đụng máy thật: một máy ảo QEMU/KVM (virt-manager, GNOME Boxes) hoặc VirtualBox,
**UEFI**, 4 nhân, ≥ 8 GB RAM, ổ ≥ 40 GB, bật tăng tốc 3D (virtio-gpu + OpenGL ở virt-manager; VMware SVGA ở
VirtualBox — niri cần OpenGL ES; máy ảo không có tăng tốc 3D thì niri có thể không lên — chưa kiểm chứng).

1. Tải ISO CachyOS, cài kiểu **No Desktop**, hệ tệp btrfs, bootloader limine (mặc định của bộ cài CachyOS).
2. Tạo snapshot của máy ảo (snapshot của trình ảo hoá — quay lại tức thì để thử lại từ đầu).
3. Làm như [Cài trên máy mới](#cài-trên-máy-mới). Bộ cài tự nhận máy ảo và cài công cụ khách (chép dán,
   đổi cỡ màn hình theo cửa sổ).
4. Thử gỡ: `~/dotfiles/install.sh --uninstall --dry-run`, rồi bỏ `--dry-run`.

## Các phần

| Phần | Mặc định | Việc làm |
| --- | --- | --- |
| Hệ thống lõi | luôn | bật multilib, `pacman -Syu`, gói lõi (`packages/core.txt`), paru; tuỳ chọn (mặc định giữ nguyên): gỡ terminal khác, zsh, yay (`packages/remove.txt`), duyệt PKGBUILD trước khi build gói AUR (`AUR_REVIEW`) |
| Driver GPU | bật | tự nhận NVIDIA / AMD / Intel (`packages/nvidia.txt`, `amd.txt`, `intel.txt`) |
| Ngôn ngữ, giờ & bàn phím | tắt | ngôn ngữ hệ thống, múi giờ (giờ qua mạng), bố cục bàn phím cho niri / màn hình đăng nhập / console; trống = giữ |
| Shell Hoàng Đức Sell | bật | clone rồi chạy `scripts/install.sh` của shell (mọi nhóm gói); tuỳ chọn ghim Quickshell (`QS_PIN`) |
| Cấu hình người dùng | luôn | đặt `home/` vào `$HOME` (bản cũ → `~/.dotfiles-backup/`), fragment niri của shell |
| Giao diện & fish | bật | GTK tối, con trỏ, phông mono; plugin fish (fisher); tuỳ chọn (mặc định giữ nguyên): fish làm shell đăng nhập (`LOGIN_SHELL`) |
| Màn hình đăng nhập | bật | màn đăng nhập riêng của shell, biên dịch trên máy, có màn cứu hộ (bỏ qua khi không cài shell) |
| Bộ gõ Lotus | bật | fcitx5 + Lotus |
| Ứng dụng / Game / Lập trình | bật / tắt / tắt | cả nhóm hoặc chọn từng phần mềm |
| Bộ hình nền | tắt | [hoangducdt-wallpapers](https://github.com/hoangducdt/hoangducdt-wallpapers) vào `~/Pictures` |
| KDE Connect | tắt | nối điện thoại (thông báo, chép dán, gửi tệp, điều khiển nhạc); daemon chạy khi đăng nhập, mở cổng 1714–1764 TCP/UDP chỉ cho mạng riêng |
| Mạng dây | tắt | chọn card, DHCP hoặc IP tĩnh, DNS (cho mọi kết nối, cả Wi-Fi), DNS-over-TLS |
| Ổ dữ liệu | tắt | chọn ổ nhận được và nơi gắn → `/etc/fstab` theo UUID (`nofail`) |
| Docker | tắt | Docker + Docker Compose, thư mục dữ liệu (image, container, volume) tự chọn; đổi lại được trong Cài đặt → Docker của shell |
| Thư viện Steam | tắt | thư mục thư viện game (nhập hoặc chọn) |
| OneDrive | tắt | OneDrive của shell: chọn ổ và thư mục (mặc định `~/OneDrive`), tệp chỉ tải khi mở; đăng nhập trong Cài đặt |
| Google Drive | tắt | Google Drive của shell: chọn ổ và thư mục (mặc định `~/GoogleDrive`), tệp chỉ tải khi mở; đăng nhập trong Cài đặt |
| Sao lưu định kỳ | tắt | restic: home mỗi ngày vào thư mục bạn chọn (nên ở ổ khác), giữ 7 ngày / 4 tuần / 6 tháng |
| Ollama / Claude Code / Codex / Antigravity | tắt / tắt / tắt / tắt | model AI cục bộ (CUDA / ROCm / Vulkan theo GPU, thư mục model tự chọn); CLI Claude Code; CLI Codex (`openai-codex`) + ứng dụng ChatGPT (`chatgpt-desktop`); Google Antigravity (`antigravity`) + CLI (`antigravity-cli`) |
| Đèn RGB | tắt | OpenRGB + module `i2c-dev` mỗi lần khởi động (RAM / bo mạch chủ qua SMBus) — mọi chương trình của người đang đăng nhập đọc / ghi được bus I2C / SMBus; bật và chọn hiệu ứng trong Cài đặt → Đèn RGB của shell |
| Máy in | tắt | CUPS (chạy khi có lệnh in), cửa sổ thêm máy in, driver Gutenprint + HP, tìm máy in mạng |
| Cảm biến vân tay | tự bật khi có đầu đọc | `fprintd` (+ `python-gobject`) để mở màn khoá bằng vân tay; thêm / xoá ngón trong Cài đặt → Thông báo & Nguồn |
| Laptop: nắp máy | tự bật khi có pin | gập nắp: ngủ / ngủ đông (khi máy làm được) / khoá / không làm gì, riêng khi chạy pin và cắm sạc; dock: bỏ qua |
| Secure Boot (khoá riêng) | tắt | sbctl: chỉ khi firmware ở Setup Mode — tạo + nạp khoá (kèm khoá Microsoft), ký bootloader / kernel, pacman tự ký lại |
| Dịch vụ hệ thống | luôn | NetworkManager, bluetooth, power-profiles, ufw (tuỳ chọn), psd (tuỳ chọn), pkgfile, plocate (tìm tệp); TRIM SSD, SMART, kiểm firmware, chống hết RAM, zram khi chưa có swap |

Giá trị mặc định của các phần "Riêng của máy" ở `config.env` (để trống = nhập ở bộ cài). Phần nào
có cảnh báo (dòng `# warn:` trong `modules/NN-*.sh`) thì bộ cài hiện cảnh báo đó trước khi cài.

### Dùng shell khác

> **Tốt nhất với shell Hoàng Đức Sell.** Bộ cài này được làm và tối ưu cho chính shell của dự án: theme,
> phím tắt, màn hình đăng nhập, cập nhật và `--doctor` đều khớp với nó. Dùng shell khác vẫn được, nhưng mất
> những phần trên.

Phần **Shell Hoàng Đức Sell** bỏ chọn được: bộ cài vẫn cài niri, kitty, fish, phông, bộ gõ, ứng dụng và cấu
hình, nhưng không clone shell, không cài màn đăng nhập của shell (phần Màn hình đăng nhập tự bỏ qua, báo ⚠),
`--update` chỉ cập nhật cấu hình, `--doctor` bỏ qua phần kiểm shell. Shell bạn chọn tự lo bar, thông báo,
khoá màn hình, tác tử polkit: cho nó chạy từ `~/.config/niri/cfg/autostart.local.kdl` (tệp riêng của máy,
không nằm trong repo). Các tệp `sell-*.kdl` mà `config.kdl` include khi đó để trống; vài phím tắt gọi
`qs -c hoangducdt ipc …` (Mod+Shift+S, Mod+Ctrl+Return, Mod+Alt+L, phím media) không làm gì — đổi chúng
trong `~/.config/niri/cfg/keybinds.kdl`.

## Những gì thay đổi trên hệ thống

Trước khi cài, cả hai giao diện hiện ô **Thay đổi trên hệ thống**: danh sách đúng các tệp, thư mục, dịch vụ,
nhóm, shell đăng nhập và luật tường lửa mà lựa chọn của bạn sẽ đổi (giao diện chữ hỏi lại `[y/N]` sau danh
sách). Xem trước không cần mở giao diện: `~/dotfiles/install.sh --plan` (hoặc `--plan sell,drives`). Mọi thứ
trong danh sách đó `--restore` trả lại đúng như cũ, đến từng byte và quyền tệp (có test tự động cho cả vòng
cài → hoàn tác); gói đã cài chỉ được liệt kê kèm lệnh gỡ, không tự gỡ.

| Phần | Thay đổi | `--restore` |
| --- | --- | --- |
| Hệ thống lõi | thêm `[multilib]` vào `/etc/pacman.conf` (khi chưa có) | trả lại file cũ |
| Hệ thống lõi | chỉ khi bạn chọn: gỡ alacritty, konsole, foot, wezterm, gnome-terminal, xterm (`REMOVE_TERMINALS`), zsh (`REMOVE_ZSH`: shell đăng nhập đang là zsh thì đổi sang fish trước), yay (`REMOVE_YAY`) | gói không cài lại; shell đăng nhập về shell cũ chỉ khi shell cũ còn |
| Giao diện & fish | chỉ khi bạn chọn `LOGIN_SHELL=fish`: shell đăng nhập đổi sang fish | về shell cũ |
| Shell Hoàng Đức Sell | chỉ khi bạn chọn `QS_BUILD=git` / `release` khác bản đang có: đổi giữa gói `quickshell` và `quickshell-git` | gói không đổi lại (`QS_BUILD` lần sau) |
| Shell Hoàng Đức Sell | chỉ khi bạn chọn `QS_PIN=yes`: thêm `quickshell` vào `IgnorePkg` của `/etc/pacman.conf` | trả lại file cũ |
| Cấu hình người dùng | file trùng tên trong `$HOME` chuyển sang `~/.dotfiles-backup/<thời-gian>/` | trả lại |
| Màn hình đăng nhập | màn đăng nhập của shell (`/usr/lib/hoangducdt/login`, dịch vụ `sell-login`, tệp PAM, D-Bus, polkit và tài khoản hệ thống của nó), helper root `/usr/lib/hoangducdt/login-ctl`; đứng trước màn đăng nhập đang có (SDDM, GDM, LightDM…) từ lần khởi động sau, bật `getty@tty1`; đăng nhập được rồi thì gỡ gói `sddm` | tắt màn của shell, trả lại màn đăng nhập trước đó (SDDM đã gỡ thì cài lại, cần mạng); còn phiên mở từ nó thì in lệnh gỡ hẳn để chạy sau khi khởi động lại |
| Bộ gõ Lotus | dịch vụ `fcitx5-lotus-server@<user>` đọc bàn phím và gửi phím qua `/dev/uinput` | tắt dịch vụ lại |
| Lập trình | bật Docker, thêm bạn vào nhóm `docker` (tương đương quyền root); khi chọn `dotnet-sdk`: SDK .NET 11, 10 là gói Arch, 9 là gói AUR (bản Microsoft); thêm SDK 10.0.4xx của Microsoft (root tự tải, kiểm sha512) vào `/usr/share/dotnet` cạnh SDK của Arch — chỉ `sdk/` và `sdk-manifests/`, runtime dùng của Arch (gói Arch chỉ có băng 1xx — project ghim SDK 10.0.4xx, C# Dev Kit cần 10.0.400 trở lên); danh sách ở `/usr/share/dotnet/.hoangducdt-dot-sdk10`, `--restore` / `--uninstall` gỡ lại; gỡ các tệp môi trường `~/.dotnet` mà bản cũ đã ghi | dịch vụ docker và nhóm về như trước; SDK 10.0.4xx của Microsoft bị gỡ, SDK của gói Arch / AUR giữ nguyên |
| Mạng dây | `/etc/systemd/network/10-lan.link` (đổi tên card), bật `systemd-resolved`, sửa hoặc tạo profile NetworkManager `Wired`, DNS chung `/etc/NetworkManager/conf.d/zz-hoangducdt-dns.conf` và `/etc/systemd/resolved.conf.d/zz-hoangducdt-dns.conf` (mọi tên miền đi qua DNS đã chọn, không có DNS dự phòng ngoài các nhà bạn chọn) | `10-lan.link`, resolved, profile `Wired` về như trước, DNS chung bị gỡ |
| Ổ dữ liệu | thêm dòng `UUID=… <nơi gắn> auto nosuid,nodev,nofail,x-gvfs-show 0 0` vào `/etc/fstab` (bỏ qua NTFS/BitLocker trừ khi bạn chọn) | trả lại file cũ |
| Docker | chọn thư mục: `/etc/systemd/system/var-lib-docker.mount`, `var-lib-containerd.mount` và `zz-hoangducdt-data.conf` của hai dịch vụ; bật `docker.service`, thêm bạn vào nhóm `docker` | `--restore` gỡ unit và tắt dịch vụ; dữ liệu trong thư mục giữ nguyên |
| Dịch vụ hệ thống | bật NetworkManager, bluetooth, power-profiles-daemon; tường lửa `ufw` (tuỳ chọn `FIREWALL`, mặc định bật: chặn mọi kết nối vào, tự mở SSH khi `sshd` đang bật, mở cổng 53317 TCP/UDP chỉ cho mạng riêng cho "Nhận tệp qua LAN" của shell); chỉ những gì máy chưa có: `fstrim.timer` (SSD), `smartd` + `fwupd-refresh.timer` (không phải máy ảo), `systemd-oomd` (khi chưa có earlyoom), `/etc/systemd/zram-generator.conf` (khi chưa có swap), `pkgfile-update.timer`, `plocate-updatedb.timer` (trên btrfs: `PRUNE_BIND_MOUNTS = "no"` trong `/etc/updatedb.conf`) | dịch vụ và tường lửa về như trước (xoá luật đã thêm) |

### Gói AUR: build không có vé sudo, PKGBUILD duyệt được trước

Gói AUR do người dùng đóng góp, không được Arch/CachyOS kiểm duyệt; một PKGBUILD bị sửa xấu có thể chạy
mã bất kỳ với quyền của bạn khi build. Bộ cài không để bản build đó dùng được vé sudo: `paru -G` chỉ tải
PKGBUILD về, gói phụ thuộc lấy từ repo (đọc từ `.SRCINFO`, không chạy PKGBUILD), `makepkg` chạy tách khỏi
TTY (không dùng được vé, không `--syncdeps`), rồi chính bộ cài `pacman -U` gói vừa build. Gói AUR của shell
(nhóm bộ gõ) cũng build theo cách này khi shell được cài qua bộ cài. Dù vậy, gói cài vào vẫn là mã bạn tin
(scriptlet của gói chạy bằng root khi cài). Với bản CachyOS hiện tại, các gói lấy từ AUR là:

| Phần | Gói AUR |
| --- | --- |
| Hệ thống lõi | `fcitx5-lotus-bin` |
| Bộ gõ Lotus | `fcitx5-lotus-bin` |
| Ứng dụng | `microsoft-edge-stable-bin` |
| Game | `proton-ge-custom-bin` |
| Lập trình | `visual-studio-code-bin`, `rider`, `stably-orca-bin`, `playwright-cli`, `powershell-bin` |
| Codex | `chatgpt-desktop` |
| Antigravity | `antigravity`, `antigravity-cli` |

Cài bằng giao diện đồ hoạ: trang **Tóm tắt** có ô "Gói AUR sẽ build" — đúng các gói AUR của những phần và phần
mềm đã chọn (kể cả của shell). Chọn **Đọc và duyệt PKGBUILD trước** (bật `AUR_REVIEW=yes`), rồi bấm **Đọc** từng
gói: danh sách tệp, PKGBUILD và các tệp khác (lần sau chỉ phần đã đổi) hiện ngay trong cửa sổ, bấm **Duyệt** hoặc
**Không duyệt**. Cài bằng giao diện chữ: lần đầu bộ cài hỏi trên TTY "Đọc và duyệt PKGBUILD từng gói trước khi
build? [Y/n]"; Enter là **có**: mở ngay phần duyệt bên dưới (gồm cả gói AUR của shell) và bật `AUR_REVIEW=yes`;
câu trả lời được lưu, lần sau không hỏi lại. Cài không người ngồi (`--all`, `--config`) thì không hỏi và
`AUR_REVIEW` mặc định `no`. Duyệt lại hoặc duyệt thêm lúc nào cũng được:

```sh
~/dotfiles/install.sh --aur-review            # mọi gói AUR bộ cài sẽ build (kể cả gói AUR chúng cần)
~/dotfiles/install.sh --aur-review rider      # chỉ vài gói
```

Mỗi gói hiện danh sách tệp, PKGBUILD và các tệp chữ khác (`.install`, patch…) trong `$PAGER`; lần sau chỉ hiện
phần đã đổi so với lần duyệt trước. Trả lời `y` để duyệt: mã băm của đúng các tệp đó được ghi vào
`~/.local/state/hoangducdt-dot/aur-approved.tsv`. Rồi cài với tuỳ chọn **Duyệt PKGBUILD** (`AUR_REVIEW=yes`,
phần Hệ thống lõi): gói chưa duyệt, hoặc PKGBUILD đã đổi từ lần duyệt, không được build — bộ cài báo tên,
duyệt rồi chạy lại phần đó bằng `install.sh --repair <phần>`. Đã chọn một lần thì `--update`, `--repair`
vẫn giữ. Gói nào build lỗi chỉ được báo, không làm hỏng cả phần.

### Ghim phiên bản shell (`SELL_REF`)

Phần "Shell Hoàng Đức Sell" clone `SELL_REPO` vào `SELL_DIR` (`~/.local/share/hoangducdt-sell`).
Bộ cài đang ở một tag phát hành thì shell lấy tag cùng tên; còn lại lấy bản mới nhất của nhánh chính. Để cài đúng một bản khác (tag hoặc commit), đặt
`SELL_REF` trong `config.env` hoặc khi chạy:

```sh
SELL_REF=<tag-hoặc-commit> ~/dotfiles/install.sh
```

Khi ghim, bản clone của shell là một checkout tách (detached HEAD) nên `git pull` thường trong đó sẽ
lỗi; cập nhật bằng `git -C ~/.local/share/hoangducdt-sell fetch --tags && git -C ~/.local/share/hoangducdt-sell checkout <tag>`.

### Bản Quickshell (`QS_BUILD`)

Tuỳ chọn `QS_BUILD` (phần Shell Hoàng Đức Sell): `auto` (mặc định) giữ bản đang có, chưa có thì cài bản phát
hành; `release` dùng gói `quickshell` 0.3.2 của repo; `git` dùng `quickshell-git` từ AUR (build theo cách ở
mục Gói AUR, `AUR_REVIEW` áp dụng). Hai gói xung đột nên bộ cài đổi làm hai bước: gói cũ chỉ bị gỡ khi gói
mới đã build / tải xong, cài gói mới lỗi thì cài lại gói cũ. Shell kiểm tra trên cả hai bản (CI hằng tuần); bản
git theo nhánh chính của Quickshell nên có thể đi trước API — gặp lỗi thì quay về `QS_BUILD=release` và
`install.sh --repair sell`. Với bản git, Qt đổi thì máy không tự build lại (PKGBUILD AUR không chạy khi không
có người): shell nhắc chạy `scripts/rebuild-quickshell.sh`.

### Ghim Quickshell (`QS_PIN`)

Shell viết cho **Quickshell 0.3.2**. Mặc định `quickshell` được nâng như mọi gói; khi máy chạy bản khác 0.3,
shell báo ở **Cài đặt → Giới thiệu → Việc còn lại sau khi cài** (kèm thông báo lúc khởi động) và cách quay
về 0.3.2. Chọn `QS_PIN=yes` (phần Shell Hoàng Đức Sell) để bộ cài thêm `quickshell` vào `IgnorePkg` của
`/etc/pacman.conf` (chỉ với bản phát hành): `pacman -Syu` không nâng nó nữa; Qt đổi thì máy tự build lại đúng bản đang có (dịch vụ
`hoangducdt-quickshell-rebuild`). Bỏ ghim: chạy lại phần đó với `QS_PIN=no` (gỡ ghim bộ cài đã thêm), xoá `quickshell` khỏi dòng `IgnorePkg`, hoặc `--restore` lần cài đó.

## Phím tắt

Cấu hình niri của repo (`home/.config/niri/cfg/keybinds.kdl`) đi cùng phím của shell (shell sinh
`~/.config/niri/sell-binds.kdl`, không lấy phím đã gán ở đây). Danh sách đầy đủ: Settings → Phím tắt,
hoặc `Mod+Shift+Esc`.

| Phím | Việc |
| --- | --- |
| Mod+Return | kitty |
| Mod+B / Mod+E | Firefox / Trình quản lý tệp của Sell |
| Mod+Space (hoặc Mod+Ctrl+Return) | Launcher |
| Mod+Shift+S | Settings của shell (`Mod+,` ở đây là gộp cửa sổ vào cột) |
| Mod+Alt+L | Khoá màn hình |
| Mod+Shift+Q | Menu nguồn |
| Mod+S / Mod+D / Mod+A / Mod+I | Bảng hệ thống / dashboard / công cụ nhanh / AI chat |
| Mod+V | Lịch sử clipboard |
| Mod+Shift+Return | Chọn hình nền |
| Mod+Shift+Esc | Bảng phím tắt của niri |
| Mod+Shift+N | Bật/tắt Không làm phiền (shell) |
| Mod+Shift+P | Tắt màn hình (OLED / riêng tư) |
| Mod+Q | Đóng cửa sổ |
| Mod+O | Overview |
| Mod+1…9 / Mod+Ctrl+1…9 | Đến workspace / chuyển cột sang workspace |
| Mod+H/J/K/L hoặc mũi tên | Di chuyển tiêu điểm |
| Mod+T / Mod+F / Mod+Shift+F | Cửa sổ nổi / phóng to cột / toàn màn hình |
| Print / Ctrl+Print / Alt+Print | Chụp vùng / màn hình / cửa sổ (shell) |
| Ctrl+Shift+1 / 2 / 3 | Chụp vùng / màn hình / cửa sổ (niri) |
| Mod+Alt+R | Quay một vùng màn hình |
| Alt+Tab | Chuyển cửa sổ |
| Mod+Esc | Lấy lại phím khi ứng dụng toàn màn hình chặn phím |
| Ctrl+Alt+Delete | Thoát niri |

`Mod+Shift+R` và `Mod+Ctrl+R` ở đây là phím đổi cỡ cột/cửa sổ của niri, nên quay màn hình và nạp lại
shell không có phím (dùng nút ghi hình trên bar, hoặc tự gán phím).

## Cập nhật

```sh
~/dotfiles/install.sh --update   # repo (git pull --rebase; sửa đổi cục bộ trùng chỗ được giữ trong git stash), shell, liên kết lại home/, niri validate
paru -Syu                        # gói
```

Các file trong `home.copy` (cấu hình niri, kitty, fish, GTK, starship, fcitx5, `mimeapps.list`) được
**chép** chứ không liên kết, vì shell và ứng dụng tự sửa chúng: sau lần đặt đầu tiên, bản trong `$HOME`
là của bạn và `--update` không ghi đè. Khi repo có bản mới của một file như vậy, `--update` báo một lần
kèm lệnh `diff -u` để xem thay đổi; muốn lấy thì chép tay từ `home/`.
Các file còn lại là symlink vào repo: sửa trên máy là sửa trong repo.

`--update` cập nhật shell (`git pull`, hoặc chuyển sang `SELL_REF` nếu đã ghim) cùng gói bắt buộc và liên
kết của nó; các nhóm gói tuỳ chọn của shell giữ như bạn đã để (nhóm đã gỡ không bị cài lại).

## Gỡ / khôi phục

Mỗi lần cài ghi danh sách thay đổi vào `~/.dotfiles-backup/<thời-gian>/manifest.tsv`. Mỗi lần chạy (kể cả
nút "Thử lại" của bộ cài và `install.sh --update`) là một lần cài riêng với thư mục sao lưu riêng;
`--restore <lần-cài>` chỉ hoàn tác một lần đó — muốn lùi xa hơn, hoàn tác lần lượt từ mới nhất đến cũ nhất.

```sh
~/dotfiles/install.sh --restore --dry-run         # xem lần cài gần nhất sẽ hoàn tác những gì
~/dotfiles/install.sh --restore                   # hoàn tác lần cài gần nhất
~/dotfiles/install.sh --restore 20260101-120000   # hoàn tác một lần cài cụ thể
```

`--restore` đi ngược từ thay đổi mới nhất: trả lại file cũ trong `$HOME`, bỏ symlink vào repo, xoá
bản chép chưa sửa (bản đã sửa giữ lại thành `<file>.da-sua`), trả lại hoặc xoá file hệ thống
(`pacman.conf`, `fstab`, file mạng do bộ cài tạo; file nào bạn đã sửa sau lần cài thì bản
đang có được giữ trong `/var/lib/hoangducdt-dot/backups/<lần-cài>.da-sua/`). Nó cũng hoàn tác phần không phải file: dịch vụ
bật/tắt lại như trước (màn hình đăng nhập cũ, ufw, docker, resolved, ollama, NetworkManager, bluetooth,
power-profiles-daemon, pkgfile-update.timer, plocate-updatedb.timer, `fcitx5-lotus-server@<user>`), gỡ bạn khỏi nhóm `docker` (chỉ
khi lần cài đó đã thêm), xoá luật tường lửa lần cài đó thêm (ssh, Steam LAN, KDE Connect, LocalSend; ufw tắt lại nếu trước đó tắt), bỏ dòng tự chạy
lần cài đó thêm vào `~/.config/niri/cfg/autostart.local.kdl` (KDE Connect…),
xoá profile `Wired` do lần cài tạo hoặc trả file cũ nếu nó bị sửa (rồi `nmcli con reload`), tắt màn đăng nhập
của shell về như trước, và đưa shell đăng nhập về shell cũ nếu còn (thường không còn: zsh đã gỡ — khi đó
giữ shell hiện tại). Sau đó chạy `sudo systemctl daemon-reload` và khởi động lại. **Không** hoàn tác (làm
tay nếu cần):

```sh
chsh -s <shell-cũ>                                                         # shell đăng nhập, khi shell cũ đã bị gỡ: cài lại nó trước (pacman -S)
bash ~/.local/share/hoangducdt-sell/scripts/install.sh --uninstall         # phần của shell: symlink, include niri, dòng đã thêm vào kitty/GTK/fish
sudo plymouth-set-default-theme -R bgrt                                    # theme khởi động (Plymouth) của shell
sudo rm -r /usr/lib/hoangducdt /usr/share/polkit-1/actions/org.hoangducdt.sell.policy   # trình trợ giúp root của shell + luật polkit
```

Gói đã cài vẫn giữ nguyên; gói đã gỡ không tự cài lại. Muốn quay lại hoàn toàn: dùng snapshot đã tạo
trước khi cài.
Mỗi lần cài để lại danh sách gói trước/sau trong thư mục sao lưu của nó; gói lần đó thêm vào:
`comm -13 packages-before.txt packages-after.txt`.

## Xử lý sự cố

- **Giao diện đồ hoạ không mở**: bộ cài tự chuyển sang giao diện chữ; lý do ở
  `~/.local/state/hoangducdt-dot/logs/installer-gui-latest.log`. Có thể chạy thẳng `install.sh --tui`.
- **Một phần bị lỗi**: xem `~/.local/state/hoangducdt-dot/logs/install-latest.log`; trong bộ cài đồ hoạ bấm "Thử lại phần lỗi". Gói
  AUR không build được chỉ được báo — cài lại sau bằng `paru -S <gói>`.
- **Khởi động lại mà không thấy bar**: `qs log -c hoangducdt` để xem lỗi; log báo lệch phiên bản Qt thì
  máy tự build lại quickshell ở nền sau mỗi lần cập nhật Qt (`journalctl -u hoangducdt-quickshell-rebuild`);
  vẫn lệch thì build lại: Cài đặt → Giới thiệu → Việc còn lại sau khi cài, hoặc `scripts/rebuild-quickshell.sh` trong repo
  này (cài lại gói quickshell không sửa được: vẫn bản build trên Qt cũ). Chạy tay `qs -n -c hoangducdt` trong
  kitty để thấy lỗi ngay.
- **niri không vào được / báo lỗi cấu hình**: `niri validate -c ~/.config/niri/config.kdl`; mỗi lần
  shell sửa `config.kdl` có bản sao lưu ở `~/.local/state/hoangducdt/niri-backups/`.
- **Màn đăng nhập hỏng**: nó tự mở lại bản đơn giản, rồi màn cứu hộ bằng chữ; bản mới hỏng hai lần liền thì máy tự về bản trước.
  Màn vẫn đen: bấm Ctrl+Alt+F3, đăng nhập rồi xem `journalctl -b -u sell-login`; về màn đăng nhập trước:
  `sudo /usr/lib/hoangducdt/login-ctl off` rồi khởi động lại; cài lại: `install.sh --repair login`.
- **Máy không lên giao diện**: đăng nhập TTY (Ctrl+Alt+F2) và đọc `~/.local/state/hoangducdt-dot/logs/install-latest.log`.

## Cấu trúc

```text
install.sh          điểm vào: sudo một lần, gắn tạm ổ để duyệt, mở giao diện, chạy engine
engine/run.sh       --list / --options / --detect / --run ids --set KEY=VALUE [--dry-run]
lib/common.sh       hàm cho module (pacman + AUR build tách TTY, sao lưu + manifest, liên kết, --dry-run), lib/detect.sh (ổ, card, GPU)
lib/i18n.tsv        bản dịch Việt/Anh/Trung (giao diện + lib/i18n.sh); module dịch bằng "# title[en]:", "# desc[zh]:", "# label[en]: KEY | …"
lib/tui.sh          giao diện chữ
installer/          giao diện đồ hoạ (Quickshell)
modules/NN-<id>.sh  từng phần: header (# title/desc/warn/default/group/required/option) + main()
packages/*.txt      danh sách gói theo nhóm
home/               file cấu hình, liên kết 1-1 vào $HOME (home.copy: chép thay vì liên kết; home.local: phần riêng của máy gốc)
scripts/restore.sh  hoàn tác một lần cài (install.sh --restore)
lib/plan.sh         danh sách thay đổi trên hệ thống trước khi cài (install.sh --plan, ô trong hai giao diện)
config.env          giá trị mặc định cho các tuỳ chọn
tests/              node --test 'tests/*.test.js'  (engine, mọi module chạy dry-run với lệnh giả)
```

Thêm một phần: tạo `modules/NN-<id>.sh` với header (`# option: KEY | kind | mặc định | nhãn` cho
tuỳ chọn) và `main()`, dùng `as_root`/`run`/`pkg_install` của `lib/common.sh` cho mọi thay đổi. Hai
giao diện tự hiện phần mới. Chi tiết: [CONTRIBUTING.md](CONTRIBUTING.md); hỏi đáp:
[Discussions](https://github.com/hoangducdt/hoangducdt-dot/discussions); báo lỗi bảo mật: [SECURITY.md](SECURITY.md); quy tắc ứng xử: [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md); trợ năng: [ACCESSIBILITY.md](ACCESSIBILITY.md).

## Sau khi cài

- Settings của shell: `Mod+Shift+S`. Phím tắt: Settings → Phím tắt; màn đăng nhập/khoá: Settings →
  Đăng nhập.
- Màn hình: niri tự nhận; chỉnh ở Settings → Màn hình.
- Discord, Steam chỉ tự chạy (thu nhỏ vào khay) khi đăng nhập **sau khi** bạn đã đăng nhập tài khoản
  trên chúng một lần — lần đầu mở từ launcher.
- Cấu hình dạng symlink: sửa trên máy là sửa trong repo (`git -C ~/dotfiles commit -am "…"`); các
  file trong `home.copy` là bản riêng của máy, không nằm trong repo.

## Giấy phép

MIT — xem [LICENSE](LICENSE).
