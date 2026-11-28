# Kế hoạch triển khai thư viện social-connect-lib

Phần backend và tích hợp vào một app cụ thể (lớp chuyển đổi dữ liệu, giao diện, migration) thuộc spec riêng của app tiêu thụ thư viện này và không lặp lại ở đây. Dấu `*` là task test hoặc kiểm tra, vẫn nằm trong phạm vi nhưng có thể làm sau task code liền kề.

## Tasks

- [x] 1. Dựng folder và repo git của thư viện
  - [x] 1.1 `git init` riêng, `.gitignore`, `Package.swift` (swift-tools-version 5.9, iOS 16, macOS 13, `swiftLanguageVersions: [.v5]`, library product `SocialConnect`). Xem yêu cầu 1, 8.
  - [x] 1.2 Thêm `LICENSE` MIT. Xem yêu cầu 8.1.
  - [x] 1.3 Loại thư mục này khỏi theo dõi trong repo của app tiêu thụ (ví dụ `.gitignore`). Xem yêu cầu 8.6.
- [x] 2. Kiểu công khai và tiện ích thuần
  - [x] 2.1 Implement `SuggestionID`, `Coordinate`, `SuggestionClock` và `SystemClock`. Xem yêu cầu 5.5, 6.3.
  - [x] 2.2 Implement `SuggestionReason`, `ReasonDetail`, `Suggestion` và `SuggestionResult`. Xem yêu cầu 5.1.
  - [x] 2.3 Implement `SuggestionConfiguration` với giá trị mặc định, xác thực trọng số không âm và tổng khác 0. Khởi tạo trả lỗi, không `fatalError`. Xem yêu cầu 5.3.
  - [x] 2.4 Implement `Geo` (haversine, kiểm tra tọa độ hợp lệ) và `Normalization` (`exp` decay, `log` chuẩn hóa, kẹp về `[0, 1]`).
  - [x]* 2.5 Write unit tests cho `Geo` và `Normalization`, gồm NaN, vô hạn, ngoài khoảng và biên.
- [x] 3. Gợi ý địa điểm
  - [x] 3.1 Implement `VenueContext`, `VenueCandidate`, `VisitRecord` và `TimeAffinity` (khoảng cách giờ theo vòng 24 giờ, loại ngày thường hoặc cuối tuần theo múi giờ). Xem yêu cầu 2.3.
  - [x] 3.2 Implement `VenueScorer`: chuẩn hóa tín hiệu, điểm có trọng số trên tín hiệu có mặt, hệ số tin cậy, chống lặp, lý do. Xem yêu cầu 2.1 đến 2.7, 5.2.
  - [x]* 3.3 Write property test — điểm thuộc `[0, 1]`, không NaN (Property 1)
  - [x]* 3.4 Write property test — đơn điệu theo khoảng cách (Property 6)
  - [x]* 3.5 Write property test — bỏ một tín hiệu không gây lỗi, và mỗi gợi ý có 1 đến 3 lý do xếp theo đóng góp giảm dần (Properties 7 & 8)
  - [x]* 3.6 Write unit tests: người dùng chưa có lịch sử (yêu cầu 2.5), chống lặp trong và ngoài cửa sổ (2.7), ngoài bán kính và địa điểm bị bỏ qua (2.6).
- [x] 4. Gợi ý bạn bè
  - [x] 4.1 Implement `PersonCandidate`, `PersonExclusions` và `PersonScorer`. Xem yêu cầu 3.1 đến 3.6.
  - [x]* 4.2 Write property test — không id nào trong `PersonExclusions` xuất hiện trong kết quả (Property 5)
  - [x]* 4.3 Write unit tests: từng nhóm loại trừ riêng, lý do `mutualFriends` kèm số lượng, `sharedPlans` giảm theo thời gian.
- [x] 5. Engine, xếp hạng và công tắc
  - [x] 5.1 Implement xếp hạng (điểm giảm dần, hòa theo `rawValue`, cắt theo `limit`, tối đa 3 lý do) và `SuggestionEngine` với hai hàm `suggestVenues` và `suggestPeople`. Xem yêu cầu 5.2, 5.4.
  - [x] 5.2 Đếm `skippedInvalidCount` cho tọa độ không hợp lệ, id rỗng và giá trị âm. Xem yêu cầu 6.2.
  - [x] 5.3 Hai công tắc cấu hình trả kết quả rỗng ngay đầu hàm. Xem yêu cầu 4.6.
  - [x]* 5.4 Write property test — tất định, kể cả khi hoán vị ứng viên (Property 2)
  - [x]* 5.5 Write property test — thứ tự điểm và giới hạn `limit` (Properties 3 & 4)
  - [x]* 5.6 Write property test — dữ liệu xấu không crash (Property 9) và công tắc tắt (Property 10)
  - [x]* 5.7 Write golden tests với vài kịch bản cố định để bắt thay đổi điểm ngoài ý muốn.
  - [x]* 5.8 Write benchmark: 500 ứng viên, 5.000 bản ghi, so với mục tiêu 50 ms. Xem yêu cầu 6.1.
- [x] 6. Checkpoint — `swift build` và `swift test` pass trên macOS.
- [x] 7. Tài liệu và CI mã nguồn mở
  - [x] 7.1 Viết `README.md` (mục tiêu, cài đặt qua SPM, ví dụ cho từng loại gợi ý, cam kết riêng tư), `CONTRIBUTING.md`, `SECURITY.md`, `CHANGELOG.md`. Xem yêu cầu 8.1, 8.2.
  - [x] 7.2 Thêm `.github/workflows/ci.yml` chạy `swift build` và `swift test` trên `macos-latest`, chỉ với `pull_request` và `push` lên `main`. Xem yêu cầu 8.4.
  - [x] 7.3 Quét cây file và `git log -p` tìm khóa, plist, tên miền nội bộ, đường dẫn tới mã của app tiêu thụ. Xem yêu cầu 8.3, 8.5.
- [x] 8. Phát hành
  - [x] 8.1 Tạo repo GitHub `vuongbachdoan/social-connect-lib`, công khai, giấy phép MIT phát hiện được ở mục About. `swift build`/`swift test` pass trước khi push, `.build` đã dọn. CI tự chạy trên lần push đầu.
  - [x] 8.2 Gắn tag phát hành `0.1.0` (qua GitHub Release, không qua `git tag` cục bộ vì máy build thiếu GPG secret key để ký tag). Xem yêu cầu 8.7.
- [x] 9. Tín hiệu tần suất theo thời gian suy giảm
  - [x] 9.1 Thêm `VisitRecord.dwellDuration` và `SuggestionConfiguration.goldenDwellThreshold` (mặc định 5 phút): một lần hiện diện phát hiện thụ động ngắn hơn ngưỡng này là lướt qua, không phải một lần ghé, và bị loại khỏi tín hiệu tần suất và hợp giờ.
  - [x] 9.2 Đổi tín hiệu tần suất ghé thăm từ đếm thô sang tổng suy giảm theo nửa đời (`visitRecencyHalfLifeDays`, mặc định 30 ngày), giống cách suy giảm độ gần của lịch hẹn chung đã có cho gợi ý bạn bè.
  - [x]* 9.3 Cập nhật golden test cho điểm địa điểm đổi do thay đổi công thức, và thêm test riêng cho ngưỡng dwell.
- [x] 10. Checkpoint — `swift test` pass sau khi đổi công thức tần suất; `CHANGELOG.md` ghi thay đổi điểm số.
