<div align="right">
  <a href="architecture.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="architecture.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="architecture.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Kiến trúc — hoangducdt-dot

Bản đồ để tìm file: tra sơ đồ này trước, chỉ mở đúng thư mục/file cần thiết (không quét cả repo).
Shell: `../hoangducdt-sell` (repo độc lập, được cài bởi `modules/20-sell.sh`; test ở đây chỉ kiểm phần giao tiếp với nó).

## Sơ đồ 1 — Cấu trúc & module chính

```mermaid
mindmap
  root((hoangducdt-dot))
    install.sh
      sudo -v · bản sao chỉ root ghi trong /run – lib/trust.sh · preflight mạng/desktop
      cage + installer/ hoặc lib/tui.sh
      --update – lib/update.sh: xem trước, thử shell, tự quay lại · --rollback · --restore · --doctor – lib/doctor.sh, chỉ đọc
      --resume · --repair · --config · --report – lib/report.sh · --uninstall – lib/uninstall.sh · --version · flock
      --aur-review – scripts/aur-review.sh: duyệt PKGBUILD, mã băm · chữ: hỏi lần đầu · --gui-*: trang Tóm tắt
      --plan – lib/plan.sh: danh sách thay đổi trên hệ thống, không đổi gì
    installer/
      shell.qml · wizard.js · Ui.qml · I18n · AurReview duyệt PKGBUILD
      OptionField dir/dirs · FolderPicker
      drives.js ổ tạm · thư mục hợp lệ · appicons.js icon chip phần mềm
      events.js đọc dòng @… · trạng thái
    engine/run.sh
      --list · --run · --dry-run · --resume-list
      snapshot snapper · gói trước/sau · last-run · thời gian từng phần
      dòng @log @module @progress @status @done
    lib/
      common.sh run · backup · link_home · manifest · plan
      preflight.sh – mạng, máy, hệ đích CachyOS + niri · untrusted · soft_fail
      redact.sh · uiscale.sh · dur.sh · qshook.sh
      detect.sh GPU · máy
      clouddrive.sh – OneDrive, Google Drive của shell: gói, build, thư mục, dịch vụ
      config.sh · i18n.sh · tui.sh
      dns.tsv · i18n.tsv
    modules/NN-*.sh
      08 ngôn ngữ · 10 lõi · 15 GPU · 20 sell – QS_BUILD bản phát hành / quickshell-git
      30 home · 35 style · 40 login – helper root /usr/lib/hoangducdt · 45 bộ gõ
      50 apps · 55 game · 56 đèn RGB · 60 dev
      70 mạng · 71 kdeconnect · 72 ổ · 75 steam · 76 onedrive · 77 sao lưu · 78 gdrive
      80 ollama · 81 claude · 82 codex · 83 antigravity · 85 hình nền · 90 dịch vụ · 92 máy in · 93 laptop · 94 vân tay · 96 secure boot
    packages/*.txt
      core · apps · dev · gaming
      amd · intel · nvidia · remove
    home/.config
      niri · kitty · fish – functions/fastfetch.fish · starship
      fcitx5 · gtk · fastfetch · mimeapps
    khác
      home.copy chép · home.local riêng máy
      scripts/restore.sh · aur-build.sh – gói AUR của shell · quickshell-qt-check – hook pacman → service tự build lại + rebuild-quickshell · git-guard + .githooks/ · mdns-peer-test · seed · tests · docs · dev/vinput – chuột + phím ảo · agent-room – phòng thảo luận nhiều agent
```

## Sơ đồ 2 — Luồng cài đặt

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
