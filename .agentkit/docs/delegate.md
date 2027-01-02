# Giao việc và hỏi ý agent khác

## 1. Gọi agent khác trên máy

| Agent | Có dùng được không | Chạy một lượt (prompt để ở tệp) |
| --- | --- | --- |
| Claude Code | `claude auth status` | `claude -p --permission-mode plan < prompt.md > ket-qua.txt` |
| Codex | `codex login status` | `codex exec -s read-only -C <repo> -o ket-qua.txt - < prompt.md` |
| Antigravity | `agy` có trong PATH | `agy -p "$(cat prompt.md)" --sandbox --mode plan > ket-qua.txt` |

Cho sửa tệp thì đổi sang `acceptEdits`, `workspace-write`, `accept-edits`. `AGENTS.local.md` ghi cờ khác thì theo nó.

Kiểm hạn mức trước: `node .agentkit/tools/ai-quota/ai-quota.js claude|codex|agy`. Mã thoát 0 gọi được, 3 hết hạn mức, 2 không rõ (chỉ giao việc nhỏ).

- Giao việc ít tư duy nhưng đủ lớn: quét nhiều tệp, tóm tắt log dài, soát một diff. Vài lệnh là xong thì tự làm.
- Antigravity chia hạn mức theo nhóm model: chỉ dùng `--model` thuộc nhóm lệnh kiểm báo còn dùng được.
- Agent được gọi bị lỗi hay hết hạn mức thì thử agent còn lại, rồi mới tới agent phụ dùng model rẻ của chính công cụ đang chạy.
- Không giao chẩn đoán khó, thiết kế, bảo mật.
- Prompt tự đủ: mục tiêu, đúng tệp cần đọc, dạng kết quả, giới hạn, và câu "không commit, không push, không gọi agent khác".
- Mặc định chỉ đọc. Bên giao chịu trách nhiệm: tự đọc diff, build, test, commit.
- Chạy song song thì mỗi bên một worktree, không hai bên sửa cùng một tệp; tệp roadmap dùng chung chỉ bên điều phối cập nhật.

## 2. Bế tắc, quyết định thiết kế lớn

Thử ~3 hướng hoặc ~30 phút chưa ra nguyên nhân thì dừng. Giao một agent độc lập, mức suy luận bằng hoặc cao hơn, prompt gồm: triệu chứng, cách tái hiện, điều đã thử và đã bác, tệp liên quan, giới hạn. Kết quả cần là nguyên nhân gốc kèm bằng chứng, hoặc "không tìm ra" kèm hướng còn lại.

Máy còn agent khác dùng được thì hỏi thêm **tất cả**, song song, chỉ đọc; quyết định thiết kế lớn hoặc người dùng muốn nhiều ý kiến cũng làm vậy. Gửi **cùng một prompt, không kèm giả thuyết của mình**. Chỗ lệch nhau thì kiểm bằng mã hoặc tài liệu gốc, không theo số đông. Vẫn không ra thì ghi vào tệp mục rồi chuyển việc hoặc hỏi người dùng.
