<div align="right">
  <a href="architecture.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="architecture.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="architecture.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Kiến trúc — hoangducdt-dot

Luồng chạy của bộ cài. Tìm tài liệu hay thư mục mã: bảng tra trong `AGENTS.md`.
Shell: `../hoangducdt-sell` (repo độc lập, được cài bởi `modules/20-sell.sh`; test ở đây chỉ kiểm phần giao tiếp với nó).

## Luồng cài đặt

```mermaid
flowchart TD
    A["Người dùng chạy install.sh trên TTY"] --> B["sudo -v, giữ phiên sudo"]
    B --> SEAL["lib/trust.sh dot_seal: chép bộ cài vào /run (chỉ root ghi), chạy tiếp từ đó; mã tải về chạy qua untrusted / ugit"]
    SEAL --> PF["lib/preflight.sh: có mạng? máy, hệ đích (CachyOS, niri ≥ 26.04)? máy đã có desktop?"]
    PF -->|"có dòng ✗"| STOP["dừng, chưa cài gì"]
    PF --> C["pacman -Syu + phần tối thiểu: cage, quickshell, phông, paru"]
    C --> D{"Giao diện lên trong 15 s?"}
    D -->|có| E["installer/ trong cage: chọn module + tuỳ chọn"]
    BR["install.sh gắn tạm ổ chưa gắn (chỉ đọc, $RUN/drives)"] -->|"drives.list"| E
    E -->|"drives.js: chỗ tạm ≠ đã gắn; thư mục trên ổ không gắn → chặn Cài"| E
    D -->|không| F["lib/tui.sh: chọn bằng văn bản"]
    AQ["lần đầu: hỏi duyệt PKGBUILD AUR? (TTY) → aur-review.sh"] --> F
    AR["AurReview.qml (Tóm tắt): aur-review.sh --gui-list/fetch/show/approve"] -->|"Đọc · Duyệt"| E
    PLAN["engine/run.sh --plan → lib/plan.sh: tệp, dịch vụ, nhóm… sẽ đổi"] -->|"ô Thay đổi trên hệ thống"| E
    PLAN --> F
    E -->|FIFO select| G["engine/run.sh --run ids"]
    F --> G
    CFG["config.env + lib/config.sh"] --> G
    DET["lib/detect.sh: GPU, laptop/desktop"] --> G
    G --> H["modules/NN-*.sh theo thứ tự số"]
    H --> COM["lib/common.sh: as_root, pkg_install, backup, link_home"]
    PK["packages/*.txt"] --> COM
    REV["install.sh --aur-review / trang Tóm tắt: aur-approved.tsv"] -->|"AUR_REVIEW=yes: chỉ build gói đã duyệt"| COM
    COM -->|"--dry-run: chỉ in"| LOG
    COM --> SYS["Hệ thống: gói pacman/paru, dịch vụ systemd, màn đăng nhập của Sell, fstab, DNS"]
    COM --> HOME["~ : symlink từ home/ (home.copy: chép), bản cũ sao lưu"]
    COM --> MAN["$BACKUP/manifest.tsv"]
    MAN -->|"install.sh --restore / --uninstall"| RST["scripts/restore.sh: hoàn tác"]
    UPD["install.sh --update → lib/update.sh: snapshot → sell,home → chạy thử shell"] -->|"shell không lên / --rollback"| RST
    COM --> SELL["../hoangducdt-sell: shell qs -c hoangducdt"]
    H -->|"stdout → tee ~/.local/state/hoangducdt-dot/logs → lines: dòng vẽ lại → @status"| LOG["FIFO events → installer/ hiển thị · logs (~/.local/state/hoangducdt-dot)"]
    G -->|"@done ok/fail"| LOG
```
