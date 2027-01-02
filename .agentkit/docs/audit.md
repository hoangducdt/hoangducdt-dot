# Audit trước khi phát hành

Năm người soát **song song, độc lập, chỉ đọc**. Không sửa repo trong lúc audit. Chia cho các agent có trên máy (`delegate.md` mục 1), không dồn vào một; vai trò suy luận sâu nhất giao model mạnh nhất còn hạn mức.

| Vai trò | Mức | Soát gì |
| --- | --- | --- |
| Code & Reliability | mạnh, high | hủy giữa chừng, race, lỗi bị nuốt, tệp ghi dở, khôi phục, logic trùng |
| Security & Privilege | mạnh nhất, xhigh | bí mật, quyền từng endpoint, đường dẫn do người ngoài đưa vào, lệnh ngoài, phụ thuộc |
| Environment & Compatibility | vừa, high | hệ điều hành, đường dẫn, phiên bản, đóng gói |
| End-User UX & Docs | vừa, high | luồng lần đầu, thông báo lỗi, cảnh báo trước khi ghi đè, tài liệu khớp mã |
| Performance & Resource | vừa, high | tệp lớn, luồng giao diện, rò bộ nhớ khi chạy lâu |

Bảng kiểm riêng của dự án đặt ở `docs/arch/audit-checklist.md` (từng dòng cho từng vai trò). Prompt của mỗi người soát gồm phần dưới đây, dòng vai trò của họ và bảng kiểm tương ứng.

## Quy tắc cho người soát

1. Giả định có lỗi cho tới khi chứng minh được là không.
2. **Bảng phủ:** mọi tệp trong phạm vi, ghi đã đọc hết / đọc phần / bỏ qua kèm lý do. Thiếu thì báo cáo không hợp lệ.
3. **Bảng kiểm:** từng dòng kết luận LỖI hoặc ĐẠT, kèm bằng chứng (`tệp:dòng`, lệnh và kết quả).
4. **Phát hiện:** chỗ sai, kịch bản tái hiện, kết quả thấy được, cách sửa, test cần viết. Gắn `CONFIRMED` nếu đã tái hiện, `PLAUSIBLE` nếu chỉ suy từ mã.
5. Ít nhất 10 giả thuyết đã bác, mỗi cái một dòng bằng chứng.
6. Mức, không chắc thì chọn cao hơn: `CRITICAL` mất dữ liệu, lộ bí mật, vượt quyền · `HIGH` lỗi logic lớn, hiện sai trạng thái, hỏng một nền tảng · `MEDIUM` thiếu kiểm biên, lỗi bị nuốt · `LOW` nhỏ.

## Kết luận

- `READY` chỉ khi không còn `CRITICAL` / `HIGH` và đủ năm báo cáo hợp lệ. Thiếu phần nào thì `INCOMPLETE`, có lỗi thì `NEEDS FIXES`.
- `CRITICAL` / `HIGH` sửa kèm test đỏ trước, rồi để **agent khác** kiểm lại. Còn lại sửa hoặc đưa vào roadmap.
- Lỗi lọt qua audit thì thêm một dòng vào bảng kiểm.
