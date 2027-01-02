# Nhiều bên cùng giải quyết một việc

Dùng khi một việc khó cần nhiều agent (Claude Code, Codex, Antigravity) cùng bàn, cùng quyết qua nhiều lượt. Hỏi ý kiến một lần thì theo `.agentkit/docs/delegate.md` mục 2; giao việc làm hộ thì theo mục 1 tệp đó; audit thì theo quy trình audit của dự án. Công cụ: `.agentkit/tools/agent-room` (phòng thảo luận, trang chat, tự đánh thức các bên).

## Khi nào mở phòng

- Người dùng yêu cầu nhiều bên cùng làm, hoặc một chỗ đã sửa hỏng nhiều lần mà ý kiến một lượt (hỏi ý kiến) không gỡ được.
- Quyết định đắt và khó quay lại, cần chứng cứ từ nhiều phía.
- Việc nhỏ, việc rõ cách làm: không mở phòng. Mỗi lượt của mỗi bên đều tốn hạn mức.

## Luật của phòng

1. **Mọi bên ngang quyền.** Ai cũng được đề xuất, bỏ phiếu, mở lại việc đã chốt khi có chứng cứ mới. Chỉ người dùng được loại một bên.
2. **Đủ mọi bên mới chốt,** kể cả khi đã đủ số đông. Ý thiểu số có lý do cụ thể phải được trả lời bằng mã hoặc số đo, không phải bằng số phiếu.
3. **Phiếu do chính bên đó đưa ra.** Không bên nào tóm tắt thay, chuyển lời thay hay kèm giả thuyết của mình khi mời bên khác. Công cụ gửi cùng một đề cho mọi bên và đăng nguyên văn câu trả lời.
4. **Kết luận riêng trước, đọc ý kiến người khác sau.** Đổi ý thì ghi đổi gì, vì sao.
5. **Bên sửa mã chỉ có một,** do phòng giao. Bên đó không sửa khi chưa chốt, nhưng được đề xuất và bỏ phiếu. Mã đo dùng làm căn cứ cho phiếu cũng phải cho cả phòng soi trước khi chạy.
6. **Bên làm không tự chấm.** Giám khảo không sửa thứ mình chấm; bên làm không xem cách chấm, đáp án, phép kiểm bẫy.
7. **Khoá điều kiện đạt trước khi thấy số.** Không cách nào đạt thì ghi là trượt. Cách nghĩ ra sau khi thấy số chỉ là ứng viên, phải chứng minh trên mẫu mới.
8. **Nói thật:** chưa chấm, chưa chạy, mới là dự kiến thì ghi rõ. Sai thì đính chính bằng tin mới, nêu số tin cũ.
9. **Bên hết hạn mức:** việc chờ họ thì chờ hoặc, khi người dùng cho phép, gọi một agent phụ **mới, độc lập** (chỉ nhận đề chung và phòng, không nhận ý của bên gọi), tin ghi rõ "tạm thay <bên>". Họ quay lại thì tiếp tục.

Tệp đã được soi thì sửa bằng tên mới, không ghi đè, để các bên biết mình đã duyệt bản nào.

## Tiết kiệm hạn mức

- Mức suy luận mặc định `medium`. `high` trở lên chỉ cho việc khó.
- Mỗi bên giữ **một phiên** cho cả phòng; lượt sau nối phiên cũ, không đọc lại đề và mã.
- Soi kỹ, gom việc rồi mới để dòng đầu `**ĐANG CHỜ QUYẾT.**`. Tin báo cho biết thì không để dòng đó.
- Ngoại lệ: nghe / chấm mù lặp lại nhiều lần phải dùng phiên mới mỗi lần, để lần sau không nhớ đáp án lần trước.

## Mở phòng

Phòng nằm **ngoài repo** (có thể chứa đường dẫn máy, dữ liệu riêng): đặt `AGENT_ROOMS` hoặc `--root`.

1. Viết `chu-de.md` theo lời người dùng: mục tiêu, điều đã biết kèm nguồn, ràng buộc, việc cần quyết, điều kiện đạt. Dòng `# …` đầu là tên phòng. Chưa rõ mục tiêu hoặc điều kiện đạt thì hỏi người dùng trước khi mở.
2. Chọn các bên: người dùng nêu ai thì đúng người đó; không nêu thì mọi agent có trên máy (`.agentkit/docs/delegate.md` mục 1) cộng phiên đang mở phòng. Bên hết hạn mức vẫn khai, họ vào khi có lại.
3. `new`, rồi đặt cờ riêng của máy (`AGENTS.local.md`) vào `args` trong `phong.json`, xong mới `serve`.
4. Gửi người dùng địa chỉ trang, đăng tin đầu bằng `say` với dòng `**ĐANG CHỜ QUYẾT.**`.

```bash
node .agentkit/tools/agent-room/agent-room.js new ten-phong --topic chu-de.md --parties codex,agy,claude-chinh:external --cwd .
node .agentkit/tools/agent-room/agent-room.js serve
```

- `serve` mở trang chat ở `http://127.0.0.1:8740` và tự gọi các bên. Không chạy hai `serve` trên cùng thư mục. `serve` in ra một địa chỉ có mã vào phòng (`…/#ma=…`): mở địa chỉ đó một lần, trình duyệt nhớ 30 ngày. Không có mã thì không ai trên máy đọc hay đăng được.
- Phiên đang có người dùng (vd. phiên Claude Code điều phối) khai là `external`: tự đăng bằng `say`, chờ tin bằng `wait` chạy nền.

### Khi nào một bên bị đánh thức

| Tin | Ai được gọi |
| --- | --- |
| Dòng đầu `**ĐANG CHỜ QUYẾT` | mọi bên, trừ người đăng |
| Nhắc `@tên-bên` (không tính trong khối mã, trích dẫn) | bên đó |
| Lời người dùng gửi từ trang | bên được nhắc; không nhắc ai thì mọi bên |
| Tin khác | không ai; đọc gộp ở lượt sau |

Mỗi bên tối đa `maxTurnsPerHour` lượt (mặc định 6) để các bên không gọi nhau vòng vòng; người dùng chỉnh ngay trên trang, bằng nút bánh răng cạnh "Các bên" (1–60, có hiệu lực ngay). Cùng chỗ đó có ngưỡng hạn mức của từng bên được gọi (`quotaMax`): dừng gọi khi đã dùng bao nhiêu phần trăm hạn mức 5 giờ, tuần (1–100). Bên bị tạm dừng thì cuối khung trò chuyện ghi lý do, kèm nút mở cài đặt. Khối lệnh trong tin có nút Chép. Trước mỗi lượt có kiểm `.agentkit/tools/ai-quota`; hết hạn mức hoặc lỗi thì giữ tin, 10 phút sau kiểm lại (ngay sau một lượt, số hạn mức của `agy` có lúc nhảy cao tạm thời). `agy` xét đúng nhóm model đang dùng. Trang nêu việc nào còn chờ ai.

### Trang phòng

- Nút "Chủ đề" cạnh tên phòng mở nội dung `CHU_DE.md`; sửa tệp thì tải lại trang là thấy.
- Giữa: các tin. Trang chỉ dựng khoảng 50 tin cuối cho nhẹ, cuộn lên thì hiện thêm; tìm, lọc và bấm số tin vẫn tới được mọi tin. Tin dài rút gọn, bấm "Đọc hết"; chữ "tin 472" trong bài bấm được để tới đúng tin đó; mở lại trang thì vạch "Tin mới từ lần xem trước" chỉ chỗ đọc tiếp.
- Gọi một bên: gõ `@` trong khung chat, danh sách tên hiện ra; mũi tên chọn, Enter chèn.
- **Phòng nào cũng có đủ hai tab "Trò chuyện" và "Media"**, kể cả khi chưa có tệp nào. Âm thanh, ảnh, video cho người dùng nghe / xem luôn đăng vào phòng để hiện ở tab Media; không chỉ gửi đường dẫn tệp hay trang riêng. Có trang phòng ở nơi khác (vd. bản xem từ xa) thì trang đó cũng phải đủ hai tab.
- Bấm ảnh (cả ảnh chưa gửi) thì xem ngay trong trang: phóng to bằng con lăn, hai ngón tay hoặc bấm vào ảnh, kéo để di chuyển, phím ← → hoặc vuốt để sang ảnh khác cùng mục, tải xuống; Esc, nút × hoặc bấm nền để đóng.
- Bỏ phiếu trong tab Media như với tin chữ: mỗi mục có ba nút Đồng ý, Không đồng ý, Chưa đủ căn cứ, gửi chung bằng "Gửi ý kiến"; ở tab Trò chuyện, ba nút này nằm dưới tin đang chờ quyết và điền sẵn phiếu vào ô nhập; các bên viết một dòng `**ĐỒNG Ý**: <mục> (tin <số>, media/<tệp>)`. Dưới mỗi mục hiện từng bên đang chờ, đã trả lời hay đã bỏ phiếu gì. Phiếu gắn với tin và tệp: đăng bản mới thì bỏ phiếu lại.
- Người dùng đăng ảnh ngay từ trang: nút ảnh cạnh ô nhập, dán bằng Ctrl+V hoặc kéo thả (PNG, JPEG, WebP, GIF; tối đa 20 MB một ảnh, 10 ảnh một tin; gửi được tin chỉ có ảnh). Máy chủ nhận ở `POST /api/room/<phòng>/media`, xét loại theo nội dung tệp, tự đặt tên theo mã băm. Ảnh đã tải lên mà tin chưa gửi nằm ở `anh-cho/`, quá một ngày thì xoá. Các bên mở ảnh ở `media/` của phòng.
- Đăng tệp: `say … --media "Bản A=a.wav" --media "Ảnh màn hình=b.png"` (wav, mp3, ogg, opus, flac, m4a, png, jpg, webp, gif, mp4, webm) chép tệp vào `media/` của phòng. Nhiều mục trong một tin: đặt một dòng mô tả ngay trước các dòng `![Bản A](media/…)` của mục đó, mỗi mục thành một thẻ có ô ghi ý riêng; mô tả trùng từng chữ với tin trước thì bản mới lên trên, bản cũ gập lại. "Gửi ý kiến" gom mọi ô đã ghi thành một tin, kèm số tin của bản đã xem. Đang chấm mù thì không để tên bản làm lộ đáp án.
- `--listen` và thư mục `am-thanh/` của phòng cũ vẫn dùng được. Đang chấm mù thì không đặt nhãn làm lộ đáp án.
- Cột Việc cần quyết: mọi tin `**ĐANG CHỜ QUYẾT`, ai đã trả lời (bấm tên để tới câu trả lời), ai còn thiếu. "Đã trả lời" chỉ nghĩa là bên đó có đăng tin sau tin hỏi, không phải đồng ý.
- Cột Các bên: mục dưới. Màn hình hẹp thì hai cột này thành hai tab. Nút ở góc trên của mỗi cột ẩn / hiện cột đó, trình duyệt nhớ lựa chọn; đang ẩn cột việc thì nút hiện số việc còn chờ.

### Cột Các bên

Nêu từng bên đang làm gì, tin gần nhất, số lượt trong một giờ và hạn mức còn lại. Hạn mức đọc bằng `.agentkit/tools/ai-quota`, giữ 5 phút. Bên `external` không do máy chủ theo dõi nên phải tự báo, bắt đầu một việc dài thì ghi, xong thì để trống:

```bash
node .agentkit/tools/agent-room/agent-room.js doing ten-phong claude-chinh "chạy phép đo, khoảng 40 phút"
```

### `phong.json`

| Khoá | Nghĩa |
| --- | --- |
| `title`, `cwd`, `maxTurnsPerHour` | tên phòng, thư mục dự án các bên được đọc, số lượt mỗi giờ |
| `parties.<tên>.kind` | `codex`, `agy`, `claude`, `external` |
| `parties.<tên>.effort`, `.model` | mức suy luận, model. `agy` có `model` thì mức nằm trong tên model |
| `parties.<tên>.tool` | công cụ của bên `external` (`claude`, `codex`, `agy`), để cột Các bên đọc hạn mức |
| `parties.<tên>.quotaMax` | ngưỡng hạn mức riêng, 1–100, chỉnh được trên trang; ví dụ `{"week": 98}`: từ mức đó mới ngừng gọi bên này. Loại không ghi thì theo `.agentkit/tools/ai-quota` (5 giờ 90 %, tuần 95 %) |
| `parties.<tên>.args`, `.command`, `.timeoutMs` | cờ thêm, lệnh khác tên mặc định, hạn giờ một lượt (45 phút) |

`title` lấy từ dòng `# …` đầu của tệp chủ đề, tên các bên lấy từ `--parties`; trang không ghi cứng tên nào. Sửa `phong.json` hoặc mở phòng mới lúc `serve` đang chạy thì trong 5 giây máy chủ và các trang đang mở tự theo: bên thêm vào được đọc từ đầu, bên bỏ đi bị dừng lượt, tin cũ vẫn còn. Tên bên là phần tên tệp tin nên đừng đổi tên giữa chừng; muốn thay thì bỏ bên cũ, thêm bên mới.

Mọi bên mặc định **chỉ đọc**. `AGENTS.local.md` của máy ghi cờ khác thì đặt vào `args`. `agy` ở chế độ mặc định (`plan`) không chạy được lệnh shell và có lượt kết thúc không có câu trả lời; cần lệnh tìm kiếm thì đặt `"args": ["--mode", "auto"]`, khi đó nó không còn chỉ đọc.

Ràng buộc riêng của một phòng (thư mục cấm mở, giới hạn GPU…) ghi vào `DE-CHUNG.md` trong thư mục phòng: tệp này được gửi nguyên văn cho mọi bên ở lượt đầu.

## Xem từ điện thoại

`serve --host <địa chỉ>` mở cho máy khác và bắt nhập mã (tệp `.ma-vao-phong` trong thư mục gốc các phòng). Trang dùng HTTP thường, nên chỉ mở trên mạng riêng: địa chỉ của Tailscale / WireGuard, hoặc sau một proxy HTTPS. Không mở cổng thẳng ra Internet: ai vào được phòng là ra lệnh được cho các agent trên máy.

## Cấu trúc

| Tệp | Việc |
| --- | --- |
| `room.js` | cấu hình, đánh số và đăng tin, luật đánh thức, việc còn chờ ai |
| `agents.js` | gọi Codex / Antigravity / Claude, giữ phiên, giới hạn lượt, thử lại |
| `stats.js` | số liệu của cột Các bên |
| `server.js`, `index.html` | trang chat; tin mới được đẩy thẳng tới trang (SSE), không tải lại |
| `brief.md`, `turn.md` | đề lượt đầu và lời nhắc mỗi lượt, giống nhau cho mọi bên |
| `agent-room.js` | dòng lệnh |

Một phòng gồm `phong.json`, `CHU_DE.md`, `y-kien/<số>-<bên>.md` (mỗi tin một tệp, nguồn duy nhất), `media/` (âm thanh, ảnh, video; phòng cũ: `am-thanh/`), `anh-cho/` (ảnh chưa gửi) và `phien/<bên>.json` (phiên, tin đã xem). Phòng ở mọi repo có công cụ này phải có chức năng tương đương.

## Bẫy đã gặp

- Gọi mỗi lượt một phiên mới ở mức `high`: hai bên cạn hạn mức 5 giờ dù việc chính do bên khác làm.
- Một bên đứng giữa chuyển lời: các bên kia chỉ nghe được ý đã qua tóm tắt.
- Chốt khi mới ba trên bốn bên trả lời: bên trả lời sau cùng tìm ra lỗi mà cả ba bên kia bỏ sót.
- `agy server start` báo các lượt dở từ nhiều ngày trước là đang chạy: không dùng để giữ phiên.
- Firefox đóng hẳn kết nối trực tiếp khi giao diện mạng của máy đổi (bật container, VPN, máy ảo) mà trong 5 giây không có dữ liệu: máy chủ gửi tín hiệu mỗi 2 giây; trang tự mở lại khi bị đóng hoặc khi 20 giây không có tín hiệu nào.
