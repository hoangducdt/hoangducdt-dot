# Dừng giữa chừng và làm tiếp

## Khi nào dừng

Ngữ cảnh ≥ 90 %, hạn mức ngắn hạn ≥ 95 % hoặc hạn mức tuần ≥ 98 % (theo số đo, không đoán): dừng, chỉ làm phần bàn giao. Gần ngưỡng thì không mở việc tốn nhiều token.

## Trước khi dừng

1. Thay nội dung phần **"▶ LÀM TIẾP TỪ ĐÂY"** ở đầu tệp mục (không chồng thêm):
   - đã xong gì · đang dở ở đâu, tệp nào sửa dở
   - tiến trình đang chạy: lệnh, PID, tệp kết quả, cách dựng lại nếu mất
   - **lệnh của bước kế tiếp**, rồi các bước sau theo thứ tự
2. Commit cả việc dở, ghi "đang làm". Cập nhật dòng của mục trong `ROADMAP.md`.
3. Kết thúc bằng một prompt trong khối mã để phiên mới, công cụ nào cũng được, dán vào là làm tiếp: mục, tệp cần đọc, bước kế, lệnh kiểm, tiến trình đang chạy.

## Mở phiên làm tiếp

Đọc "▶ LÀM TIẾP TỪ ĐÂY" của đúng mục đó, kiểm tiến trình và tệp kết quả còn không, rồi mới chạy tiếp. Tệp mục là nguồn bàn giao duy nhất, không dựa vào bộ nhớ riêng của một công cụ.
