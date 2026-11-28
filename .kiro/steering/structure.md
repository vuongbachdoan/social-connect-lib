---
inclusion: always
---

# Cấu trúc repo social-connect-lib

| Đường dẫn | Trách nhiệm |
| --- | --- |
| `Package.swift` | Nguồn cấu hình SPM duy nhất: swift-tools-version 5.9, platforms iOS 16 / macOS 13, `swiftLanguageVersions: [.v5]`, một target thư viện (`SocialConnect`) và một target test. |
| `Sources/SocialConnect/Public/` | Toàn bộ bề mặt API công khai: `SuggestionEngine`, `SuggestionConfiguration`, `Identifiers` (`SuggestionID`, `Coordinate`), `VenueTypes`, `PersonTypes`, `Reason`, `Clock`. Đây là hợp đồng ổn định giữa các phiên bản major — xem `CONTRIBUTING.md` trước khi đổi tên hoặc kiểu ở đây. |
| `Sources/SocialConnect/Internal/` | Thuật toán không public: `Geo` (haversine, kiểm tra tọa độ), `Normalization` (các hàm chuẩn hóa `exp`/`log`), `TimeAffinity` (hợp giờ/loại ngày), `VenueScorer`, `PersonScorer`, `Scoring` (chấm điểm, xếp hạng, chọn lý do dùng chung cho cả hai scorer). |
| `Tests/SocialConnectTests/` | `FoundationTests` (Geo/Normalization), `VenueSuggestionTests`, `PersonSuggestionTests` (hành vi theo từng yêu cầu), `PropertyTests` (10 tính chất bất biến, đầu vào sinh ngẫu nhiên có seed), `GoldenTests` (kịch bản cố định bắt thay đổi điểm ngoài ý muốn), `PerformanceTests` (benchmark 500 ứng viên / 5.000 bản ghi), `TestSupport` (sinh dữ liệu giả). |
| `.kiro/specs/suggestion-engine-library/` | Spec đã dẫn tới code hiện tại: `requirements.md` (yêu cầu theo EARS-style), `design.md` (API, thuật toán, lý do mỗi quyết định), `tasks.md` (kế hoạch triển khai, đã đánh dấu hoàn tất). |
| `.kiro/steering/` | Ba file này: ngữ cảnh sản phẩm, cấu trúc repo, công nghệ/lệnh — nạp vào mọi phiên làm việc với Kiro trong repo này. |
| `.github/workflows/ci.yml` | `swift build` + `swift test` trên `macos-latest`, chạy khi `push`/`pull_request` lên `main`. |
| `README.md` | Cài đặt qua SPM, ví dụ dùng cho cả hai loại gợi ý, bảng tín hiệu/trọng số, cam kết riêng tư, hiệu năng đo được. |
| `CONTRIBUTING.md` | Phạm vi trong/ngoài, quy tắc nền (chỉ `Foundation`, không I/O, tất định, bảo vệ allow-list kiểu dữ liệu), quy trình pull request. |
| `SECURITY.md` | Cách báo lỗ hổng. |
| `CHANGELOG.md` | Theo [Keep a Changelog](https://keepachangelog.com) và semver — mọi thay đổi công thức chấm điểm phải ghi ở đây kèm lý do. |

## Cách tra source theo luồng

- **Thêm hoặc đổi một tín hiệu chấm điểm** (địa điểm hoặc người): sửa kiểu đầu vào ở
  `Public/VenueTypes.swift`/`PersonTypes.swift` nếu cần trường mới (qua allow-list, xem
  `CONTRIBUTING.md`), thêm trọng số/hằng số vào `Public/Configuration.swift`, chuẩn hóa tín hiệu
  trong `Internal/VenueScorer.swift`/`PersonScorer.swift`, rồi cập nhật bảng tín hiệu trong
  `README.md` và `.kiro/specs/suggestion-engine-library/design.md`. Mọi thay đổi công thức cần
  cập nhật `GoldenTests` và ghi vào `CHANGELOG.md` (xem quy tắc nền số 7 trong `CONTRIBUTING.md`).
- **Thêm một lý do gợi ý mới**: thêm case vào `SuggestionReason` (`Public/Reason.swift`) — giá trị
  thô là hợp đồng công khai, không đổi tên case đã phát hành trong cùng major version.
- **Đổi hành vi xếp hạng/giới hạn/loại trừ**: `Internal/Scoring.swift`.
- **Kiểm tra một thay đổi không phá vỡ tính bất biến**: chạy `swift test --filter PropertyTests`
  trước, vì test thuộc tính bắt lỗi rộng hơn test đơn vị.
