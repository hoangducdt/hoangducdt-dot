<div align="right">
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="CONTRIBUTING.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="CONTRIBUTING.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Đóng góp cho Hoàng Đức Dot

Cảm ơn bạn muốn góp sức. Tài liệu này nói cách dựng môi trường, chạy kiểm tra và gửi thay đổi. Shell
(bar, panel, Settings…) nằm ở repo riêng
[hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell); thay đổi về shell gửi ở đó.

## Dựng môi trường

Cần `git`, `nodejs` (chạy test), `shellcheck` và `qt6-declarative` (`qmllint`); thử giao diện đồ hoạ
cần thêm `quickshell` (bản repo).

```sh
git clone https://github.com/<tài-khoản-của-bạn>/hoangducdt-dot
cd hoangducdt-dot
./install.sh --list                                  # các phần
./install.sh --dry-run                               # chạy thử cả bộ cài, không đổi gì
./install.sh --tui --dry-run                         # giao diện chữ, chạy thử
DOT=$PWD DOT_INSTALLER_AUTOSTART=1 qs -p installer   # giao diện đồ hoạ trên phiên đang chạy (demo = dry-run)
```

**Không bao giờ chạy module thật trên máy đang dùng.** Thử cài thật trên máy ảo hoặc máy mới cài
CachyOS "No Desktop".

## Kiểm tra

```sh
node --test 'tests/*.test.js'                                           # engine + mọi module chạy --dry-run với lệnh giả, HOME cô lập
shellcheck -S warning install.sh engine/*.sh lib/*.sh modules/*.sh scripts/*.sh dev/*.sh .githooks/* home/.local/share/hoangducdt-dot/fetch/kitten
npx eslint .   # JavaScript (eslint.config.js; cài tạm: npm i --no-save eslint@9 @eslint/js@9 globals)
ruff check .   # Python (ruff.toml)
actionlint     # workflow GitHub Actions
/usr/lib/qt6/bin/qmllint installer/*.qml                                  # CI chỉ chặn lỗi cú pháp
scripts/smoke-installer.sh                                                  # cửa sổ cài đặt trong niri headless: mọi bước, nút Cài đặt chờ duyệt AUR
npx markdownlint-cli2 "**/*.md"                                           # cấu hình: .markdownlint-cli2.yaml
```

Chạy test bằng tài khoản thường (bộ cài từ chối chạy bằng root, CI cũng chạy như vậy). CI chạy đủ các
bước trên cho mọi pull request.

## Quy tắc

1. **Test trước, sửa đúng nguyên nhân gốc.** Viết test tái hiện lỗi (thấy nó fail) rồi mới sửa; không
   ẩn cảnh báo, không đoán.
2. **Mọi thay đổi hệ thống trong module đi qua `lib/common.sh`** (`as_root`, `run`, `pkg_install`,
   `pkg_remove_present`, `backup`, `root_write`, `root_append`, `link_home`) để `--dry-run` không đụng
   gì và mỗi thay đổi được ghi vào `manifest.tsv` cho `--restore`. Gỡ gói: so **đúng tên** (một gói
   `-bin` có thể "provides" tên khác).
3. **Mã tải từ Internet không được dùng vé sudo**: chạy qua `untrusted` (tách khỏi TTY), ghim phiên
   bản và kiểm tra sha256 khi có thể.
4. AUR helper là **paru** (không dùng yay); terminal duy nhất là **kitty**; shell là **fish**.
5. **Chuỗi hiển thị viết bằng tiếng Việt** qua `I18n.tr("…")` (QML) / `t "…"` (bash), kèm một dòng
   Việt⇥Anh⇥Trung trong `lib/i18n.tsv`. Header module mới cần `# title[en]/[zh]`, `# desc[en]/[zh]`,
   `# label[en]/[zh]` (test báo nếu thiếu). Phần có rủi ro ghi rõ trong `# warn:`.
6. Giao diện cài đặt theo style của shell (`installer/Ui.qml`).
7. **Không bao giờ đụng cấu hình thật trong test.** File trong `home/` là cấu hình chạy thật trên máy
   (symlink hoặc bản chép); kiểm tra niri bằng `niri validate -c` trên một bản sao.
8. **Thay đổi cấu trúc** (thư mục mới, module mới, luồng xử lý chính): cập nhật bảng tra trong
   `AGENTS.md` và sơ đồ luồng ở [docs/architecture.md](docs/architecture.md) trong cùng commit.
9. **Mỗi việc một mục**: thêm mục vào [ROADMAP.md](ROADMAP.md) và một file `docs/X.Y-tên.md` từ
   [docs/_TEMPLATE.md](docs/_TEMPLATE.md) (tối đa ~120 dòng; lớn hơn thì tách mục con). Xong việc thì
   ghi nhật ký vào file đó và đánh `[x]`.
10. Tài liệu, mã và danh sách gói chỉ viết về chính dự án.
11. **Tài liệu ba bản:** mọi tài liệu ở gốc repo (trừ `CHANGELOG.md`, `CREDITS.md`) và trong `docs/`, kể cả
    `ROADMAP.md`, có bản tiếng Việt (`X.md`, bản gốc), tiếng Anh (`X.En.md`) và tiếng Trung (`X.Zh.md`). Sửa một bản thì sửa cả ba trong cùng commit;
    `tests/translations.test.js` báo khi các bản lệch nhau.
12. **Không viết chú thích trong mã** (kể cả test, script, workflow): mã phải tự nói, lý do ghi ở tài liệu,
    commit hoặc tên test. `node .agentkit/tools/comments.js` liệt kê, `--fix` xoá; `tests/agent-kit.test.js` chặn.

## Commit

- Dòng tóm tắt ở thể mệnh lệnh, nói **làm gì**; phần thân nói **vì sao** (và cách đã kiểm tra nếu
  cần). Ví dụ: `fix(drives): skip a mount point already used in fstab`.
- Commit bằng danh tính git của chính bạn (`git config user.name` / `user.email`); không ghi tên hay
  email cụ thể vào repo.
- Mỗi commit một việc trọn vẹn: test và tài liệu đi cùng thay đổi.

## Pull request

1. Fork, tạo nhánh từ `main`.
2. Chạy đủ phần [Kiểm tra](#kiểm-tra); thay đổi bộ cài đồ hoạ thì đính kèm ảnh chụp màn hình; thay
   đổi module thì ghi rõ đã thử cài thật ở đâu (máy ảo, máy mới) hay chỉ `--dry-run`.
3. Mở pull request ở trạng thái sẵn sàng (không draft): mô tả vấn đề, cách sửa, cách đã kiểm tra, và
   mục ROADMAP liên quan.
4. CI phải xanh. Người review có thể yêu cầu thêm test hoặc tách thay đổi.

## Phát hành

1. Sửa nhỏ không cần audit; cần thì chỉ audit đúng phần vừa đổi. Sau đợt tính năng lớn, hoặc khi chủ dự án yêu cầu, chạy trọn audit (`docs/4.3-pre-release-audit.md`) ở cả hai repo, đủ điều kiện `READY`. Trang phát hành ghi rõ đã audit tới đâu.
2. `CHANGELOG.md`: đổi "Chưa phát hành" thành tên tag + ngày, mở lại mục "Chưa phát hành" trống.
3. Gắn **cùng một tag** (vd `v1.0.0`, nên ký: `git tag -s`) cho commit phát hành của **cả**
   `hoangducdt-dot` và `hoangducdt-sell`, rồi push tag. Bộ cài ở một tag tự cài shell đúng tag cùng tên
   (`modules/20-sell.sh`) — người cài theo tag không bao giờ chạy mã mới nhất trên nhánh.

## Hỏi đáp

Câu hỏi, ý tưởng, khoe cấu hình: [Discussions](https://github.com/hoangducdt/hoangducdt-dot/discussions). Báo lỗi và đề xuất cụ thể: mở [issue trên GitHub](https://github.com/hoangducdt/hoangducdt-dot/issues)
(đính kèm `~/.local/state/hoangducdt-dot/logs/install-latest.log` sau khi xoá thông tin riêng). Lỗi bảo mật **không** mở issue
công khai — xem [SECURITY.md](SECURITY.md).

Tham gia dự án là đồng ý theo quy tắc ứng xử: [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

Khi đóng góp, bạn đồng ý để thay đổi được phát hành theo giấy phép MIT của dự án.
