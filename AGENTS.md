# AGENTS.md — quy tắc của hoangducdt-dot

Nguồn quy tắc duy nhất cho Claude Code, Codex và Antigravity. Giữ dưới 12 KB: chỉ điều đúng cho mọi yêu cầu, chi tiết ở `docs/`.

## Dự án này

Dotfiles và bộ cài cả hệ thống: CachyOS "No Desktop" → niri + shell Hoàng Đức Sell. Shell `hoangducdt-sell` là repo riêng, bộ cài clone từ GitHub nên bản cài sạch chỉ có những gì đã push. Ở đây chỉ kiểm phần giao tiếp với nó (`scripts/install.sh`, bảng màu, phím tắt, id bước tiếp theo); quy tắc và roadmap hai repo tách riêng.

| Việc | Lệnh |
| --- | --- |
| Test (module chạy `--dry-run`, HOME cô lập) | `node --test 'tests/*.test.js'` |
| Tài liệu / chú thích | `node .agentkit/tools/docs-check.js` / `node .agentkit/tools/comments.js` |
| Code scanning trên máy, trước khi đẩy | `scripts/codeql.sh` |
| Thử giao diện cài (dry-run) | `DOT=$PWD DOT_INSTALLER_AUTOSTART=1 qs -p installer` |
| Kiểm cấu hình niri, trên bản sao | `niri validate -c <tệp>` |

Đủ bước CI: `.github/workflows/ci.yml`. Bấm gõ thử giao diện bằng `dev/vinput-build.sh` và `grim`, thử cả `install.sh` không đụng máy: `docs/4.5-real-install.md` mục 6.

Luồng: `install.sh` cài phần tối thiểu, mở `installer/` trong cage, nhận lựa chọn qua FIFO `select`, chạy `engine/run.sh --run ids`, đẩy dòng `@log` `@module` `@progress` `@done` ra FIFO `events`. Giao diện không lên trong 15 giây thì dùng `lib/tui.sh`.

### Bắt buộc riêng

- **Ngôn ngữ trả lời** theo tin nhắn người dùng (Việt, Anh, Trung; lẫn nhiều thứ tiếng thì theo phần lớn). Ngắn gọn.
- **Tài liệu ba bản:** mọi `.md` ở gốc và trong `docs/` có `X.md` (Việt, bản gốc), `X.En.md`, `X.Zh.md`, đầu tệp có khối chuyển ngôn ngữ. Sửa một bản thì sửa cả ba trong cùng commit: cùng mục, bảng, khối lệnh, liên kết đúng ngôn ngữ. Test chỉ bắt lệch cấu trúc, câu chữ phải tự đối chiếu. Khi làm việc chỉ đọc bản Việt. Một bản: `AGENTS.md`, `CLAUDE.md`, `CHANGELOG.md`.
- **Không chạy module thật** trên máy đang dùng; thử bộ cài thật trên máy ảo.
- **Mọi thay đổi hệ thống trong module đi qua `lib/common.sh`** (`as_root`, `run`, `pkg_install`, `pkg_remove_present`, `backup`, `link_home`) để `--dry-run` không đụng gì. Gỡ gói so đúng tên.
- AUR helper là **paru**, terminal duy nhất **kitty**, shell **fish**.
- **Chuỗi hiển thị** viết tiếng Việt qua `I18n.tr("…")` (QML) / `t "…"` (bash), kèm dòng Việt⇥Anh⇥Trung trong `lib/i18n.tsv`. Module mới cần `# title`, `# desc`, `# label` bản `[en]`, `[zh]`. Giao diện cài theo style của shell (`installer/Ui.qml`).
- **Xong mục:** ghi nhật ký ở tệp mục, đánh `[x]`, chuyển dòng từ `ROADMAP.md` sang `docs/DONE.md` (ba bản). Không đọc `docs/DONE.md` khi làm việc mới.
- `home/` là cấu hình chạy thật trên máy (symlink): sửa cẩn thận.
- Không nêu tên dự án tham khảo ở bất cứ đâu trong repo.
- **Mở phiên bằng công cụ không phải Claude Code:** chạy `node .agentkit/tools/git-guard.js session` trước commit đầu tiên.
- **Audit** chỉ khi người dùng bảo; nhắc họ sau mỗi đợt tính năng lớn và trước mỗi lần phát hành. Bảng kiểm của dự án là toàn văn `docs/4.3-pre-release-audit.md` (thay cho `docs/arch/audit-checklist.md` mà bộ mẫu nhắc tới), gồm cả phần giao tiếp với shell; chạy thật thì đo ít nhất 10 phút và chụp `grim`; không khởi động lại shell trong lúc audit.

## Bảng tra

Yêu cầu chạm nhiều dòng thì đọc tệp của **mọi** dòng đó. Cách viết: `.agentkit/docs/docs-rules.md`.

| Mảng | Từ khóa | Mã nguồn | Đọc trước |
| --- | --- | --- | --- |
| engine | engine, run.sh, tiến độ, log, dòng @, FIFO | `engine/` | `docs/1.4-engine-errors.md` `docs/5.5-reliability.md` |
| lib | common.sh, symlink, sao lưu, manifest, restore, uninstall | `lib/` | `docs/1.1-core-utils.md` `docs/1.3-symlink-rollback.md` |
| module | module, gói cài, ổ đĩa, mạng, Ollama | `modules/` `packages/` `seed/` | `docs/1.1-core-utils.md` `docs/1.6-risky-modules.md` |
| giao-dien | giao diện cài, trang Tóm tắt, TUI, QML, bản dịch | `installer/` `install.sh` | `docs/1.2-deps-check.md` `docs/4.10-keep-picks.md` |
| preflight | kiểm máy trước khi cài, CachyOS, limine, snapper | `lib/preflight.sh` | `docs/4.18-preflight-system.md` |
| plan | --plan, thay đổi trên hệ thống | `lib/plan.sh` | `docs/4.26-system-changes-plan.md` |
| cap-nhat | --update, --rollback, tự quay lại | `lib/update.sh` | `docs/5.1-update-rollback.md` |
| doctor | --doctor, kiểm sức khỏe | `lib/doctor.sh` | `docs/5.2-doctor.md` |
| report | --report, --config, máy in, nắp laptop, sao chép thông tin máy | `lib/report.sh` `lib/config.sh` | `docs/5.6-installer-extras.md` |
| quyen | sudo, root, trust, mã tải về, untrusted | `lib/trust.sh` `lib/rootpaths.sh` | `docs/1.5-supply-chain.md` `docs/4.7-hardening.md` |
| aur | AUR, PKGBUILD, paru, duyệt gói | `scripts/` | `docs/4.20-aur-review.md` `docs/4.15-aur-no-sudo-ticket.md` |
| quickshell | Quickshell, Qt, QS_BUILD, QS_PIN, build lại | `modules/20-sell.sh` | `docs/4.25-quickshell-build-choice.md` `docs/4.21-quickshell-pin.md` |
| dang-nhap | màn đăng nhập, SDDM, tty | `modules/40-login.sh` `lib/loginscreen.sh` | `docs/5.15-sell-login-screen.md` `docs/4.23-sddm-tty-fallback.md` |
| onedrive | OneDrive | `modules/76-onedrive.sh` `lib/clouddrive.sh` | `docs/5.11-sell-onedrive.md` |
| gdrive | Google Drive | `modules/78-gdrive.sh` `lib/clouddrive.sh` | `modules/78-gdrive.sh` |
| docker | Docker, thư mục dữ liệu | `modules/73-docker.sh` | `docs/5.12-docker-part.md` |
| gpu | GPU, NVIDIA, AMD, màn hình, tỉ lệ | `modules/15-gpu.sh` `lib/detect.sh` | `docs/2.3-display-gpu.md` |
| niri | niri, phím tắt, autostart, portal, bộ gõ, fish, kitty | `home/` | `docs/2.1-niri-base.md` `docs/2.2-session-services.md` |
| may-ao | máy ảo, cài thật, bấm gõ thử, vinput | `dev/` | `docs/4.5-real-install.md` |
| test-ci | test, CI, ghim action, CodeQL | `tests/` `.github/workflows/` | `docs/4.4-ci-pinning.md` |
| git-guard | hook, tác giả commit, danh tính git | `.claude/` `.githooks/` | `.agentkit/docs/git-guard.md` |
| agent | quy tắc, phòng thảo luận, bộ mẫu, CI, PR | `.agentkit/` `.github/` | `AGENTS.md` |
| docs | tài liệu, roadmap, ba ngôn ngữ, sơ đồ, kiến trúc | `docs/` | `.agentkit/docs/docs-rules.md` |

<!-- agentkit:core:start -->
## Quy tắc chung

Mục tiêu: chất lượng tốt nhất, tốn ít token nhất. Phần riêng của dự án nằm ngoài khối này; chỗ nào khắt khe hơn thì theo chỗ đó. Máy có `AGENTS.local.md` thì đọc ngay đầu phiên.

### Tìm tài liệu: đúng một đường vào

| Bạn có | Làm |
| --- | --- |
| Mã mục (`12`, `2.1`) | `ls docs/NN-*`; viết cả dấu gạch (`2.1` → `2.1-*`). Mở tệp mục, rồi **đủ** các tài liệu nêu ở đầu tệp đó. Chỉ có số mà không rõ mảng: tra số đó trong `ROADMAP.md`, trùng nhiều mảng thì hỏi lại |
| Tên tính năng, lỗi, thư mục mã | Dò **Bảng tra** ở trên, mở ngay các tệp "Đọc trước" của mọi dòng khớp. Dòng trỏ tới bảng con (`…/INDEX.md`): cùng lượt đó chạy `grep -iF -e "<từ khóa 1>" -e "<từ khóa 2>" <bảng con>`, lượt sau đọc đủ tệp nó chỉ |
| "Làm gì tiếp?" | `ROADMAP.md` → mục mức cao nhất còn mở |

- Đọc trọn các tệp bắt buộc trong **một lượt**, mỗi tệp một lệnh đọc riêng chạy song song, kèm luôn lệnh tìm mã liên quan; không gộp tệp lớn vào một `cat` (đầu ra bị cắt), không chỉ tìm vài dòng. Sau đó tối đa một tệp con và một tệp mục. Không liệt kê hay quét cả `docs/`, không đọc tệp khác "để tham khảo".
- Không dòng nào khớp thì tìm trong mã, xong thì thêm dòng còn thiếu. Nhiều dòng khớp mà yêu cầu không rõ thì hỏi lại.
- `docs/architecture.md` chỉ mở khi cần hiểu quan hệ giữa các mảng. Mục đã xong chỉ mở khi cần sự thật đã kiểm chứng.
- Tài liệu lệch mã: tin mã, sửa tài liệu ngay trong lượt đó.

### Gặp việc này thì đọc thêm

| Khi | Đọc |
| --- | --- |
| Ngữ cảnh ≥ 90 %, hạn mức 5 giờ ≥ 95 % hay tuần ≥ 98 %; dừng giữa chừng; mở phiên làm tiếp | `.agentkit/docs/handoff.md` |
| Thêm, tách, chuyển tài liệu hoặc mục roadmap | `.agentkit/docs/docs-rules.md` |
| Giao việc hay hỏi ý agent khác; bế tắc sau ~3 hướng thử; quyết định thiết kế lớn | `.agentkit/docs/delegate.md` |
| Người dùng bảo mở phòng, nhiều bên cùng bàn | `.agentkit/docs/agent-room.md` |
| Trước khi phát hành, sau đợt tính năng lớn | `.agentkit/docs/audit.md` |
| Hook git từ chối commit / push; máy mới | `.agentkit/docs/git-guard.md` |
| Mở hoặc cập nhật PR | `.github/pull_request_template.md` |

### Luôn đúng, mọi việc

1. **Không đoán.** Đọc mã trước khi sửa; điều chưa chạy thật thì ghi "chưa kiểm chứng". Báo đúng kết quả: test đỏ thì nói đỏ, bỏ bước nào thì nói bước đó.
2. **Dữ liệu người dùng:** thử trên bản sao. Ghi đè, xóa, sửa tệp thật: xem nội dung và sao lưu trước, sửa trực tiếp thì hỏi trước.
3. **Bí mật:** không ghi khóa, mật khẩu, token ra tệp, log, commit, tin nhắn hay dịch vụ ngoài.
4. **Không cá nhân hóa repo:** đường dẫn máy, phần cứng, tài khoản, sở thích riêng chỉ nằm ở `AGENTS.local.md` (gitignore).
5. **Lỗi:** viết test tái hiện, thấy nó đỏ, sửa đúng nguyên nhân gốc, giữ test. Logic thuần mới phải có test.
6. Build, lint, test 0 lỗi, 0 cảnh báo mới; không ẩn cảnh báo.
7. Đúng phạm vi: lỗi trong phần đang sửa thì sửa luôn, ngoài phạm vi thì ghi vào roadmap. Tìm hàm có sẵn trước khi viết mới.
8. Không viết chú thích trong mã, trừ dòng công cụ đọc và `TODO`. Kiểm: `node .agentkit/tools/comments.js`.
9. Dựng tạm (worktree, bản build, thư mục thử) thì dọn ngay khi xong.

### Commit

- Xong phần nào commit phần đó: mã, test, tài liệu, dòng roadmap trong cùng một commit. Cuối lượt không còn thay đổi chưa commit.
- **Push chỉ khi người dùng bảo**, sau khi chạy trên máy đủ mọi bước của CI.
- Tác giả là người dùng, theo `git config` của máy, email noreply. Danh tính trống hoặc là của công cụ AI thì **dừng, chưa commit**: lấy từ tài khoản GitHub đang liên kết, không được thì hỏi. Không `--author`, không `--no-verify`, không dòng ghi công công cụ AI. Không lách hook.
<!-- agentkit:core:end -->
