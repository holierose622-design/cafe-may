# Café Mây

**[Tải Café Mây 1.1 cho Mac Apple Silicon](https://github.com/holierose622-design/cafe-may/releases/download/v1.1/CafeMay-1.1-macOS-arm64.zip)** · Yêu cầu macOS 13 trở lên.

Giải nén tệp ZIP, kéo Café Mây vào Applications rồi mở app. Đây là bản thử nghiệm ký ad hoc, chưa được Apple notarize.

 Điền tên, chọn số phút học mỗi flow rồi bấm **Bắt đầu phiên học**. Kéo thân chibi để dời cửa sổ nổi. Có thể thu nhỏ cửa sổ quán và tiếp tục dùng app khác. Bấm biểu tượng loa ở góc dưới cảnh quán để bật hoặc tắt chuông.

## Tiếp tục dự án

Đọc [hồ sơ dự án và nhật ký yêu cầu](PROJECT_RECORD.md) để theo dõi các quyết định hiện hành và cách kiểm tra.

**Tạm dừng pha** giữ chỗ trong flow. **Huỷ phiên** mở bước lưu ghi chú nếu có rồi hiển thị tổng kết. Nhấn biểu tượng ghi chú phía trên bên phải hoặc nhấp đúp chibi để ghi; chọn đồng hồ để đặt nhắc việc. Ghi chú đã lưu nằm trong thư mục tên phiên ở trình ghi chú.

Vào **Cài đặt → Lời nhắn của chibi** để đặt khoảng cách, nội dung, thứ tự và hiệu ứng làm tối màn hình.

Nhấp đúp chibi mở riêng khung ghi chú. Lời nhắn hiện sau ba bong bóng nhỏ. Nhắc việc ở dưới chân chibi cho tới khi bấm **Đã xem**. Khi chibi sát mép màn hình, hộp hiện bên cạnh để vẫn bấm được. Khi đặt nhắc việc, cho phép Café Mây gửi thông báo macOS để nhận khi đã thoát. Lịch nhắc được lưu ngay, kể cả khi sau đó bạn bỏ ghi chú nháp. Khi mở lại, app hiện những việc đã lưu đến hạn mà bạn chưa xác nhận.

Ngoài phiên, bạn có thể mở ghi chú, đặt giờ và nhập tên thư mục khi lưu. Dùng nút thùng rác để xoá một ghi chú hoặc **Xoá thư mục** để xoá cả bộ và các nhắc việc tương ứng.

Trong **Cài đặt → Chế độ trợ lý**, chọn tác vụ nhấp đúp chibi. Nhấp phải để chọn tác vụ ngay dưới chân chibi. Sát mép dưới, menu nằm ngay trên nhân vật. ChatGPT, Gemini và Messenger mở thành bong bóng cạnh chibi. Kéo thanh trên để di chuyển. Kéo các vạch chéo ở góc dưới bên phải để chỉnh chiều rộng và chiều cao, hoặc chọn Nhỏ, Vừa, Lớn trong mục Cỡ. Bong bóng ghi nhớ kích thước đã chọn. Nhấp một lần vào chibi để thu gọn hoặc mở lại trang vừa dùng. Chọn tên dịch vụ ở đầu bong bóng để đổi qua lại. Mỗi dịch vụ đã mở giữ trang trong bộ nhớ đến khi bấm × để đóng cả bong bóng. Khi dịch vụ yêu cầu đăng nhập bằng trình duyệt, dùng **Mở trong trình duyệt**.

## Đồng hồ

- Mặc định học 25 phút, nghỉ 5 phút. Sau mỗi bốn flow đã chuyển sang nghỉ, khoảng nghỉ mặc định là 15 phút.
- App tính lại giờ nghỉ từ thời gian **thực học**, kể cả phần quá giờ. Làm tròn thời gian học đến phút gần nhất, rồi dành một phút nghỉ cho mỗi nhóm năm phút học đã bắt đầu. Nghỉ thường giới hạn trong 1–15 phút. Nghỉ dài gấp ba lần, trong khoảng 15–30 phút. Ví dụ, học 35 phút thì nghỉ 7 phút hoặc 21 phút nếu vừa hoàn thành flow thứ tư.
- Đây là quy tắc thiết kế của app. Các thí nghiệm năm 2025 và 2026 cho thấy hiệu quả của thời điểm nghỉ phụ thuộc vào người học và nhiệm vụ. [Smits và cộng sự, 2025](https://doi.org/10.3390/bs15070861) · [Nghiên cứu so sánh hai cách nghỉ, 2026](https://doi.org/10.3390/bs16071158)
- Hết giờ, app phát một tiếng chuông và hiện nút xác nhận trên đầu chibi. Tiếng chuông khi hết giờ nghỉ ngân lâu hơn. Đồng hồ hiển thị dấu **+** cho phần quá giờ. Mỗi lần xác nhận bắt đầu một pha mới.
- Thời gian dựa trên đồng hồ đơn điệu `CLOCK_UPTIME_RAW` của macOS. Khi máy ngủ, đồng hồ tạm dừng. Kết thúc hoặc thoát app sẽ lưu tổng kết phiên gần nhất trên máy.

## Mã nguồn và asset

Lõi tính giờ viết bằng Rust. Giao diện dùng SwiftUI, bảng nổi dùng AppKit, hoạt ảnh phát bằng Core Animation. App chạy ngoại tuyến và đóng gói sẵn cả hình lẫn âm thanh. Để build từ source cần Swift Command Line Tools và Rust có `u64::div_ceil`.

```sh
./script/build_and_run.sh --test
./script/build_and_run.sh --build
./script/build_and_run.sh
```

Ảnh gốc nằm ở `Assets/cafe.png`. Các lớp Spine ban đầu nằm trong `Art/Spine`. Cảnh quán và overlay cùng dùng các bộ phận trong `Assets/Rig`. App xoay và tịnh tiến từng khớp bằng Core Animation. Mũ và tóc nằm trên cùng lớp đầu. Lớp vá thân áo nằm dưới các khớp đầu và cánh tay. Mèo nằm ngủ dưới chân chibi, chỉ khớp đuôi chuyển động trong một đoạn ngắn của mỗi chu kỳ 17 giây. Chu kỳ overlay dài 36 giây. Font Itim và giấy phép được đóng gói trong `Assets/Fonts`.

Công cụ tạo asset chỉ dùng ở bước dựng. `script/bake_art.py` nhận hai đối số. `--spine` trỏ đến checkout Genielabs bên dưới để chạy `build_spine_json.py` và `make_atlas.py`. Để tạo binary cho `--sheet`, đặt `script/sheet.go` ở `cmd/cafe-sheet/main.go` trong checkout RevoTale, sau đó chạy `go build -o /tmp/cafe-sheet ./cmd/cafe-sheet` từ checkout đó. Dùng Python có Pillow và NumPy. Hàm `AssembleHorizontalSheet` của RevoTale ghép các khung nguồn, giữ màu và độ trong suốt. [Genielabs 702b716](https://github.com/GenielabsOpenSource/spine-animation-ai/tree/702b71689cac826efee942ee4564fef9560d6ef8) · [RevoTale 90c433e](https://github.com/RevoTale/2d-game-sprites-ai-gen/tree/90c433e0444280b4f06b83ea416ae65a74e3ee3d)
