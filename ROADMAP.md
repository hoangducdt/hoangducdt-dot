<div align="right">
  <a href="ROADMAP.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="ROADMAP.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="ROADMAP.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# PROJECT ROADMAP — hoangducdt-dot (dotfiles + bộ cài)

> - Cách làm việc, cách đọc tài liệu, giới hạn kích thước: `AGENTS.md`. Mẫu mục mới: `docs/_TEMPLATE.md`.
> - `[ ]` là chưa xong. Xong và đã kiểm thử thì đánh `[x]` và chuyển dòng sang `docs/DONE.md`; nhật ký ở tệp của mục.
> - Nhãn `CRITICAL`/`HIGH`/`MEDIUM`/`LOW` theo `docs/4.3-pre-release-audit.md`; làm từ cao xuống thấp. Không đánh lại số mục cũ.

---

## 1. Kiến trúc lõi & Cài đặt hệ thống (Shell / Installer)

- [ ] `5.15` `HIGH` Màn đăng nhập của Sell thay SDDM (đã thử máy ảo và máy thật; còn phát hành) → `docs/5.15-sell-login-screen.md`
- [ ] `5.14` `LOW` Giao diện app Qt: so `gtk3`, `xdgdesktopportal`, `qt6ct` để hộp chọn tệp của Sell hiện cả trong app Qt → `docs/5.14-qt-platform-theme.md`
- [ ] `4.44` `LOW` Áp bộ mẫu agent-kit (còn gỡ git-guard cũ) → `docs/4.44-agent-kit.md`

## 2. Cấu hình Niri & Wayland Session (Dotfiles)

- *(không có việc đang mở — đã xong: `docs/DONE.md`)*

## 3. Giao diện Quickshell (Shell UI & Modules)

- *(không có việc đang mở — đã xong: `docs/DONE.md`)*

## 4. Sửa lỗi audit

- *(không có việc đang mở — đã xong: `docs/DONE.md`)*

## 5. Tối ưu & Kiểm định trước Release

- *(audit `4.3` / lần 6 (sửa phần shell + chung: `4.30*`) + reset lịch sử `4.3.1` (đã xong, ở shell): `../hoangducdt-sell/ROADMAP.md`)*
