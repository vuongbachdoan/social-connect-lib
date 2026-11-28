---
inclusion: always
---

# Công nghệ và kiểm thử

## Stack

- Swift 5 language mode, chỉ import `Foundation`. Không phụ thuộc bên thứ ba, không UIKit/SwiftUI/
  CoreLocation/Combine — thư viện phải build và test được trên macOS thuần, không cần Xcode
  project của app tiêu thụ nào.
- Platforms: iOS 16+ và macOS 13+ (khai báo trong `Package.swift`).
- Swift Package Manager là công cụ build/test/phân phối duy nhất. Không có `.xcodeproj` trong
  repo này.

## Lệnh kiểm thử

| Việc | Lệnh |
| --- | --- |
| Build | `swift build` |
| Chạy toàn bộ test | `swift test` |
| Chỉ test thuộc tính | `swift test --filter PropertyTests` |
| Chỉ benchmark | `swift test --filter PerformanceTests` |

CI (`.github/workflows/ci.yml`) chạy `swift build` rồi `swift test` trên `macos-latest`, chỉ khi
`push`/`pull_request` nhắm vào `main`, vì mỗi lần chạy tốn phút CI macOS.

## Nguyên tắc kiểm thử

- **Dữ liệu tổng hợp, có seed.** Không commit dữ liệu người dùng thật, ảnh chụp production hay
  tên thật. `TestSupport.swift` sinh ứng viên/lịch sử giả bằng generator có seed, để test thuộc
  tính fail được replay.
- **Bốn lớp test, mỗi lớp bắt một loại lỗi khác nhau:**
  1. *Unit* — hành vi theo từng điều khoản yêu cầu (ví dụ "người dùng chưa có lịch sử vẫn có
     danh sách").
  2. *Property* — 10 tính chất bất biến (khoảng giá trị, tất định, thứ tự, giới hạn, loại trừ,
     đơn điệu theo khoảng cách, tín hiệu thiếu không lỗi, số lượng lý do, dữ liệu xấu không crash,
     công tắc tắt) kiểm trên đầu vào sinh ngẫu nhiên.
  3. *Golden* — vài kịch bản cố định để bắt thay đổi điểm số ngoài ý muốn khi sửa công thức.
  4. *Performance* — benchmark 500 ứng viên / 5.000 bản ghi lịch sử, mục tiêu dưới 50 ms.
- **Đo trước khi tin.** Số liệu hiệu năng trong README được đo trên Mac; đo lại trên thiết bị iOS
  thấp nhất mà app tiêu thụ hỗ trợ trước khi dựa vào đó.

## Phát hành

- Semantic versioning, lịch sử ở `CHANGELOG.md` theo định dạng Keep a Changelog.
- Tag phát hành tạo qua GitHub Release (không qua `git tag` cục bộ nếu máy build thiếu GPG secret
  key để ký tag).
- Trước khi push lên remote công khai: quét `git log -p` và cây file tìm khóa, thông tin cấu
  hình, tên miền nội bộ hay đường dẫn tới mã nguồn của bất kỳ app tiêu thụ nào (xem
  `.kiro/specs/suggestion-engine-library/requirements.md`, Yêu cầu 8.5).
