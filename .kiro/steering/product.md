---
inclusion: always
---

# Sản phẩm: social-connect-lib

`social-connect-lib` (module Swift `SocialConnect`) là một thư viện chấm điểm/xếp hạng nhỏ,
không phụ thuộc gì ngoài `Foundation`, dành cho các app mạng xã hội kiểu "check-in địa điểm".
Thư viện xếp hạng hai thứ:

- **Địa điểm** người dùng có khả năng muốn check-in ngay bây giờ.
- **Người** người dùng có thể muốn kết nối làm bạn.

Thư viện là một hàm chấm điểm thuần: nhận dữ liệu app đã có sẵn và được phép đọc, trả về danh
sách đã xếp hạng kèm lý do máy đọc được, và không làm gì khác — không mạng, không ghi đĩa,
không truy cập vị trí, không giao diện, không machine learning.

## Vì sao thư viện tồn tại

Logic xếp hạng "gợi ý cái gì" bị tách khỏi app gốc (một app check-in địa điểm đóng nguồn,
tiếng Việt) để:

1. Có thể kiểm thử độc lập trên macOS CI mà không cần Xcode project của app.
2. Công khai mã nguồn mà không làm lộ thương hiệu, backend hay chuỗi giao diện của app gốc.
3. Buộc ranh giới quyền riêng tư nằm ở mức kiểu dữ liệu (xem `.kiro/specs/suggestion-engine-library/requirements.md`,
   Yêu cầu 4): kiểu đầu vào chỉ nhận số liệu tổng hợp (số bạn chung, số lượt ghé), không bao giờ
   nhận danh tính bên thứ ba, danh bạ hay dữ liệu riêng tư của người khác.

## Nguyên tắc thiết kế không được phá vỡ

- **Thuần và tất định.** Cùng đầu vào + cấu hình + đồng hồ → cùng kết quả. Không đọc `Date()`
  trực tiếp; luôn qua `SuggestionClock`.
- **Không I/O.** Không mạng, không file, không `UserDefaults`/Keychain, không log dữ liệu người
  dùng. App gọi là bên giữ trạng thái (bật/tắt, danh sách đã bỏ qua).
- **Rule-based, giải thích được.** Không mô hình học máy, không file model. Mỗi gợi ý có 1–3 lý
  do dạng enum ổn định (`nearby`, `mutualFriends`, ...), không phải điểm số mờ.
- **Tín hiệu thiếu không phải lỗi.** Một tín hiệu vắng mặt (ví dụ chưa có vị trí) chỉ làm giảm độ
  tin cậy của điểm, không loại ứng viên và không làm hàm lỗi.
- **Allow-list, không block-list, cho dữ liệu nhạy cảm.** Kiểu đầu vào (`VenueCandidate`,
  `PersonCandidate`, ...) chỉ có đúng các trường được liệt kê trong spec. Thêm trường mới có thể
  mang theo dữ liệu nhạy cảm cần được duyệt rõ ràng, không được âm thầm thêm.

## Tài liệu liên quan

- [requirements.md](specs/suggestion-engine-library/requirements.md),
  [design.md](specs/suggestion-engine-library/design.md),
  [tasks.md](specs/suggestion-engine-library/tasks.md) — spec đầy đủ đã dẫn tới code hiện tại.
- [README.md](../README.md) (cài đặt, ví dụ dùng), [CONTRIBUTING.md](../CONTRIBUTING.md) (nguyên
  tắc đóng góp, allow-list kiểu dữ liệu), [CHANGELOG.md](../CHANGELOG.md) (lịch sử theo semver).
