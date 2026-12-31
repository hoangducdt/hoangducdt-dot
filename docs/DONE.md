<div align="right">
  <a href="DONE.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="DONE.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="DONE.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# PROJECT ROADMAP — hoangducdt-dot (dotfiles + bộ cài) — Đã xong

> Việc đã hoàn thành và kiểm thử, chuyển từ `ROADMAP.md` sang (cùng cấu trúc). Không cần đọc khi làm việc mới;
> nhật ký từng việc nằm trong file `docs/X.Y-*.md` của nó. Việc chưa xong: `../ROADMAP.md`.

---

## 1. Kiến trúc lõi & Cài đặt hệ thống (Shell / Installer)

- [x] `1.1` Cấu trúc, engine & hàm tiện ích dùng chung → `docs/1.1-core-utils.md`
- [x] `1.2` Bộ cài: giao diện, TUI, kiểm tra trước khi cài → `docs/1.2-deps-check.md`
- [x] `1.3` Symlink dotfiles & backup/rollback an toàn → `docs/1.3-symlink-rollback.md`
- [x] `1.4` Engine: lỗi không bị nuốt, dừng sạch, không treo → `docs/1.4-engine-errors.md`
- [x] `1.5` Mã tải từ Internet không chạy dưới vé sudo → `docs/1.5-supply-chain.md`
- [x] `1.6` Module rủi ro cao: ollama, ổ đĩa, mạng dây → `docs/1.6-risky-modules.md`

## 2. Cấu hình Niri & Wayland Session (Dotfiles)

- [x] `2.1` Cấu hình input, keybindings & layout cơ bản của Niri → `docs/2.1-niri-base.md`
- [x] `2.2` Autostart, polkit, portal & bộ gõ tiếng Việt → `docs/2.2-session-services.md`
- [x] `2.3` Tương thích GPU (AMD/NVIDIA/Intel, lai) & màn hình → `docs/2.3-display-gpu.md`

## 3. Giao diện Quickshell (Shell UI & Modules)

- [x] `3.1` Shell Quickshell (repo hoangducdt-sell) → `docs/3.1-qs-bar-core.md`

## 4. Tối ưu & Kiểm định trước Release

- [x] `4.1` Tách cấu hình lõi và tùy biến cá nhân (Local Overrides) → `docs/4.1-local-overrides.md`
- [x] `4.2` Tài liệu cài đặt, phím tắt & troubleshooting → `docs/4.2-docs-onboarding.md`
- [x] `4.3` Pre-release Audit — 5 reviewer độc lập → `docs/4.3-pre-release-audit.md`
- [x] `4.4` CI: ghim action theo SHA → `docs/4.4-ci-pinning.md`
- [x] `4.5` Cài thật trên máy mới (2026-12-03: 18/18 module, mDNS máy khác, nút Thử lại phần lỗi) → `docs/4.5-real-install.md`
- [x] `4.5.1` Lỗi lần cài thật đầu tiên: ổ đĩa, Steam, Ollama, tiến trình, log → `docs/4.5.1-real-install-fixes.md`
- [x] `4.5.2` Lỗi lần cài thật thứ 2: kho khoá (XDG_CURRENT_DESKTOP niri:GNOME) → `docs/4.5.2-real-install-2-fixes.md`
- [x] `4.8` Commit đứng tên người dùng, cả trên máy đám mây (git-guard) → `docs/4.8-git-guard.md`
- [x] `4.9` OneDrive: cài xong là có profile trong OneDriveGUI → `docs/4.9-onedrive-profile.md`
- [x] `4.10` Giữ tuỳ chọn đã chọn lúc cài cho các script chạy sau → `docs/4.10-keep-picks.md`
- [x] `4.11` Ollama dùng lại kho model cũ khi cài lại → `docs/4.11-ollama-models-store.md`
- [x] `4.2.1` Việc code nhỏ còn lại của 4.2 → `docs/4.2.1-small-code-leftovers.md`
- [x] `5.3` Icon ứng dụng trước tên phần mềm trong giao diện cài đặt (2026-12-03) → `docs/5.3-app-icons.md`
- [x] `5.4` Thư mục mở bằng Nautilus + ghim thư mục XDG đầu thanh bên (2026-12-04) → `docs/5.4-nautilus-folders.md`
- [x] `5.2` Lệnh `--doctor`: bảng kiểm + gom cảnh báo log (2026-12-03) → `docs/5.2-doctor.md`
- [x] `5.1` Cập nhật tự quay lại khi shell bản mới không lên + `--rollback` (2026-12-03) → `docs/5.1-update-rollback.md`
- [x] `4.12` Sửa lỗi audit lần 3 (bộ cài) — HIGH, MEDIUM, LOW xong 2026-12-05 → `docs/4.12-audit3-fixes.md`
- [x] `4.7` Cải thiện độ bền, bảo mật & hiệu năng còn lại (xong 2026-12-05) → `docs/4.7-hardening.md`
- [x] `5.0` Đề xuất tính năng bộ cài — đã chọn cả A/B/C (2026-12-05) → `5.5`, `5.6`, `5.7`
- [x] `5.5` Bộ cài: tin cậy & phục hồi — snapshot, --resume, flock, preflight, log, mirror… (2026-12-05) → `docs/5.5-reliability.md`
- [x] `5.6` Bộ cài: nên có — xem trước --update, --config, --report, .pacnew, NVIDIA suspend, máy in, ngôn ngữ/giờ, nắp laptop… (2026-12-05) → `docs/5.6-installer-extras.md`
- [x] `5.7` Bộ cài: có thể thêm — --uninstall, --repair, --version/CHANGELOG, sao lưu restic, Secure Boot, kernel LTS, máy ảo, thời gian, ảnh lúc xong (2026-12-05) → `docs/5.7-installer-optional.md`
- [x] `4.13` Lỗi sau cài sạch: không bao giờ bắt người dùng build quickshell (tự build lúc cài + sau cập nhật Qt; hết `sudo -k`); OneDrive `drive_id` rỗng (2026-12-05) → `docs/4.13-clean-install-fixes.md`
- [x] `4.14` Sửa lỗi audit lần 4 — dot: CRITICAL service root build quickshell + MEDIUM (2026-12-05) → `docs/4.14-audit4-fixes.md`
- [x] `4.14.1` Audit lần 4 — dot LOW (2026-12-05) → `docs/4.14.1-audit4-low.md`
- [x] `4.15` `HIGH` Gói AUR build tách TTY (không dùng được vé sudo), bộ cài `pacman -U` gói đã build — kiểm thật 11/11 gói (2026-12-06) → `docs/4.15-aur-no-sudo-ticket.md`
- [x] `4.16` `MEDIUM` Sửa lỗi từ đợt khảo sát 2026-12-05: helper SDDM chạy từ bản của root, lệnh test Node 22, test khi chạy root (2026-12-06) → `docs/4.16-survey-fixes.md`
- [x] `5.8` Module KDE Connect tùy chọn: cổng 1714–1764 chỉ mạng riêng, daemon khi đăng nhập (2026-12-06) → `docs/5.8-kdeconnect.md`
- [x] `5.9` Phát hành cho cộng đồng: ảnh/GIF README, tag `v1.0.0` + CHANGELOG + Release, Discussions (2026-12-15) → `docs/5.9-community-release.md`
- [x] `5.10` Phần bộ cài cho đợt tính năng shell 2026-12-14: CSDL plocate + `plocate-updatedb.timer` (tìm tệp `@`), module vân tay cài `fprintd` khi có đầu đọc (2026-12-14, chưa kiểm chứng trên máy thật) → `docs/5.10-sell-batch-support.md`
- [x] `5.11` OneDrive: chỉ còn OneDrive của shell — module OneDrive cài nhóm `onedrive` của shell, bỏ client cũ / OneDriveGUI / rclone, tắt chúng trên máy cũ (2026-12-19, chưa kiểm chứng bằng một lần cài thật) → `docs/5.11-sell-onedrive.md`
- [x] `5.12` Phần Docker trong bộ cài: chọn thư mục dữ liệu, chạy sau khi gắn ổ (2026-12-25; mã + test, chưa cài thật) → `docs/5.12-docker-part.md`
- [x] `5.13` Bộ cài theo kịp các app riêng của shell: bỏ gói đã có app thay, PNG mở bằng shell, `sell-drive` (2026-12-31; cài sạch trên máy thật) → `docs/5.13-follow-sell-apps.md`
- [x] `4.17` Rule ngôn ngữ + tài liệu ba bản đồng bộ — việc chung, nhật ký ở repo shell (2026-12-06) → `../hoangducdt-sell/docs/4.23-three-languages.md`
- [x] `4.18` Kiểm tra máy trước khi cài: báo đủ thứ thiếu (CachyOS, kernel, limine, btrfs, snapper, niri ≥ 26.04), không cài dở (2026-12-06) → `docs/4.18-preflight-system.md`
- [x] `4.19` Gỡ terminal/zsh/yay và đổi shell đăng nhập thành tuỳ chọn, mặc định giữ nguyên (2026-12-06) → `docs/4.19-optional-removals.md`
- [x] `4.20` Duyệt PKGBUILD trước khi build gói AUR (`--aur-review`, `AUR_REVIEW=yes`, cả gói AUR của shell) (2026-12-06) → `docs/4.20-aur-review.md`
- [x] `4.21` Ghim Quickshell 0.3.2 (`QS_PIN`, `IgnorePkg`) (2026-12-06) → `docs/4.21-quickshell-pin.md`
- [x] `4.24` Dùng bộ cài với shell khác: phần shell không bắt buộc, `--update`/`--doctor`/màn hình đăng nhập không hỏng khi thiếu shell (2026-12-06) → `docs/4.24-other-shell.md`
- [x] `4.25` Chọn bản Quickshell lúc cài: bản phát hành hoặc `quickshell-git` (`QS_BUILD`), đổi gói hai bước (2026-12-06) → `docs/4.25-quickshell-build-choice.md`
- [x] `4.26` Danh sách thay đổi trên hệ thống trước khi cài (`--plan`, ô trong hai giao diện) + test vòng cài → `--restore` (2026-12-06) → `docs/4.26-system-changes-plan.md`
- [x] `4.27` Duyệt PKGBUILD AUR: hỏi ở lần cài đầu (Enter = có) (2026-12-06) → `docs/4.27-aur-review-ask.md`
- [x] `4.23` SDDM chết quá giới hạn khởi động → đăng nhập chữ ở tty1 (drop-in `OnFailure=getty@tty1`), kiểm trên máy ảo (2026-12-06) → `docs/4.23-sddm-tty-fallback.md`
- [x] `4.22` Kiểm thật đợt "sẵn sàng cộng đồng" trên máy ảo CachyOS sạch, cả giao diện đồ hoạ — 11 lỗi tìm ra đã sửa, cài lại sạch 9/9 phần trong 625 s (2026-12-06) → `docs/4.22-community-vm-check.md`
- [x] `4.28` Sửa lỗi audit lần 5 — bộ cài: 10 HIGH (`.pyc` riêng tư chưa push, `--restore`, duyệt AUR, cập nhật, hình nền, game, khoá pacman, build nền, doctor, sao lưu) (2026-12-07) → `docs/4.28-audit5-fixes.md`
- [x] `4.28.1` Sửa lỗi audit lần 5 — bộ cài: 16 MEDIUM/LOW (last-run, khoá pacman, máy ảo thử, thông báo theo ngôn ngữ, Ollama, OneDrive, hook Qt, gói build lại, log chạy thử, README/CHANGELOG, cửa sổ hẹp) (2026-12-07) → `docs/4.28.1-audit5-medium-low.md`
- [x] `4.29` Duyệt PKGBUILD AUR trong giao diện cài — phần nền: `aur-review.sh --gui-*`, không hỏi TTY khi cài bằng cửa sổ (2026-12-07) → `docs/4.29-aur-review-gui.md`
- [x] `4.29.1` Duyệt PKGBUILD AUR trong giao diện cài — ô ở trang Tóm tắt: Đọc / Duyệt / Không duyệt (2026-12-07) → `docs/4.29.1-aur-review-gui-ui.md`
- [x] `4.31` Sửa lỗi audit lần 6 — bộ cài (Steam đang chạy báo ok, giao diện chữ áp lựa chọn đã lưu thay giá trị đang hiện, `options.env` `eval`, manifest `--restore`, font luôn "thiếu", `--doctor` báo sai) (2026-12-10) → `docs/4.31-audit6-fixes.md`
- [x] `4.35` Sửa lỗi audit lần 9 — bộ cài (bộ cài chạy từ bản sao chỉ root ghi được, `untrusted` giết tiến trình sót, git bỏ cấu hình người dùng, bộ cài shell từ commit root tự lấy, .NET PATH, AurReview nhớ "Không duyệt") (2026-12-15, test fail trước; chưa kiểm chứng trên máy thật) → `docs/4.35-audit9-fixes.md`
- [x] `4.36` Sửa lỗi audit lần 10 — bộ cài: HIGH 3, MEDIUM 5, LOW 4 (hook Qt, Vulkan khi không nhận ra GPU, .NET, preflight, tự chạy lần đầu, LocalSend ufw, `untrusted` bị ngắt, `dot_seal`) (2026-12-17, test fail trước; CI đủ trên máy) → `docs/4.36-audit10-fixes.md`
- [x] `4.37` Sửa lỗi audit lần 11 — bộ cài: HIGH, MEDIUM, LOW (DNS qua systemd-resolved, git-guard, CI npm, quyền I2C của RGB, bước đăng nhập OneDrive…) (2026-12-20, test fail trước; CI đủ trên máy) → `docs/4.37-audit11-fixes.md`
- [x] `4.38` Sửa lỗi audit lần 12 — bộ cài: HIGH 2, MEDIUM 8, LOW 10 (root không chạy tệp của thư mục nhà, SDK .NET, gói mới của shell khi cập nhật, `--repair --set`…) (2026-12-22) → `docs/4.38-audit12-fixes.md`
- [x] `4.43` `HIGH` Rà soát 4 bên trước v1.0.5 — phần bộ cài (hình nền, tệp home chép) (2026-12-31; cài sạch trên máy thật, cập nhật thật chưa kiểm chứng) → `docs/4.43-review-v105.md`
- [x] `4.42` `HIGH` Sửa lỗi công cụ của repo: `comments.js` treo và làm hỏng mã, git-guard bật hook của repo khác, clone trên Windows hỏng hook (2026-12-27, có test) → `docs/4.42-repo-tool-fixes.md`
- [x] `4.41` Phòng thảo luận nhiều agent (`scripts/agent-room`) và quy tắc nhiều phiên cùng làm một việc (2026-12-27, có test) → `docs/4.41-agent-room.md`
- [x] `4.40` Sửa lỗi audit lần 14 — phần Docker của bộ cài: HIGH 1, MEDIUM 6, LOW 3 (`--restore` gỡ được unit Docker và nói dữ liệu ở đâu, tệp đánh dấu là liên kết, chạy lại không báo sai, `docker-buildx`…) (2026-12-25, có test) → `docs/4.40-audit14-fixes.md`
- [x] `4.39` Sửa lỗi audit lần 13 — bộ cài: HIGH 5, MEDIUM 4, LOW 11 (`fstab` thiếu xuống dòng, kho git riêng ở `~/Pictures`, Docker bỏ chọn vẫn bật, `--restore` giữ phần đã sửa…) (2026-12-23, có test) → `docs/4.39-audit13-fixes.md`
- [x] `4.34` Sửa lỗi audit lần 8 — bộ cài (nút Cài đặt khoá, chương trình trong thư mục nhà trên TTY giữ vé sudo, PATH, .NET, Antigravity, fprintd luôn cài) (2026-12-15, test fail trước) → `docs/4.34-audit8-fixes.md`
- [x] `4.33` Sửa lỗi audit lần 7 — bộ cài `HIGH` (Claude báo ✓ khi tải lỗi, đầu đọc vân tay) + tag / Release `v1.0.0` (2026-12-15) → `docs/4.33-audit7-fixes.md`
