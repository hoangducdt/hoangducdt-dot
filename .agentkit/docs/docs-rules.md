# Viết và sắp xếp tài liệu

## Mỗi thông tin đúng một chỗ

| Tệp | Giữ gì | Trần |
| --- | --- | --- |
| `AGENTS.md` | điều đúng cho mọi yêu cầu, bảng tra gốc | 12 KB |
| `docs/arch/<mảng>/INDEX.md` (bảng con) | bảng tra của một mảng: mảng, từ khóa, mã nguồn, đọc trước | 6 KB, mỗi dòng 250 byte |
| `docs/arch/<mảng>/README.md` (điểm vào) | quy tắc bắt buộc của mảng, bảng trỏ tới tệp con | 10 KB |
| `docs/arch/<mảng>/<chủ đề>.md` | hành vi **hiện tại** | 15 KB |
| `docs/NN-<tên>.md` | việc còn lại, số đo và ngày | 120 dòng, 15 KB |
| `docs/NN-<tên>.md` | mục đã xong, điều đã kiểm chứng, bẫy | như trên |
| `docs/architecture.md` | sơ đồ luồng dữ liệu, chỉ đọc khi cần | 10 KB |

Tầng dưới trỏ lên, không chép lại. Lịch sử thay đổi đã có `git log`. Ngưỡng và ngoại lệ đặt ở khóa `docs` của `.agentkit.json`; ngoại lệ (`oversize`) chỉ được nhỏ đi.

## Bảng tra

Bảng gốc nằm ở mục "Bảng tra" của `AGENTS.md`, nên agent thấy ngay mà không tốn lượt nào để tra.

- Một dòng một mảng: `| mã | từ khóa | mã nguồn | đọc trước |`. Đường dẫn đặt trong dấu nháy ngược.
- Từ khóa là chữ **người dùng hay viết** (tính năng, triệu chứng, tên gọi khác), không phải tên lớp.
- Một mảng có nhiều chủ đề (engine, game, dịch vụ) thì đặt bảng con ở `docs/arch/<mảng>/INDEX.md`, cùng bốn cột. Dòng của mảng ở bảng gốc trỏ tới điểm vào và bảng con; dòng của bảng con trỏ thẳng tới điểm vào và đúng tệp con.
- Mỗi lần tra hụt thì thêm từ khóa đó và một truy vấn mẫu vào `docs.queries` của `.agentkit.json`.
- Thêm thư mục mã mới thì thêm dòng cùng commit.

## Mục roadmap

- Số đánh riêng từng mảng (repo để mục phẳng thì chung cả repo), mục con `NN.M`; không đánh lại số cũ. Mẫu: `docs/_TEMPLATE.md`.
- Một mục tiêu một tệp. Quá ngưỡng, quá 3 tệp mã hoặc quá 2 phần logic độc lập thì tách mục con trước khi viết tiếp.
- Tách riêng kết quả đo và nhật ký thử nghiệm khỏi phần việc đang làm, để phiên sau không phải đọc.
- Mỗi mục một dòng ở `ROADMAP.md`, kèm mức `CRITICAL` / `HIGH` / `MEDIUM` / `LOW`; làm từ cao xuống.
- Xong một phần: sửa tệp mục và cột "Còn lại" của dòng đó trong cùng commit.
- Xong cả mục: đánh `[x]` kèm ngày và số đo, ghi cách đã kiểm và bẫy, chuyển thành `docs/NN-<tên>.md`, xóa dòng ở `ROADMAP.md`. Tất cả trong commit của việc cuối.

Đổi tên hay chuyển tệp thì sửa mọi liên kết tới nó. Kiểm: `node .agentkit/tools/docs-check.js`.
