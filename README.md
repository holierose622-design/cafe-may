# Café Mây cho Windows 11 x64

## Mở quán

Giải nén toàn bộ ZIP vào một thư mục cố định rồi mở CafeMay.exe. Giữ WebView2Loader.dll cạnh tệp EXE. Đây là bản thử cho Intel và AMD, chưa ký Authenticode. Các tài nguyên của quán, chữ Itim và âm thanh đều có sẵn. Bong bóng web dùng Microsoft Edge WebView2 Runtime của máy khi bạn mở trang lần đầu.

Đặt tên phiên và số phút học. Khi nghe ting, thời gian vẫn thuộc pha đang chạy đến lúc bạn bấm xác nhận trên đầu chibi hoặc trong cửa sổ quán. Trong Cài đặt có bốn mục Phiên học, Chibi, Trang web và Ghi chú. Chọn Trợ lý để chibi luôn ở trên desktop. Kéo chibi để di chuyển, nhấp phải để mở menu hoặc thêm web. Trong bong bóng, bấm tên trang để chuyển, kéo nút góc dưới phải để đổi cỡ. Nút thu gọn giữ trang, nút × đóng các trang đã mở. Dấu + trong bong bóng mở ngay trang vừa lưu. Xoá một trang trong Cài đặt vẫn giữ nội dung các trang khác.

Ghi chú và cài đặt được lưu trong %LOCALAPPDATA%\CafeMay. Thư mục Sessions chứa các bộ ghi chú. Khi đặt nhắc việc, Windows Task Scheduler đăng ký lịch cho tài khoản đang dùng. Giữ EXE tại vị trí đã giải nén để lịch gọi được app. Khi máy tắt hoặc tài khoản chưa đăng nhập, thông báo có thể đến muộn. Khi mở lại quán, nhắc việc đến hạn vẫn chờ xác nhận. Lời nhắn định kỳ chỉ xuất hiện trên chibi.

## Kiểm tra trên máy Windows

Mở quán rồi nhấp đúp Kiem-tra-Windows.cmd trong thư mục vừa giải nén. Tệp này chạy phép kiểm đồng hồ, ghi và đọc dữ liệu mẫu trong thư mục tạm, đăng ký và huỷ một lịch thử, kiểm tra phiên bản WebView2. Công cụ mở hai trang trắng trong hồ sơ tạm để kiểm tra việc chuyển trang, thu gọn, đổi kích thước và xoá một trang khi trang kia còn mở. Kết quả nằm ở mục web_cache_and_resize trong tệp JSON. Nếu quán đang mở, công cụ cũng lấy mẫu RAM của app và CPU trong ba giây. CPU tính theo một lõi, RAM là working set của tiến trình Café Mây. Tiến trình WebView2 của các trang đang mở được Windows tính riêng. Cửa sổ lệnh in đường dẫn tệp JSON để gửi kết quả. Có thể chạy lần thứ hai sau khi thu nhỏ quán và ẩn chibi để so sánh.

Các thao tác cần thử riêng trên desktop:

1. Đặt flow một phút. Thử tạm dừng, tiếp tục, đợi quá giờ rồi xác nhận. Kiểm tra tiếng chuông, giờ thực học, tên phiên và tổng kết.
2. Kéo chibi qua màn hình, thu nhỏ quán và mở ghi chú từ chibi. Thử bật lời nhắn, làm tối nền, thu gọn và đổi cỡ bong bóng. Chuyển qua lại hai trang để kiểm tra trạng thái cuộn hoặc nội dung đã nhập.
3. Tạo nhắc việc trong phiên, chọn bỏ ghi chú rồi thoát. Chờ đến giờ, kiểm tra thông báo của Windows. Mở lại quán và bấm Đã xem. Với một ghi chú khác, kiểm tra ngày, lưu/xoá thư mục và việc huỷ lịch.
4. Cho máy ngủ trong một flow rồi mở lại. Đối chiếu thời gian thực học trước và sau khi ngủ. Kiểm tra chữ tiếng Việt, chuyển động khi pause, mũ, tay cầm tách và đuôi mèo.

## Build từ mã nguồn

Máy phát triển Windows cần Rust cho x86_64-pc-windows-msvc, Visual Studio Build Tools có Desktop development with C++, Windows SDK và Python 3 để đóng ZIP. Từ thư mục Windows, chạy:

    cargo test --locked
    python build.py

ZIP được tạo ở Windows/dist. Để cross-build từ máy khác, cài Rust target x86_64-pc-windows-gnullvm và LLVM-MinGW x64, đưa bộ công cụ vào PATH, đặt CARGO_TARGET_X86_64_PC_WINDOWS_GNULLVM_LINKER thành x86_64-w64-mingw32-clang rồi chạy:

    python3 build.py --target x86_64-pc-windows-gnullvm

Windows dùng chung Clock/session.rs và Assets với bản Mac. Giao diện, âm thanh, trình nhắc và WebView của Windows nằm trong thư mục Windows. Giao diện quán dùng Rust và OpenGL. Các lớp đồ hoạ dùng chung texture giữa quán và chibi. App giới hạn yêu cầu vẽ hoạt ảnh ở khoảng 24 khung/giây và giảm cập nhật khi thu nhỏ. Các trang web sử dụng cùng thư mục dữ liệu WebView2 của người dùng.
