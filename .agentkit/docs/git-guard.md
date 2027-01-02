# Kiểm danh tính Git

Hook chặn commit và push đứng tên công cụ AI, dùng email cá nhân, có dòng ghi công AI, hoặc đi đường vòng qua hook.

- **Bật trên máy mới:** `node .agentkit/tools/git-guard.js session` (Claude Code tự chạy khi mở phiên). Lệnh đặt `core.hooksPath` của repo thành `.agentkit/hooks`.
- **Repo đã có hook riêng:** hook không tự bật. Gọi `.agentkit/hooks/<tên>` từ hook hiện có, đủ mọi tên trong `.agentkit/hooks/`; thiếu tên nào thì vẫn bị báo.
- **Danh tính trống hoặc là của công cụ AI:** lấy từ tài khoản GitHub đang liên kết (`gh api user`), rồi đặt trong repo:
  `git config user.name "<tên>"` và `git config user.email "<id>+<login>@users.noreply.github.com"`. Không lấy được thì hỏi người dùng.
- **Ngoại lệ** chỉ người dùng tự chạy: `git config gitguard.allowEmail true` (email cá nhân), `git config gitguard.allowClaudeAuthor true` (danh tính công cụ AI).
- **CI** `.github/workflows/identity.yml` kiểm lại trên GitHub, vì hook trên máy có thể bị tắt.

Bị từ chối thì sửa đúng điều thông báo nêu. Không đổi `core.hooksPath`, không dùng `--no-verify`, không sửa hook để qua.
