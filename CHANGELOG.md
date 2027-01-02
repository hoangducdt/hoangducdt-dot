# Thay đổi — hoangducdt-dot

<!-- mỗi phiên bản có cùng các mục Thêm / Đổi / Sửa: tên mục chỉ cần khác trong cùng một phiên bản -->
<!-- markdownlint-configure-file { "MD024": { "siblings_only": true } } -->

Thay đổi người dùng thấy được, mới nhất ở trên. Phiên bản = tag phát hành (gắn cùng tên ở repo shell,
`CONTRIBUTING.md` → Phát hành); `install.sh --version` cho biết bản đang dùng.

## Chưa phát hành

## v1.0.13 — 2027-01-03

### Thêm

- Chọn công cụ hiện ở chip hạn mức AI (Claude Code, Codex, Antigravity): bấm chuột phải vào chip, hoặc vào Cài đặt → Thanh trạng thái → "Hạn mức AI trên thanh trạng thái".
- Thanh trạng thái tự gom chip khi thiếu chỗ: rê chuột hoặc bấm nút mũi tên để xem chip đã gom, đủ chỗ thì chip về lại chỗ cũ. Tắt hoặc ghim chip ở Cài đặt → Thanh trạng thái → Mô-đun.
- Trình phát có nút Thử lại và nút chọn tệp khác khi tệp không mở được.

### Đổi

- Mọi thiết lập hạn mức AI nằm chung ở Cài đặt → Thanh trạng thái, không còn ở Trợ lý AI. Lựa chọn cũ giữ nguyên.
- Công cụ AI đã tắt chip không còn bị hỏi số theo chu kỳ.
- Chế độ sáng rõ hơn: thẻ, nút và ô tìm kiếm có viền. Bàn phím ảo có nền đục.
- Ô, nút và hộp thoại lớn theo cỡ chữ đã chọn.

### Sửa

- Đổi kiểu từ Khung sang Phẳng không còn làm mất nội dung thanh trạng thái; thanh dọc trên màn thấp vẫn giữ đồng hồ.
- Thông báo nổi tránh bảng đang mở khi còn góc trống; bảng âm lượng và kính lúp không đè lên dock.
- Nút trên màn nghỉ mắt và màn hết giờ dùng ứng dụng đọc được ở chế độ sáng.
- Ứng dụng Tệp: lỗi dài không tràn khung, luôn thấy nút Thử lại; lưới tệp chia đều chiều rộng.
- Ứng dụng Soạn thảo: cuộn ngang được khi tắt ngắt dòng; thanh so sánh tệp không mất nút.
- Mẫu kiểu phối màu khác nhau rõ cả khi chưa đặt hình nền.

## v1.0.12 — 2027-01-01

### Thêm

- Thùng rác nằm ngay trong ứng dụng Tệp: xem, tìm, khôi phục, xoá hẳn từng mục, đổ hết; gộp thùng rác của mọi ổ trong máy.
- Kéo tệp trong ứng dụng Tệp: hình, tên và số lượng đi theo con trỏ; thả được lên tab khác và vào Thùng rác.

### Đổi

- "Tự xoá hẳn sau" và "Đổ thùng rác" nay áp dụng cho thùng rác của mọi ổ trong máy, không chỉ thư mục nhà.

### Sửa

- Bấm Thùng rác ở dock hoặc thanh trạng thái không còn mở nhầm cửa sổ terminal báo lỗi.
- Ứng dụng Tệp không còn đứng khoảng một giây ở lần bấm nút đầu tiên.
- Số mục trong Thùng rác đúng cả trên máy mới cài; mục không xoá được vẫn khôi phục được.
- Bộ đo mức âm của micro không còn có thể kẹt lại khi được lệnh dừng.

## v1.0.11 — 2027-01-01

### Đổi

- Hình nền video và sóng nhạc trên desktop chỉ dừng khi cửa sổ che từ 80 % màn hình, không còn dừng ngay khi có một cửa sổ.
- Ô tìm trong Cài đặt nhận cả từ tiếng Anh khi giao diện là tiếng Việt hoặc tiếng Trung.

### Sửa

- Biểu tượng micro không còn hiện mãi sau khi mở Cài đặt → Âm thanh → Đầu vào.
- Bảng "Num Lock" không còn tự bật khi gõ tiếng Việt. Đèn trên bàn phím vẫn chớp, đó là lỗi của niri.
- Bảng "Bộ gõ" không còn tự nhảy khi con trỏ vào hoặc ra ô mật khẩu.
- Cửa sổ không khai tên ứng dụng hiện biểu tượng dự phòng thay vì ô trống.

## v1.0.10 — 2027-01-01

### Thêm

- Tải xuống: bấm vào một tệp đang tải để xem từng đoạn, với ba kiểu hiển thị.
- Quản lý tệp: khi chép có thẻ tốc độ, thời gian còn lại, biểu đồ và nút tạm dừng; hỏi trước khi nơi đến thiếu chỗ; báo khi việc dài xong.
- Quản lý tệp: hộp trùng tên hiện cỡ và ngày của hai bản, thêm "Thay nếu mới hơn"; tuỳ chọn đọc lại để kiểm sau khi chép.

### Đổi

- Màn hình đăng nhập: màn riêng của shell Hoàng Đức Sell thay SDDM; máy đang dùng SDDM với theme cũ được chuyển khi `--update`. Hỏng bước nào thì giữ màn đang dùng. Đăng nhập được bằng màn mới rồi thì máy tự gỡ gói `sddm` cùng cấu hình của nó, và `weston` nếu bộ cài đã dùng nó cho SDDM.
- `--restore` tắt màn đăng nhập của shell và trả lại màn trước đó (cài lại SDDM nếu đã gỡ, cần mạng); `--doctor` nói máy đang dùng màn đăng nhập nào.
- Quản lý tệp: chép nhiều tệp nhỏ giữa hai ổ SSD nhanh hơn, tới 8 tệp cùng lúc.
- Tải xuống: mỗi đoạn có kết nối riêng (1 tới 32, mặc định 8); kết nối rảnh tải đỡ phần của kết nối chậm.

### Sửa

- Tải xuống: máy chủ từ chối bớt kết nối thì tệp vẫn tải tiếp, không báo hỏng.
- Trình phát: mục gửi HDR ra màn hình nói rõ khi niri chưa hỗ trợ.
- Build lại Quickshell hỏng vì hết chỗ trên máy ít RAM: giờ build trên đĩa (`/var/tmp`), không trong `/tmp`.

## v1.0.9 — 2027-01-01

### Thêm

- Quản lý tệp: menu chuột phải ở vùng trống của thư mục và ở thanh bên.
- Game HUD tự hiện FPS với game Vulkan, Proton và OpenGL, không cần tuỳ chọn khởi chạy; thêm công suất CPU trên máy có bộ đếm RAPL.
- Hồ sơ game hiện tên và ảnh của game thay cho mã số.
- Nhóm Lập trình cài thêm Orca (khoảng 920 MB).
- Hộp mật khẩu nói rõ khi tài khoản đang bị khoá tạm và còn mấy phút.

### Đổi

- Mở game Steam từ Sell: trang của game trong Steam hiện trước, rồi game mới mở, chậm hơn khoảng 2 giây.
- Trang phòng thảo luận đòi mã cả khi mở trên chính máy đó; `serve` in ra địa chỉ có sẵn mã.
- Gỡ Sell thì gỡ luôn bộ đo FPS và dịch vụ đo công suất CPU.

### Sửa

- Onimusha: Way of the Sword mở từ Sell không còn đen màn hình trong 15 lần thử. Đây là cách tránh: mở game từ nơi khác vẫn có thể bị.
- Gõ dấu bằng bộ gõ không còn làm nhảy thông báo "Bàn phím".
- Định dạng USB không còn hỏi mật khẩu vô cớ.
- Bấm "Dừng chia sẻ" rồi thì ứng dụng muốn chia sẻ lại phải hỏi. Trình duyệt không còn hỏi hai lần cho một lần chia sẻ.
- Ghi ảnh đĩa: ổ bị đổi trong lúc hỏi mật khẩu thì dừng, không ghi lên ổ khác.
- Thư mục có `%` trong tên mở đúng chỗ từ thanh bên của Quản lý tệp.

## v1.0.8 — 2026-12-31

### Thêm

- Sell có cổng riêng để chia sẻ màn hình, chụp màn hình, đặt hình nền và dùng USB từ ứng dụng khác, với hộp chọn màn hình hoặc từng cửa sổ của Sell.
- "Hiện trong thư mục" ở trình duyệt mở trình quản lý tệp của Sell và chọn đúng tệp.
- Bấm đúp tệp ảnh đĩa mở Quản lý ổ đĩa của Sell.

### Đổi

- Bản cài mới không còn cài Nautilus, GNOME Disks và micro cùng các tiện ích của chúng, vì Sell đã có app thay. Máy đang dùng không bị gỡ gì.
- Bản cài mới không còn cài cổng màn hình của GNOME (`xdg-desktop-portal-gnome`), vì gói đó kéo Nautilus vào máy.
- Dock ghim sẵn trình quản lý tệp của Sell. Hộp chọn tệp của Sell bật sẵn.

### Sửa

- Thư mục, tệp nén, ISO, ảnh đĩa, tệp chữ và mã nguồn, PDF, video, nhạc, torrent mặc định mở bằng app của Sell. Trước đây thư mục mở bằng Nautilus, ISO bằng GNOME Disks, còn tệp chữ được gán cho micro.

### Chưa kiểm trên máy thật

- Chia sẻ màn hình do người bấm từ trình duyệt hoặc OBS; máy cài sạch không có Nautilus; đăng xuất rồi vào lại ngay.

## v1.0.7 — 2026-12-31

### Thêm

- Tải xuống: biểu tượng ở khay hệ thống, đóng cửa sổ vẫn còn; menu có tạm dừng, tiếp tục, mở thư mục, thoát.
- Nút "Tải phương tiện này" trên video cho chọn chất lượng và định dạng.

### Sửa

- Firefox dùng từ trước không hiện nút tải trên trang web. Sau khi cập nhật, đóng hẳn Firefox rồi mở lại.
- Quản lý ổ đĩa của Sell có mục và icon trong launcher; v1.0.6 chỉ mở được từ thanh bên trình quản lý tệp và bảng Ổ đĩa.
- Đổi cỡ phân vùng NTFS mà kiểm lại còn lỗi thì không còn báo nhầm là "chưa đổi cỡ gì".
- Ổ có tên kết thúc bằng dấu chấm mở đúng thư mục sau khi gắn.
- Cờ "Khởi động được từ phân vùng này" đặt đúng trên ổ MBR; trên ổ GPT không còn làm sai các cờ khác của phân vùng.
- Trình tải xuống: liên kết mở từ ứng dụng khác không còn mang theo cookie, tên và tài khoản đang gõ dở ở ô Thêm.
- Trình soạn thảo: "Mở bằng ứng dụng khác…" dùng được; tên tệp có ký tự lạ không bị chạy như lệnh trong lệnh tự đặt; mở hai tệp cùng lúc vào chung một cửa sổ.
- Trình quản lý tệp: "Mở bằng" có cả app ảnh của Sell; `Ctrl+1` và `Ctrl+2` chuyển tab (đổi kiểu xem: `Ctrl+Shift+1…6`); đóng cửa sổ ngay sau khi đổi thư mục vẫn nhớ chỗ; chữ xem trước theo cỡ chữ đã chọn.
- "Mở bằng" không mở được thì có thông báo. Quản lý ổ đĩa có nút thử lại khi chương trình nền dừng.
- Ảnh JPEG, WebP, AVIF, GIF, SVG… mặc định mở bằng trình xem ảnh của Sell như PNG (bản cài mới).
- Đặt giới hạn tốc độ tải rất chậm không còn làm lượt tải bị ngắt; đổi giới hạn có tác dụng ngay.

### Chưa kiểm trên máy thật

- Cài sạch từ đầu; định dạng và chia USB hay ổ thật: **không dùng với ổ có dữ liệu cần giữ**; sửa gắn ổ lúc khởi động, SMART, ngủ ổ,
  tắt nguồn, xoá an toàn.
- Nút tải trên YouTube khi đã đăng nhập và trên trang giới hạn tuổi.
- Blu-ray, CD nhạc, TV / Chromecast, HDR, eD2k công cộng, máy in thật, trình đăng nhập của Sell, GPU AMD / Intel.
- Lưu lượng UDP theo từng tiến trình vẫn chưa có vì cần quyền root.

## v1.0.6 — 2026-12-31

### Thêm

- Quản lý ổ đĩa trong Sell: định dạng cả ổ hoặc từng phân vùng (ext4, btrfs, XFS, FAT32, exFAT, NTFS, F2FS, swap), tạo, xoá, đổi cỡ,
  mã hoá LUKS, lưu và phục hồi ảnh đĩa, đo tốc độ. Mở từ thanh bên trình quản lý tệp.
- Trình tải xuống: torrent và magnet, video từ trang web, FTP, liên kết eD2k (cần nhóm gói `ed2k`), chuyển tiếp từ trình duyệt.
- Trình phát, âm lượng, giải nén, so sánh tệp và màn hiệu năng có thêm các tính năng còn thiếu so với VLC, pavucontrol, Ark, Meld
  và Mission Center.

### Đổi

- Tên các ứng dụng của Sell không còn đuôi "(Sell)".

### Sửa

- Ổ USB vừa cắm hiện ở thanh bên trình quản lý tệp, bấm vào là gắn và mở.
- Phím mở terminal, trình duyệt và trình quản lý tệp theo Ứng dụng mặc định, không còn gọi cứng Kitty, Firefox, Nautilus.
- Thư mục đám mây mở danh sách nhanh hơn.

### Chưa kiểm trên máy thật

- Định dạng và chia ổ mới chạy trên ổ ảo, chưa chạy trên USB hay ổ thật: **không dùng với ổ có dữ liệu cần giữ**. Chưa thử sửa gắn ổ lúc
  khởi động, SMART, ngủ ổ, tắt nguồn, xoá an toàn. GNOME Disks vẫn được cài.
- Blu-ray, CD nhạc, phát lên TV / Chromecast, HDR, mạng eD2k công cộng, tải bằng đăng nhập của trình duyệt, màn hiệu năng với GPU AMD / Intel.
- Lưu lượng UDP theo từng tiến trình chưa có vì cần quyền root.

### Đính chính v1.0.5

- v1.0.5 bỏ khỏi bộ cài Ghost Downloader, VLC, pavucontrol, Ark, Meld và Mission Center khi app riêng của Sell chưa đủ tính
  năng của chúng, và ghi chú phát hành không nêu tên các app đã bỏ. v1.0.6 bổ sung các phần còn thiếu đó.

## v1.0.5 — 2026-12-30

### Thêm

- Bộ app riêng của Sell, mỗi app chạy ở tiến trình riêng, có icon riêng: trình quản lý tệp (tab, thanh bên ổ đĩa / đám mây /
  mạng, xem trước, nén / giải nén, chia sẻ qua LocalSend / Bluetooth / email, hộp chọn tệp cho app khác qua portal), trình xem
  ảnh, trình xem PDF, trình phát video và nhạc, trình soạn thảo, trình tải xuống.
- Kho clipboard mã hoá từng mục, mặc định cho bản cài mới (cliphist thành tuỳ chọn).
- Trình đăng nhập của Sell (tuỳ chọn): màn chào, màn cứu hộ, phiên an toàn.
- Máy in trong Cài đặt: thêm, đổi tên, bỏ máy in, chọn khổ giấy, in hai mặt.
- Ánh sáng đêm mới: chuyển màu mượt, đổi nhiệt độ không phải khởi động lại.
- Màn hiệu năng: GPU và VRAM theo tiến trình, gom theo ứng dụng, lịch sử 1 giờ.
- Gói AUR `hoangducdt-sell-bin` dựng sẵn các tiến trình nền, người cài không cần go.

### Đổi

- Bộ cài theo kịp các app của shell: bỏ gói đã có app thay, PNG mở bằng trình xem ảnh của shell, slurp chuyển sang nhóm quay
  màn hình tuỳ chọn.

### Sửa

- Cập nhật bộ hình nền không ghi đè hay xoá ảnh bạn đã sửa hoặc tự thêm (so theo nội dung tệp, không theo cỡ và giờ sửa).
- Tệp cấu hình trong home dạng chép mà bạn chưa sửa giờ theo bản mới của repo; đã sửa thì giữ.
- Docker: cài lại hoặc chuyển sang thư mục dữ liệu khác vẫn khởi động được; Docker chỉ chạy khi thư mục dữ liệu đã gắn đúng.
- Ổ dữ liệu: dòng fstab bị chú thích không còn bị coi là đã có; ổ trùng nhãn được gắn ở những nơi khác nhau.
- Đèn RGB: hiệu ứng áp được cho từng thiết bị, kể cả RAM cần hai màu; lỗi của OpenRGB hiện trong Cài đặt; server OpenRGB
  sập thì tự dựng lại, có giới hạn số lần.
- Quay màn hình dừng vì lỗi thì có thông báo và giữ phần đã quay.
- Màn khoá và trình đăng nhập hỏi lại trước khi tắt máy hay khởi động lại.
- Trợ giúp quản trị (theme đăng nhập, hình khởi động, trình đăng nhập) từ chối dữ liệu quá lớn thay vì cài thiếu; đổi theme
  đăng nhập không có lúc thiếu tệp.
- Máy in đã xoá không còn hiện lại; trình tải xuống chặn mã kiểm sai định dạng.

### Chưa kiểm trên máy thật

- Bật trình đăng nhập của Sell rồi đăng nhập thật, hình khởi động lúc bật máy, hộp hỏi quyền quản trị mở từ giao diện, máy in
  vật lý: có test tự động, chưa chạy trên máy thật trước khi phát hành.

## v1.0.4 — 2026-12-25

### Đổi

- Docker tự động: thư mục sao lưu nằm trong dữ liệu của container, hoặc thư mục gắn lồng nhau, giờ bị từ chối với lý do rõ ràng.
- Bộ compose tự hiện vì đang chạy phải được thêm vào danh sách rồi mới chạy, cập nhật hay sửa được từ shell.
- Dừng hoặc khởi động lại Docker trong Cài đặt hỏi lại khi còn container đang chạy.
- Bộ cài: phần Docker cài thêm `docker-buildx`.

### Sửa

- Nút Khôi phục không còn có thể xoá mất dữ liệu cùng bản sao lưu; container chỉ đọc cũng khôi phục được.
- Chạy lại hoặc tự cập nhật bộ compose giữ đúng tệp biến môi trường và thư mục dự án; bản mới sập lặp lại được trả về bản cũ.
- Docker tự động được áp khi shell khởi động và khi cấu hình đổi ở nơi khác; Docker đang tắt lúc sao lưu hằng ngày thì có báo.
- Nhật ký container không còn làm nghẽn shell và giữ chỗ đang đọc.
- `--restore` và `--uninstall` gỡ được phần Docker và nói dữ liệu còn ở đâu; gỡ shell tắt luôn Docker tự động.
- Chọn thư mục dữ liệu Docker: không báo nhầm "ổ chưa gắn", chạy lại không cảnh báo sai, không phủ lên dữ liệu containerd có sẵn.

## v1.0.3 — 2026-12-25

### Thêm

- Docker trong shell: tab Docker quản lý container (CPU / RAM, log, terminal, giới hạn, tự khởi động lại, xoá), image, volume,
  mạng và bộ compose (chạy, dừng, cập nhật, sửa tệp compose và `.env`).
- Docker tự động (tắt sẵn): báo container lỗi, tự khởi động lại, báo bản mới, tự cập nhật bộ compose, sao lưu hằng ngày và
  khôi phục bằng nút trong Cài đặt.
- Chọn thư mục dữ liệu Docker trong bộ cài (phần "Docker" mới) hoặc trong Cài đặt → Docker.
- Google Drive của shell: một mục riêng cạnh OneDrive, dùng như OneDrive (thư mục trong Files, tệp chỉ tải khi mở).
  Đăng nhập trong Cài đặt → Ổ mạng & đám mây, không phải tự tạo ứng dụng Google.
- OneDrive và Google Drive: chọn ổ và thư mục ngay trong bộ cài, không phải đặt lại trong Cài đặt; để trống thì dùng
  `~/OneDrive`, `~/GoogleDrive`.
- Đọc chính tả vào ứng dụng đang dùng (Mod+Alt+V), khử ồn micro, kính lúp màn hình (Mod+Alt+Z), trình chiếu một màn sang màn khác.
- Sức khoẻ ổ đĩa và pin, dữ liệu mạng theo ngày và tháng, báo ứng dụng bị sập.
- Dừng nhạc khi khoá màn hình hoặc máy ngủ, hẹn giờ dừng nhạc.
- Ổ mạng SMB / SFTP / WebDAV, Wake-on-LAN trong bảng hệ thống.
- Cài đặt: thử bàn phím, chuột và tay cầm; xoay màn hình, VRR khi cần, phím Compose, touchpad, proxy, thêm / xoá phím tắt,
  MAC ngẫu nhiên và Wi-Fi ẩn.
- Lập trình: thêm `ruff` (kiểm mã Python) và `actionlint` (kiểm workflow GitHub Actions).

### Sửa

- Shell không còn sập khi mở menu ở màn hình kia lúc menu cũ đang đóng.
- Cảnh báo bộ nhớ chỉ hiện khi RAM sắp cạn và nghẽn kéo dài.
- Thanh bar và trang Cài đặt → Đăng nhập tốn ít CPU, bộ nhớ hơn.
- Ổ đĩa: `fstab` không có dòng trống ở cuối không còn bị hỏng dòng cuối khi thêm ổ; ổ gắn kiểu bind dưới `/mnt` được nhận ra.
- Hình nền: `~/Pictures` là kho git riêng của bạn thì bộ cài không đụng tới.
- Lập trình: bỏ chọn Docker thì không còn bật Docker và không thêm bạn vào nhóm `docker`.
- Bộ cài: bấm Cài đặt trước khi danh sách nạp xong không còn kẹt ở 0 %; tuỳ chọn hiện tên theo ngôn ngữ đang chọn;
  Khởi động lại lỗi thì nói lý do.
- Gói của một nhóm tuỳ chọn không cài được: bộ cài báo cảnh báo và `--update` thử lại.
- `--restore`: giữ lại bản bạn đã sửa sau lần cài, trả `/etc/localtime` đúng dạng liên kết, và chạy hết được khi có tệp NVIDIA.
- Sao lưu không ghi được thì dừng, không ghi đè cấu hình của bạn.
- Giao diện: chạy lại phần này không đè chế độ sáng / tối, con trỏ, phông bạn đã đổi trong Cài đặt.
- Bộ cài chạy Python ở chế độ cô lập khi đang giữ quyền quản trị.
- Lập trình: project ghim .NET SDK 10 (`global.json`) không còn báo thiếu SDK sau khi Arch lên .NET 11 — SDK 10.0.4xx
  của Microsoft được cài vào `/usr/share/dotnet` cạnh SDK của Arch (một lệnh `dotnet` thấy cả hai, không đổi `PATH`).
- Mạng dây: DNS và DNS-over-TLS đã chọn nay áp dụng thật qua systemd-resolved, trước đó máy vẫn dùng DNS mặc định.
- `--update` cài cả gói mới mà shell thêm vào nhóm bạn đang dùng (vd `wtype` cho đọc chính tả).

### Đổi

- .NET 9 là gói AUR `dotnet-sdk-9.0-bin`: cần duyệt PKGBUILD, hoặc đặt `AUR_REVIEW=yes`.
- RGB: bộ cài báo rõ quyền truy cập I2C trước khi bật.
- `--config` bỏ qua các dòng `ONEDRIVE_*` cũ không còn dùng và nói tên từng dòng.
- `--repair ID --set TÊN=giá trị`: đổi một tuỳ chọn đã lưu rồi chạy lại đúng phần đó.

## v1.0.2 — 2026-12-20

### Thêm

- OneDrive của shell: thư mục `~/OneDrive` trong Files, tệp chỉ tải khi mở, Luôn giữ trên máy / Giải phóng
  dung lượng, chia sẻ liên kết, lịch sử phiên bản, Đã xoá gần đây, tạm dừng, giới hạn tốc độ, tự dừng khi
  mạng tính phí hoặc tiết kiệm pin, sao lưu thư mục Màn hình nền / Tài liệu / Ảnh, thông báo.
- Cài đặt có thêm tab Sao lưu, Tường lửa, Tài khoản, Ổ đĩa, Máy in, Thư viện Steam, Hệ thống (ngôn ngữ,
  bàn phím console) và Gập nắp laptop; nhiều trang dài chia thành tab.
- DNS dự phòng: Cài đặt hiện và đổi nhà DNS dự phòng (như bộ cài đặt), cả DNS chung lẫn DNS riêng từng
  mạng; thêm AdGuard; DNS ghi tên nhà thay chuỗi IP.
- Gói còn thiếu có nút Cài ngay trong Cài đặt (fwupd, whisper.cpp, OpenRGB, GitHub CLI, cliphist, fd); dịch
  vụ in có nút Bật.

### Đổi

- Cài đặt không còn ghi chú dành cho người phát triển (lệnh terminal, tên công cụ nội bộ).
- Tooltip nhiều dòng là khung bo góc, chữ căn trái.
- OneDrive dùng OneDrive của shell: toàn bộ OneDrive ở `~/OneDrive`, tệp chỉ tải khi mở, biểu tượng trên
  khay, đăng nhập trong Cài đặt. Bỏ client `onedrive`, OneDriveGUI và ổ rclone; máy đã cài bản cũ thì chúng
  được tắt (đăng nhập và tệp giữ nguyên). OneDrive chỉ được cài khi chọn mục OneDrive.

### Sửa

- Danh sách Wi-Fi cập nhật ngay sau khi bấm Kết nối / Ngắt; mạng đã lưu không bị hỏi lại mật khẩu.

## v1.0.1 — 2026-12-18

### Sửa

- Game HUD, chế độ lớp FPS "mọi game": game mở từ launcher, dock hay thư viện game của shell giờ có FPS —
  trước đó chỉ chương trình niri mở sau lúc bật mới nhận `SELL_FPS=1`, Steam mở từ shell thì không.
- Cửa sổ game Steam (`steam_app_<số>`) có icon trên bar, dock và launcher.
- Cài sạch: icon của shell đổi sang bộ mặc định ngay lần đăng nhập đầu — trước đó phải mở Cài đặt →
  Ứng dụng & con trỏ.
- Chip Bluetooth trên bar sáng khi Bluetooth bật, cả lúc chưa nối thiết bị.
- Cài đặt → Gaming → Hồ sơ game (và danh sách app của chế độ chơi game): game Steam không còn hiện hai lần.

## v1.0.0 — 2026-12-18

### Thêm

- Nhóm Ứng dụng: Krita (`krita`) và plugin G'MIC (`krita-plugin-gmic`) — shell mở ảnh clipboard bằng Krita (shell 6.97).
- Module "Đèn RGB" (nhóm Hệ thống, tắt sẵn): OpenRGB + nạp `i2c-dev` mỗi lần khởi động để nhận đèn RAM / bo mạch chủ; chọn hiệu ứng trong Cài đặt → Đèn RGB của shell (shell 6.143).
- Nhóm Lập trình: CMake, Ninja, Meson, LLDB, Git LFS, Go, Java (`jdk-openjdk`), uv; nhóm Game: Feral GameMode (`gamemode`, `lib32-gamemode`) cho `gamemoderun` của Lutris / Heroic (shell 6.145).
- Module Antigravity (nhóm AI, tắt sẵn): ứng dụng Google Antigravity (`antigravity`) và CLI đi kèm (`antigravity-cli`, lệnh `agy`), lấy từ AUR.
- Module "Cảm biến vân tay" (tự bật khi máy có đầu đọc libfprint hỗ trợ — dò theo mã USB, nhận cả đầu đọc ELAN /
  Synaptics không có tên trong lsusb): cài `fprintd` (+ `python-gobject`) để mở màn
  khoá của shell bằng vân tay (shell 5.84); thêm / xoá ngón trong Cài đặt → Thông báo & Nguồn (shell 5.87).
- Dịch vụ hệ thống: tạo CSDL plocate lúc cài và bật `plocate-updatedb.timer`, để launcher của shell tìm tệp
  bằng `@` (shell 5.80) có dữ liệu ngay và luôn mới.
- Giao diện cài đồ hoạ: đọc và duyệt PKGBUILD các gói AUR ngay ở trang Tóm tắt (Đọc / Duyệt / Không duyệt) —
  không còn câu hỏi `[Y/n]` trên TTY trước khi cửa sổ mở và không phải đọc trong `less`; giao diện chữ vẫn hỏi.
- `install.sh --aur-review [<gói>…]`: đọc và duyệt PKGBUILD các gói AUR trước khi build; tuỳ chọn
  `AUR_REVIEW=yes` chỉ build gói đã duyệt.
- `install.sh --plan` và ô "Thay đổi trên hệ thống" trong hai giao diện: liệt kê mọi tệp, thư mục, dịch vụ,
  nhóm, shell đăng nhập, luật tường lửa sẽ đổi trước khi cài.
- Tuỳ chọn `QS_BUILD`: chọn Quickshell bản phát hành 0.3.2 hoặc `quickshell-git` (AUR); máy có sẵn
  `quickshell-git` không còn bị dừng.
- Tuỳ chọn `QS_PIN`: ghim Quickshell (`IgnorePkg`) để `pacman -Syu` không thay bản shell đang dùng.
- SDDM chết nhiều lần liền lúc khởi động → tty1 tự mở đăng nhập chữ (không còn màn hình đen).
- Dùng bộ cài với shell khác (bỏ phần shell Hoàng Đức Sell).
- Module mới: Codex (nhóm AI, tắt sẵn) — CLI Codex của OpenAI (`openai-codex`); tab AI của shell dùng làm nhà
  cung cấp. Máy có sẵn `codex` (vd đi kèm ChatGPT desktop) thì giữ nguyên.
- Module mới: KDE Connect (tắt sẵn) — nối điện thoại; cổng 1714–1764 chỉ mở cho mạng riêng.
- fastfetch: logo chọn ngẫu nhiên giữa ảnh của bạn trong `~/.config/fastfetch/logo` và logo động shell
  sinh theo màu theme (GIF chuyển động trong kitty); hàm nằm ở `~/.config/fish/functions/fastfetch.fish`.
- Bộ cài đồ hoạ (`--gui`, trong cage) và bản chữ (`--tui`); `--all` (không hỏi, theo `config.env`),
  `--list`, `--lang vi|en|zh`, `--dry-run` (chỉ in ra những gì sẽ làm).
- `install.sh --resume`: chạy tiếp các phần chưa xong của lần cài gần nhất.
- `install.sh --config <tệp>`: cài không hỏi gì theo tệp (`MODULES=…` + tuỳ chọn).
- `install.sh --report`: tệp báo cáo để gửi khi báo lỗi, đã che thông tin riêng.
- `install.sh --version`.
- Snapshot snapper trước khi cài (máy btrfs).
- Kiểm máy trước khi cài: dung lượng, RAM, pin, UEFI.
- `--update` cho xem trước các thay đổi và hỏi trước khi cập nhật.
- `--doctor` và cuối lần cài: bảng kiểm SDDM, mạng, unit lỗi, fstab, tệp `.pacnew`.
- Module mới: Máy in (CUPS), Ngôn ngữ / giờ / bàn phím, Laptop: nắp máy.
- Dịch vụ hệ thống: TRIM SSD, theo dõi SMART, kiểm firmware (fwupd), chống treo khi hết RAM, zram khi
  chưa có swap — chỉ khi máy còn thiếu.
- Microcode theo CPU, firmware âm thanh Intel, công cụ khách khi chạy trong máy ảo.
- NVIDIA: dịch vụ giữ hình ảnh qua suspend / hibernate.
- Thời gian từng phần: cạnh mỗi phần (giao diện và bản chữ) và tóm tắt cuối lần cài; ảnh màn hình bộ cài lúc xong cạnh log.
- `install.sh --repair <id>`, `install.sh --uninstall` (hoàn tác mọi lần cài, liệt kê gói đã thêm).
- `install.sh --rollback`: quay lại bản trước lần `--update` gần nhất (repo, shell, liên kết).
- Hook pacman: Qt cập nhật mà quickshell còn build trên Qt cũ → máy tự build lại quickshell ở nền.
- Module mới: Sao lưu định kỳ (restic), Secure Boot khoá riêng (sbctl, chỉ ở Setup Mode); tuỳ chọn kernel
  LTS dự phòng.

### Đổi

- Nhóm Game: bỏ MangoHud và goverlay — FPS, 1 % / 0.1 % low, frametime và thông số máy trong game giờ do
  Game HUD của shell hiện (Cài đặt → Gaming → Game HUD, `Mod+Shift+F12`); cài thêm `vulkan-headers` và build Vulkan
  layer đo FPS của shell cho người dùng. `cachyos-gaming-applications` được thay bằng từng gói của nó
  (Steam, gamescope, Lutris, Heroic, Faugus) trừ MangoHud / goverlay; cấu hình MangoHud không còn được cài.
- Giấy phép đổi từ AGPL-3.0 sang MIT; bỏ ảnh logo fastfetch không phải của dự án.
- Lần cài đầu hỏi có duyệt PKGBUILD gói AUR trước khi build không (Enter = có); giao diện chữ luôn hỏi lại
  `[y/N]` sau danh sách thay đổi.
- Mọi thông báo của các phần cài (khung Log, `install-events-latest.log`, dòng "!!") theo ngôn ngữ đã chọn.
- Build lại quickshell ở nền nhẹ hơn: chỉ dùng CPU rảnh, giới hạn RAM, số job theo RAM; tự bỏ sau 2 giờ,
  không chờ mãi khoá pacman bị bỏ lại.

### Sửa

- `--update` (nút Cập nhật của shell) kéo đúng bản khi tag phát hành bị gắn lại trên GitHub: trước đó `git fetch --tags` không ghi đè tag đã có trong clone, nên shell vẫn ở commit cũ và bộ cài không nhận ra tag của chính nó.
- Mạng dây: DNS (nhà cung cấp / tự nhập, kèm DNS-over-TLS) giờ áp cho mọi kết nối — cả Wi-Fi và mạng Wi-Fi mới — qua DNS chung của NetworkManager (`/etc/NetworkManager/conf.d/zz-hoangducdt-dns.conf`); trước đó chỉ hồ sơ `Wired` có, Wi-Fi vẫn dùng DNS của router. Chọn "Tự động" thì gỡ.
- Module Lập trình cài thêm SDK .NET 10 mới nhất của Microsoft vào `~/.dotnet` (đặt `DOTNET_ROOT` và PATH cho fish)
  — gói `dotnet-sdk` của Arch chỉ có dòng 10.0.1xx, C# Dev Kit (C# Doctor) cần 10.0.400 trở lên nên báo thiếu SDK.
  Máy đã cài: `install.sh --repair dev`.
- Module Claude Code không còn báo xong khi tải bộ cài lỗi (mất mạng, bị chặn) hay cài xong mà `claude` không chạy.
- Module Codex cài kèm ứng dụng ChatGPT desktop (`chatgpt-desktop`, ~1,5 GB, lấy
  từ AUR) — trước chỉ có CLI. Máy đã cài: `install.sh --repair codex`.
- Đăng nhập Codex / Claude Code / GitHub CLI, tải trình duyệt cho playwright-cli và đăng ký vân tay giờ hiện ở
  Cài đặt → Giới thiệu của shell như việc còn lại sau khi cài (tự mất khi đã làm), không chỉ nằm trong log.
- Giao diện chữ: mỗi nhóm một tiêu đề, số gõ đúng số hiện; câu hỏi duyệt PKGBUILD hỏi sau khi chọn ngôn ngữ, một lần;
  lỗi cuối chỉ `install.sh --resume`.
- `install.sh` kiểm tham số (`--repair`, `--resume`, `--config`, `--plan`) trước khi hỏi mật khẩu sudo; `KEY=-` trong
  tệp `--config` là để trống; đặt `umask 022`.
- Cài Claude Code bỏ qua cài đặt khi thiếu `jq` thì báo (và `jq` nay có trong gói lõi).
- Card mạng dây không còn nhận nhầm card ảo (`ifb`, `veth`…); trên btrfs, tìm tệp `@` thấy cả thư mục home.
- Logo fastfetch động chạy 3 vòng rồi đứng yên (trước lặp mãi, terminal vẽ lại liên tục).
- Dịch vụ build lại Quickshell build bằng một uid riêng, có `PrivateTmp`/`ProtectHome`/`NoNewPrivileges`; đường dẫn bộ
  cài có ký tự lạ không còn lọt vào script của root.
- `install.sh` chạy bằng root bị từ chối trước mọi lệnh (`--update`, `--restore`, `--uninstall`, `--rollback`…),
  không chỉ lúc cài; chỉ `--help`, `--version`, `--list` trả lời.
- Máy không có `XDG_RUNTIME_DIR` và không ghi được thư mục trạng thái: bộ cài báo "Không tạo được tệp khoá: …"
  thay vì báo nhầm "Bộ cài đang chạy ở nơi khác".
- Ollama: thư mục model của Ollama bản mới (có `manifests-v2/`, `metadata/`) được nhận lại sau khi cài lại máy,
  không còn bị bỏ qua để tải model từ đầu.
- KDE Connect: có biểu tượng trên khay (trước đây phiên mở một tệp không tồn tại).
- Sao lưu: nhắc cất khoá sao lưu ra nơi khác trong Cài đặt → Giới thiệu → Việc còn lại; bỏ bộ hình nền tải về
  (~16 GB, tải lại được) khỏi bản sao lưu.
- Nhóm Lập trình: `npm install -g` chạy được bằng tài khoản thường (gói vào `~/.local`); nhắc `gh auth login`,
  `playwright-cli install-browser` và đăng nhập lại cho nhóm docker khi còn cần.
- Ổ đĩa: ổ trống vừa gắn được giao cho người dùng (trước chỉ root ghi được); ổ có tệp thì báo lệnh `chown`.
- Thư viện Steam: mọi dòng in ra theo ngôn ngữ cài.
- "Thư viện Steam" lúc Steam đang chạy: báo cần thoát Steam rồi chạy `install.sh --repair steam`, không còn
  báo xong mà không áp dụng gì.
- Giao diện chữ: Enter áp đúng giá trị đang hiện trong ngoặc (trước đây áp lựa chọn đã lưu của lần cài trước).
- `options.env` chỉ được đọc như dữ liệu, không còn chạy như lệnh shell.
- `--restore` chỉ làm theo những dòng chính bộ cài đã ghi vào sổ của root.
- Không còn `pacman -Syu` thừa mỗi lần cài vì hai font bị tưởng là thiếu.
- `--doctor` không báo nhầm hook Quickshell "đã cũ" khi chạy từ một bản checkout khác.
- Máy không hỗ trợ Secure Boot: không cài sbctl, báo rõ lý do.
- Nhóm Game: in cách bật FPS của Game HUD (shell mặc định chỉ đo game có launch option `SELL_FPS=1 %command%`).
- Build lại Quickshell cho khớp Qt: máy chủ mã nguồn thượng nguồn lỗi (HTTP 500) thì lấy từ mirror GitHub
  chính thức, ghim đúng commit của bản phát hành — trước đây build hỏng, shell chạy trên bản build Qt cũ.
- Build lại Quickshell: kiểm tệp setuid trong gói lớn không còn bị bỏ qua (`grep -q` thoát sớm dưới `pipefail`).
- `--restore` xoá cả thư mục cha rỗng mà lần cài tạo ra cho tệp mới (vd `/etc/sddm.conf.d`).
- Màn hình đăng nhập: root chạy bản helper `sddm-install` trong `/usr/lib/hoangducdt` (gỡ được bằng
  `--restore`), không chạy script trong thư mục shell của người dùng.
- Máy đã cài trước đây: `config.fish` chép từ bản cũ không còn giữ hàm fastfetch cũ (trước đó mất logo);
  bản cũ vẫn trong thư mục sao lưu.
- `--update` cập nhật được shell cài từ một bản phát hành (tag); `--repair` / `--resume` dùng lựa chọn đã lưu
  và không làm `--resume` quên các phần lỗi khác.
- Sao lưu (restic): kho có sẵn mà khoá không mở được → báo rõ, không bật timer hỏng.
- Hình nền kiểm chỗ trống trước khi tải; Game không có NVIDIA không kéo `mesa-git`; mọi lệnh pacman chờ
  khoá khi một pacman khác đang chạy.
- Một bộ cài tại một thời điểm (chạy song song bị từ chối).
- Log che mật khẩu / token, giữ 10 bản mới nhất; danh sách gói trước / sau mỗi lần cài.
- Mirror được xếp lại khi danh sách cũ; lô gói rớt mạng được thử lại.
- fstab: kiểm cú pháp trước khi ghi, ổ phụ không giữ khởi động quá 10 giây.
- `--update` không để dấu xung đột trong tệp khi có sửa đổi cục bộ; nhóm gói tuỳ chọn mới của shell
  được cài; Qt lệch với quickshell được báo ngay.
- Sao lưu trong `~/.dotfiles-backup` thuộc người dùng; `--update` / `--restore` thu hồi vé sudo.
- Cửa sổ cài: bỏ chọn hết gói AUR (hoặc chọn module không có gói AUR) không còn khoá nút **Cài đặt**.
- Bộ cài không còn chạy chương trình trong thư mục nhà (`~/.dotnet/dotnet`, `claude`, `codex`) trên TTY đang giữ
  vé sudo, và bỏ khỏi `PATH` các thư mục bạn ghi được trước khi chạy lệnh bằng sudo.
- SDK .NET: tải có giới hạn thời gian, giải nén vào chỗ riêng rồi mới chép (bị cắt giữa chừng thì lần sau giải nén lại),
  thêm `~/.config/environment.d/60-dotnet.conf` để cả phiên đăng nhập (không chỉ fish) thấy `dotnet`, tắt telemetry;
  không ghi vào repo khi `~/.config/fish` là liên kết vào repo; `--restore` gỡ hai tệp môi trường; bản mới nhất của
  Microsoft chưa tới 10.0.400 thì không tải lại mỗi lần. Máy đã cài: `install.sh --repair dev`.
- Antigravity: bước đăng nhập `agy` hiện trong Cài đặt → Giới thiệu của shell cho tới khi đăng nhập xong.
- Bộ cài chạy từ một bản sao chỉ root ghi được (trong `/run`) ngay sau khi nhập mật khẩu: mã tải về (gói AUR khi build,
  trình cài Claude Code, fisher…) không còn sửa được những gì bộ cài chạy sau đó bằng vé sudo; tiến trình nó để lại bị
  dừng; git của bộ cài bỏ qua `~/.gitconfig`; bộ cài của shell chạy từ đúng commit root tự tải về.
- SDK .NET: `~/.dotnet/tools` đứng sau thư mục hệ thống trong `PATH`; shell đăng nhập không phải fish cũng thấy `dotnet`
  (`/etc/profile.d/hoangducdt-dotnet.sh`); bộ cài nhắc đăng xuất rồi đăng nhập lại.
- Duyệt PKGBUILD: gói đã chọn "Không duyệt" không bị hỏi lại khi đổi lựa chọn ở trang Tóm tắt.
- `fprintd` không còn được cài trên máy không có đầu đọc vân tay (shell được cài với mọi nhóm tuỳ chọn trừ nhóm vân tay,
  việc này do module "Cảm biến vân tay" quyết định).
