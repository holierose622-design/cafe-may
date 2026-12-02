# Hồ sơ dự án Café Mây

Cập nhật ngày 02/12/2026. Mục tiêu là một quán học chạy cục bộ trên Mac có bạn đồng hành chibi. Hồ sơ ghi lại các quyết định của người dùng theo thứ tự. Xem README để build và xem công thức giờ nghỉ chi tiết.

## Nhật ký yêu cầu

| Lần | Quyết định hiện hành | Quyết định cũ hoặc chi tiết cần nhớ |
|---|---|---|
| 1 | Mac Apple Silicon, Rust cho đồng hồ; AppKit/SwiftUI cho giao diện và overlay. Chạy ngoại tuyến, ưu tiên nhẹ. Đặt tên phiên và số phút học cho từng flow. | Giữ PNG quán do người dùng cung cấp làm nguồn; tách các lớp để chuyển động. RevoTale và Genielabs là công cụ dựng asset. |
| 2 | Đến hạn học có một tiếng ting; đến hạn nghỉ có một tiếng ngân dài hơn. Thời gian thực tế, kể cả quá giờ, thuộc pha cũ đến khi người dùng xác nhận. | Gập máy loại thời gian ngủ khỏi đồng hồ. Lặp đến khi kết thúc và tổng kết giờ học, nghỉ. |
| 3 | Cửa sổ nổi kéo được trên các app/Spaces. Giờ, nhắc chuyển pha và nút xác nhận lớn ở trên đầu. | Kéo bằng chuyển động chuột. Nhấp đúp dành cho ghi chú. |
| 4 | Cảnh trong app là toàn cảnh quán. Chibi uống trà, dùng cùng màu áo và tỉ lệ ở cả hai cảnh; rig xoay khớp với nhịp sin, có lớp thân bù khi nâng tay/ngả người. | Các thử nghiệm sprite nhiều góc, video, chibi chạy và bắt mũ bay đã được thay thế. Mũ gắn vào đầu và tóc. Mèo nằm ngủ ở chân chibi, thỉnh thoảng vẫy đuôi trong cả hai cảnh. Biểu tượng tên quán dùng tách viền xanh của chibi. |
| 5 | Font Itim Việt hóa do người dùng chọn từ Google Fonts; đóng gói font và dùng trực tiếp trong giao diện. | Itim thay yêu cầu ban đầu về font Aesthetic. |
| 6 | Cài đặt cho phép ẩn chibi, tắt chuông, dùng giờ nghỉ tự đặt hoặc Mặc định theo thời gian thực học. Cứ bốn flow có nghỉ dài. | Thay đổi thời lượng áp dụng từ lần nghỉ tiếp theo. Khi ẩn overlay, người dùng vẫn xác nhận pha trong cửa sổ chính. Cài đặt phải tồn tại qua lần khởi động mới. |
| 7 | Tạm dừng ở cả học và nghỉ. Tiếp tục giữ nguyên pha, tổng giờ và phần quá hạn. | Huỷ phiên dùng nút đỏ chữ trắng bo góc cạnh bánh răng. Khi tạm dừng có thêm nút huỷ ngay dưới nút quay lại pha. Huỷ vẫn tạo tổng kết. |
| 8 | Ghi chú theo flow và loại pha. Mở từ góc trên phải hoặc nhấp đúp chibi. Khi pha có ghi chú kết thúc, mời xem ghi chú của chính pha đó. | Đồng hồ trong trình ghi chú mở giờ báo thức và tên việc. Bấm ngày để nhập dd/mm/yyyy. Công tắc ghi chú/báo thức nằm trong Cài đặt. |
| 9 | Khi kết thúc phiên có ghi chú, hỏi lưu, bỏ hoặc quay lại. Thư mục mang tên phiên và xuất hiện trong giao diện ghi chú. | Dùng mã riêng sau tên thư mục để hai phiên trùng tên không ghi đè nhau. Ghi chú nháp giữ trong bộ nhớ tới lúc chọn lưu. |
| 10 | Thoại chibi là tùy chọn; có khoảng cách theo phút, mặc định một câu, nút thêm câu, luân phiên hoặc ngẫu nhiên. | Thoại dưới bong bóng giờ. Có tùy chọn làm tối nền ngay tại vị trí chibi. Trong lúc tạm dừng hoặc chờ xác nhận pha, ưu tiên đồng hồ. |
| 11 | Giữ chibi tại vị trí đã kéo. Thoại chỉ xuất hiện ở chibi, qua ba bong bóng nhỏ. Nhấp đúp mở riêng cửa sổ ghi chú. | Nhắc việc ở dưới chân đến khi bấm Đã xem. Sát mép màn hình thì hộp né sang bên. Khi thoát app, nhắc việc đã lưu và quá hạn được đưa lại vào hàng chờ ở lần mở sau. |
| 12 | Cho phép ghi chú và hẹn việc ngoài phiên. Khi lưu, hỏi tên thư mục, cho dùng lại thư mục có sẵn. Có xác nhận khi xoá từng ghi chú hoặc cả thư mục. | Thư mục tồn tại qua các phiên. Xoá thủ công huỷ nhắc việc tương ứng. Bỏ bản nháp khi kết thúc phiên vẫn giữ nhắc việc. |
| 13 | Nhắc việc phải tới hạn cả khi đã thoát. Lưu lịch ngay lúc đặt và đăng ký thông báo cục bộ với macOS. | Thay quy tắc chỉ hẹn trong app của lần 11. macOS cần quyền thông báo. Khi mở lại, chibi vẫn hiển thị việc chưa xác nhận. Thoại định kỳ chỉ xuất hiện ở chibi. |
| 14 | Chế độ trợ lý giữ chibi trên desktop ngoài phiên và dùng được thoại định kỳ. Cài hành động nhấp đúp và nhấp phải để chọn nhanh ghi chú, ChatGPT, Gemini hoặc Messenger. | Cửa sổ WKWebView tạo khi mở, đổi kích thước được. Ẩn giữ trang, đóng giải phóng view. Pha làm việc hiện tên phiên trên chibi. |
| 15 | WebView trên Mac dùng chibi như chat head của Messenger Android. Mở bong bóng bo tròn cạnh nhân vật, bấm chibi một lần để thu gọn hoặc mở lại. | Thay cửa sổ có thanh tiêu đề chuẩn. Giữ chức năng nhấp đúp, nhấp phải, kéo và đổi kích thước. |
| 16 | Mở riêng bong bóng khi đang dùng ứng dụng khác. Menu chuột phải ở ngay dưới chân chibi, chuyển lên trên nếu sát mép dưới. Chọn dịch vụ ngay trên bong bóng. | Mỗi dịch vụ đã dùng giữ WebView riêng đến khi đóng bong bóng. Mở trang theo nhu cầu, gộp cập nhật overlay và chỉ dựng nhân vật desktop khi cần hiện. |
| 17 | Chibi hiện hoạt ảnh cả khi làm trợ lý ngoài phiên. Bong bóng có tay nắm góc dưới phải và menu Cỡ, lưu kích thước đã chọn. | Giữ giới hạn theo màn hình, tôn trọng Reduce Motion và tạm dừng pha. |
| 18 | Lưu thêm URL HTTP/HTTPS để mở lại trong bong bóng, menu chibi hoặc làm tác vụ nhấp đúp. | Pause chỉ dừng đồng hồ. Hoạt ảnh tiếp tục khi overlay hiển thị, vẫn tôn trọng Reduce Motion của macOS. |
| 19 | Trong menu chuột phải của chibi có nút + cùng kiểu với các nút dịch vụ. Hộp nhập tên và đường dẫn tạo nút riêng sau khi lưu. Bong bóng cũng có nút +. | Tên dùng chung trong menu, bộ chọn trang và tác vụ nhấp đúp. Giữ các URL đã lưu ở bản cũ, dùng tên miền làm nhãn ban đầu. |
| 20 | Xoá từng web tự thêm trong Cài đặt → Trang web của bạn, nhận diện bằng tên và URL. | Gỡ nút và trang đã tải. Nếu web là tác vụ nhấp đúp, chuyển về Ghi chú hoặc ChatGPT khi ghi chú đang tắt. |
| 21 | Cài đặt có bốn nhóm: Phiên học, Chibi, Trang web, Ghi chú. Hiển thị chibi dùng một lựa chọn Ẩn / Theo phiên / Trợ lý. | Tự động là lựa chọn mặc định cho giờ nghỉ. Các điều khiển phụ hiện theo chế độ cha; thứ tự thoại chỉ hiện khi có nhiều câu. Giữ các khoá cài đặt cũ. |

## Bản đồ thực thi

| Khu vực | Đọc trước | Dữ liệu và quy tắc |
|---|---|---|
| Đồng hồ | Clock/session.rs, Clock/bridge.h, Sources/Cafe/Session.swift | Rust nhận mili giây máy thức. Swift trừ tích lũy các khoảng tạm dừng trước khi đọc, xác nhận hoặc kết thúc. Báo thức ghi chú dùng ngày giờ địa phương độc lập. |
| Cài đặt | Sources/Cafe/Preferences.swift, Settings.swift, Session.swift | Tệp settings.plist trong Application Support/CafeMay. Khoá khi hợp nhất thay đổi từng trường, ghi nguyên tử. Các giá trị cũ được đọc từ UserDefaults khi chưa có tệp. |
| Ghi chú | Sources/Cafe/Notebook.swift, NoteView.swift | Application Support/CafeMay/Sessions chứa các thư mục tên phiên và notes.json. Lịch nhắc lưu riêng trong settings.plist. BackgroundAlarms.swift đồng bộ lịch tương lai với macOS. Trạng thái Đã xem được ghi vào settings.plist. |
| Overlay, chat, mở lại cửa sổ | Sources/Cafe/App.swift, Views.swift | Dùng NSPanel nổi. Spotlight tối đa 10 giây mỗi lần; bấm lời nhắn để đóng sớm. Thiết lập thoại mặc định tắt, khoảng cách 10 phút. |
| Đồ họa và chữ | Sources/Cafe/Artwork.swift, CafeType.swift; Assets/Rig, Assets/Fonts | Assets/cafe.png là ảnh nguồn. Art/Spine lưu lớp và rig dựng ban đầu. Dải sprite/video cũ dùng để tham khảo lịch sử. |
| Đóng gói | script/build_and_run.sh, AppInfo.plist | dist/CafeMay.app. Không dùng dữ liệu thử để kết luận tùy chọn của người dùng hiện tại. |

## Kiểm tra khi bàn giao

- Chạy `./script/build_and_run.sh --test`. Rust kiểm chu kỳ, trần thời lượng, chuyển pha và quá giờ. Swift kiểm liên kết Rust, lưu cài đặt qua tiến trình mới, pause ở hai pha, pause quá giờ, thứ tự chat, lọc pha và đọc lại thư mục ghi chú.
- Chạy `./script/build_and_run.sh --build` rồi `codesign --verify --strict dist/CafeMay.app`.
- Trên desktop, kiểm tra trực quan font Itim, mũ và lớp thân khi nâng tách, mèo ngủ, cửa sổ nổi khi chuyển app, vị trí nút huỷ và nhấp đúp so với kéo rê.
- Với báo thức, kiểm tra thứ tự việc đến hạn, xác nhận và mở lại app, nhắc khi thu nhỏ quán, lưu/bỏ ghi chú và bật/tắt cài đặt. Với chat, kiểm tra màn hình thứ hai nếu có, giữ vị trí cả lúc nền tối mở và đóng và lời nhắc pha khi đang chat. Các phép kiểm giao diện này cần được ghi riêng với kết quả chạy tự động.

### Kết quả kiểm tra ngày 02/12/2026

Bản build qua kiểm tra chữ ký. Bốn kiểm thử Rust và kiểm thử Swift chạy thành công, gồm đọc lại cài đặt bằng tiến trình mới, tạm dừng học/nghỉ, chuyển pha quá giờ, chat theo thứ tự và lưu ghi chú theo pha. Trên giao diện thử riêng đã xác nhận hai vị trí Huỷ phiên, tổng giờ giữ ở 00:04 khi ghi chú trong lúc tạm dừng, hộp chọn giờ/ngày/tên việc, câu hỏi lưu bộ ghi chú và đọc lại nội dung từ thư mục sau khi kết thúc. Chưa xác minh việc macOS giao thông báo sau khi thoát app và hiệu ứng làm tối trên nhiều màn hình thực.

Trong bản trước khi có yêu cầu 11, phép thử AppKit riêng đã kích hoạt thoại đến hạn trên desktop, kiểm tra chibi ở tâm vùng hiển thị, số cửa sổ nền tối ứng với số màn hình đang nối và tọa độ chibi sau khi hết lời nhắn. Phép thử phát hiện lỗi dời vị trí khi đổi kích thước bong bóng. Sau khi sửa cách neo cửa sổ, cả ba điều kiện đều đạt.

Sau yêu cầu 11, kiểm thử AppKit trên desktop xác nhận tọa độ và kích thước chibi giữ nguyên khi bật nền tối, hộp thoại nằm trên đầu, nhắc việc nằm dưới chân và còn hiện sau khi thoại tắt. Cửa sổ ghi chú mở độc lập khi cửa sổ quán đang ẩn. Bấm Đã xem gỡ hộp nhắc. Kiểm thử Swift kiểm tra thêm thứ tự nhắc, bộ hẹn giờ cục bộ và đọc lại trạng thái đã xem.

Sau yêu cầu 12–14, kiểm thử Rust/Swift đã qua, gồm tạo và xoá thư mục ngoài phiên, xoá lẻ, bỏ nháp và đọc lại lịch nhắc. Phép thử desktop bằng bundle riêng đã xác nhận trợ lý ngoài phiên, menu chibi, ghi chú mở độc lập, cửa sổ web co giãn, dùng lại cùng WebView khi ẩn hoặc đổi dịch vụ và giải phóng WebView khi đóng. Chưa kiểm thử đăng nhập bằng tài khoản thật hoặc giao thông báo hệ thống sau khi thoát trên máy đã cấp quyền.

Sau yêu cầu 15, kiểm thử Rust/Swift và chữ ký đều đạt. Phép thử desktop với dữ liệu riêng xác nhận bong bóng mở sát chibi, nhận focus, có thể đổi kích thước, giữ cùng WebView sau khi thu gọn/mở lại và giải phóng view khi đóng.

Sau yêu cầu 16, kiểm thử Rust/Swift và kiểm tra chữ ký đều đạt. Trên desktop, Finder vẫn ở trước khi mở menu và bong bóng trong lúc cửa sổ quán còn mở. Phép thử với ba trang HTML cục bộ xác nhận menu sát dưới chân, trang đầu giữ nguyên biến JavaScript khi quay lại và view được giải phóng khi đóng. Thao tác gắn lại trang đã mở mất khoảng 2 ms trong lần đo này. Chưa đo thời gian tải mạng lần đầu của các dịch vụ thực.

Sau yêu cầu 17, các kiểm thử Rust/Swift và chữ ký đều đạt. Phép thử AppKit riêng đo được thay đổi vị trí khớp thân ở cả chế độ trợ lý ngoài phiên và pha học. Chuỗi sự kiện chuột gửi tới cửa sổ qua tay nắm đổi được cả chiều rộng và chiều cao, nội dung WKWebView co theo, kích thước được ghi và giữ sau khi thu gọn/mở lại.

Yêu cầu 18 được kiểm tra bằng build và test mô hình lưu URL, lọc địa chỉ trùng, đọc lại tùy chọn nhấp đúp. Không chạy kiểm thử desktop cho lần sửa này.

Yêu cầu 19 đã qua kiểm thử Rust/Swift, build và xác minh chữ ký. Kiểm thử dùng dữ liệu riêng cho tên nút đã lưu, URL trùng, tên rỗng, địa chỉ không hợp lệ và chuyển từ danh sách URL cũ. Chưa chạy kiểm thử thao tác giao diện cho lần sửa này.

Yêu cầu 20 đã qua kiểm thử Rust/Swift, build và xác minh chữ ký. Với dữ liệu thử riêng, đã kiểm tra xoá đúng URL khi hai nút trùng tên, lưu thay đổi sau khi mở lại và thay tác vụ nhấp đúp khi gỡ web đang chọn. Chưa kiểm thử thủ công thao tác trên desktop.

Yêu cầu 21 đã qua kiểm thử Rust/Swift, build và xác minh chữ ký. Kiểm thử bằng dữ liệu riêng đã kiểm tra cách đọc chế độ trợ lý từ cài đặt cũ và lưu, mở lại cả ba chế độ hiển thị. Chưa kiểm thử trực quan giao diện mới trên desktop.
