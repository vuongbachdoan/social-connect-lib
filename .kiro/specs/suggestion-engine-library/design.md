# Thiết kế thư viện gợi ý địa điểm check-in và kết nối bạn bè

> Trạng thái: dựa trên [requirements.md](requirements.md). Mô tả phần thuộc về thư viện `social-connect-lib`. Phần tích hợp vào một app cụ thể (lớp chuyển đổi dữ liệu, backend, giao diện) thuộc spec riêng của app tiêu thụ và không lặp lại ở đây.

## Tổng quan

Thư viện đứng độc lập, có ranh giới sở hữu rõ với bất kỳ app nào dùng nó.

| Phần | Vị trí | Công khai | Trách nhiệm |
| --- | --- | --- | --- |
| Thư viện `social-connect-lib` (module `SocialConnect`) | repo này | Có, giấy phép MIT | Chấm điểm, xếp hạng, giải thích. Không I/O. |
| Lớp tích hợp trong app tiêu thụ | Repo riêng của app | Không | Lọc dữ liệu theo quyền, chuyển đổi kiểu, lưu cài đặt và danh sách bỏ qua, hiển thị. |

```mermaid
flowchart LR
  subgraph App[App tiêu thụ - đóng, không thuộc repo này]
    Adapter[Lớp chuyển đổi<br/>lọc quyền + chuyển kiểu]
    UI[Giao diện]
  end
  subgraph Lib[social-connect-lib - MIT, repo này]
    Engine[SuggestionEngine]
    VS[VenueScorer]
    PS[PersonScorer]
  end
  Adapter --> Engine
  Engine --> VS
  Engine --> PS
  Engine --> UI
```

Dữ liệu chỉ đi một chiều vào thư viện. Thư viện không giữ tham chiếu tới app, và app không đọc trạng thái nội bộ của thư viện.

## Cấu trúc folder

```
social-connect-lib/
  Package.swift                 swift-tools-version 5.9, iOS 16, macOS 13, language mode 5
  LICENSE  README.md  CONTRIBUTING.md  SECURITY.md  CHANGELOG.md  .gitignore
  .github/workflows/ci.yml      swift build + swift test trên macOS
  Sources/SocialConnect/
    Public/    SuggestionEngine.swift  Configuration.swift  Identifiers.swift
               VenueTypes.swift  PersonTypes.swift  Reason.swift  Clock.swift
    Internal/  Geo.swift  Normalization.swift  TimeAffinity.swift
               VenueScorer.swift  PersonScorer.swift  Scoring.swift
  Tests/SocialConnectTests/      Unit, property, golden, benchmark
```

Thư viện chỉ import `Foundation`. Không có phụ thuộc bên thứ ba.

## API công khai

```swift
public struct SuggestionID: Hashable, Sendable, Comparable { public let rawValue: String }

public struct Coordinate: Sendable { public let latitude: Double; public let longitude: Double }

public struct SuggestionEngine: Sendable {
    public init(clock: any SuggestionClock = SystemClock())                       // cấu hình mặc định, không throw
    public init(configuration: SuggestionConfiguration,
                clock: any SuggestionClock = SystemClock()) throws                // throw SuggestionConfigurationError

    public func suggestVenues(context: VenueContext,
                              candidates: [VenueCandidate],
                              history: [VisitRecord] = [],
                              excluding: Set<SuggestionID> = [],
                              limit: Int = 5) -> SuggestionResult

    public func suggestPeople(candidates: [PersonCandidate],
                              excluding: PersonExclusions = PersonExclusions(),
                              limit: Int = 10) -> SuggestionResult
}

public struct SuggestionResult: Sendable {
    public let suggestions: [Suggestion]
    public let skippedInvalidCount: Int
}
public struct Suggestion: Sendable { public let id: SuggestionID; public let score: Double; public let reasons: [ReasonDetail] }
public struct ReasonDetail: Sendable { public let reason: SuggestionReason; public let count: Int? }
public enum SuggestionReason: String, Sendable, CaseIterable {
    case nearby, onYourMap, visitedOften, usualTimeOfDay, friendsVisited, popular   // địa điểm
    case mutualFriends, sharedPlans                                                  // bạn bè
}
public protocol SuggestionClock: Sendable { var now: Date { get } }
```

Kiểu đầu vào:

- `VenueContext`: `coordinate` (tùy chọn: `nil` khi chưa biết vị trí), `timeZone`, `maxRadiusMeters` (tùy chọn, ghi đè cấu hình).
- `VenueCandidate`: `id`, `coordinate`, `isOnUserMap: Bool?`, `friendVisitCount: Int?`, `communityCheckinCount: Int?`.
- `VisitRecord`: `venueID`, `date`, `dwellDuration: TimeInterval?`. Là lịch sử check-in (hoặc hiện diện phát hiện thụ động) của chính người dùng.
- `PersonCandidate`: `id`, `mutualFriendCount: Int?`, `sharedPlanCount: Int?`, `lastSharedPlanAt: Date?`.
- `PersonExclusions`: `selfID`, `friendIDs`, `pendingIDs`, `blockedIDs`, `dismissedIDs`.

Quyền riêng tư được thực thi ở mức kiểu. Kiểu đầu vào không có trường cho danh bạ, số điện thoại, danh tính bạn chung, địa điểm của người khác hay check-in riêng tư của người khác. `VisitRecord` chỉ mô tả lịch sử của chính người dùng. Điều này đáp ứng Yêu cầu 3.6 và 4.1 đến 4.3.

## Thuật toán chấm điểm

Mỗi tín hiệu được chuẩn hóa về `[0, 1]`. Điểm cuối là trung bình có trọng số trên các tín hiệu **có mặt**, rồi nhân hệ số tin cậy.

```
base       = Σ(w_i · s_i) / Σ(w_i)            với i thuộc các tín hiệu có mặt
confidence = 0.5 + 0.5 · Σ(w_i có mặt) / Σ(w_i tất cả)
score      = base · confidence                ∈ [0, 1]
```

Tín hiệu thiếu không làm lỗi và không kéo điểm xuống, nhưng làm giảm độ tin cậy (Yêu cầu 2.4). Người dùng chưa có lịch sử vẫn có khoảng cách, trạng thái map cá nhân và độ phổ biến, nên vẫn có danh sách (Yêu cầu 2.5).

**Địa điểm** (trọng số mặc định cộng lại bằng 1.0):

| Tín hiệu | Trọng số | Chuẩn hóa `s` | Lý do (khi `s ≥ 0.5`) |
| --- | --- | --- | --- |
| Khoảng cách `d` (haversine) | 0.30 | `exp(-d / 400m)` | `nearby` |
| Nằm trong map cá nhân | 0.15 | 1 nếu có, 0 nếu không | `onYourMap` |
| Tần suất tự ghé thăm (suy giảm theo nửa đời 30 ngày) | 0.15 | `min(1, ln(1+n') / ln(1+10))` | `visitedOften` |
| Hợp giờ và loại ngày | 0.15 | xem bên dưới | `usualTimeOfDay` |
| Bạn bè từng check-in `f` | 0.10 | `min(1, ln(1+f) / ln(1+5))` | `friendsVisited` |
| Phổ biến toàn app `p` | 0.15 | `min(1, ln(1+p) / ln(1+50))` | `popular` |

Hợp giờ: với các lần check-in của người dùng tại đúng địa điểm đó, mỗi lần đóng góp `exp(-Δh² / (2·1.5²))`, với `Δh` là chênh lệch giờ trong ngày theo vòng 24 giờ ở múi giờ của ngữ cảnh. Lần cùng loại ngày (ngày thường hoặc cuối tuần) tính hệ số 1, khác loại tính 0.5. `s` là trung bình các đóng góp. Không có lần check-in nào thì tín hiệu vắng mặt.

Một `VisitRecord` có `dwellDuration` dưới `goldenDwellThreshold` (mặc định 5 phút) được coi là lướt qua chứ không phải một lần ghé thật, và bị loại khỏi cả hai tín hiệu tần suất và hợp giờ. Bản ghi không có `dwellDuration` (ví dụ check-in chủ động) luôn được tính.

Chống lặp: nếu địa điểm có lần check-in gần nhất trong `repeatWindow` (mặc định 4 giờ) thì `score` nhân `repeatPenalty` (mặc định 0.3), hoặc bị loại khi cấu hình `repeatPolicy = .exclude` (Yêu cầu 2.7).

Ứng viên bị loại trước khi chấm: tọa độ không hợp lệ, `id` rỗng, ngoài `maxRadiusMeters` (mặc định 2.000 m), hoặc nằm trong `excluding`. Ứng viên không hợp lệ được cộng vào `skippedInvalidCount` (Yêu cầu 6.2).

**Bạn bè** (trọng số cộng lại bằng 1.0):

| Tín hiệu | Trọng số | Chuẩn hóa `s` | Lý do |
| --- | --- | --- | --- |
| Số bạn chung `m` | 0.60 | `min(1, ln(1+m) / ln(1+10))` | `mutualFriends` kèm `count = m` |
| Số lịch hẹn cùng tham gia `k` | 0.25 | `min(1, ln(1+k) / ln(1+5))` | `sharedPlans` kèm `count = k` |
| Gần đây của lịch hẹn gần nhất | 0.15 | `exp(-ngày · ln2 / 60)` | gộp vào `sharedPlans` |

Ứng viên là chính người dùng, bạn bè, đang chờ lời mời, bị chặn hoặc đã bị bỏ qua sẽ bị loại ngay cả khi có trong đầu vào (Yêu cầu 3.3 và 3.4).

**Lý do.** Đóng góp của tín hiệu là `w_i · s_i / Σ(w có mặt)`. Chỉ tín hiệu có `s ≥ 0.5` thành lý do. Lý do xếp theo đóng góp giảm dần, hòa thì theo `rawValue`, tối đa 3. Nếu không tín hiệu nào đạt ngưỡng thì lấy tín hiệu đóng góp lớn nhất, để mỗi gợi ý luôn có ít nhất một lý do (Yêu cầu 2.2).

**Thứ tự.** Điểm giảm dần, hòa thì `SuggestionID.rawValue` tăng dần. Hàm là hàm thuần của đầu vào, cấu hình và `clock.now`, nên kết quả lặp lại được (Yêu cầu 5.4 và 5.5).

**Độ phức tạp.** Thư viện chỉ mục lịch sử theo `venueID` một lần, `O(H)`, rồi chấm từng ứng viên, nên tổng là `O(H + C·v)` với `v` là số lần check-in tại địa điểm đó. Với 5.000 bản ghi và 500 ứng viên, đây là lượng tính toán rất nhỏ. Con số 50 ms (Yêu cầu 6.1) được kiểm bằng benchmark trong repo.

## Cấu hình

`SuggestionConfiguration` là struct `Sendable` gồm bộ trọng số theo loại, các hằng số ở trên và hai công tắc `isVenueSuggestionEnabled`, `isPeopleSuggestionEnabled`. Khi một công tắc tắt, hàm tương ứng trả về kết quả rỗng ngay đầu hàm, trước khi duyệt ứng viên (Yêu cầu 4.6). Trọng số phải không âm. Khi tổng bằng 0, khởi tạo trả về lỗi, không dùng `fatalError`.

## Đóng gói mã nguồn mở

- `Package.swift`: một target thư viện và một target test, `swiftLanguageVersions: [.v5]`, platforms iOS 16 và macOS 13.
- `LICENSE` MIT.
- CI GitHub Actions trên `macos-latest`: `swift build` rồi `swift test`.
- Dữ liệu test sinh bằng mã (seeded RNG), không có dữ liệu thật. Tên địa điểm và người trong test là chuỗi giả.
- Tên package SPM là `social-connect-lib`, library product và module là `SocialConnect`.
- Trước khi push: quét `git log -p` và cây file tìm khóa, plist, tên miền hay đường dẫn tới mã của bất kỳ app tiêu thụ nào (Yêu cầu 8.5).

## Tính đúng đắn

Các tính chất sau được kiểm bằng test thuộc tính (đầu vào sinh ngẫu nhiên có seed):

1. **Khoảng giá trị:** mọi `score` thuộc `[0, 1]` và không bao giờ NaN.
2. **Tất định:** cùng đầu vào, cấu hình và đồng hồ thì kết quả giống hệt, kể cả khi hoán vị thứ tự ứng viên.
3. **Thứ tự:** `score` không tăng dọc theo danh sách, hòa thì `id` tăng.
4. **Giới hạn:** `suggestions.count <= limit`.
5. **Loại trừ:** không id nào trong `excluding` hoặc `PersonExclusions` xuất hiện trong kết quả.
6. **Đơn điệu theo khoảng cách:** với mọi tín hiệu khác bằng nhau, ứng viên gần hơn không có điểm thấp hơn.
7. **Thiếu tín hiệu:** bỏ một tín hiệu không gây lỗi, và kết quả vẫn có lý do.
8. **Lý do:** mỗi gợi ý có từ 1 đến 3 lý do, sắp xếp theo đóng góp giảm dần.
9. **Dữ liệu xấu:** tọa độ NaN, vô hạn hoặc ngoài khoảng, id rỗng không gây crash và được đếm trong `skippedInvalidCount`.
10. **Công tắc tắt:** trả danh sách rỗng và không duyệt ứng viên.

Ngoài ra có test vàng (golden) với một vài kịch bản cố định để bắt thay đổi điểm số ngoài ý muốn, benchmark với 500 ứng viên và 5.000 bản ghi, và test chỉ ra rằng kiểu đầu vào không có trường nhạy cảm (kiểm bằng cách review API, ghi trong `CONTRIBUTING`).

## Các lựa chọn đã cân nhắc

| Quyết định | Lựa chọn | Phương án khác | Lý do |
| --- | --- | --- | --- |
| Nơi chấm điểm | Trên thiết bị | Trên server | Dữ liệu lịch sử và giờ giấc không rời máy; thư viện không cần mạng nên test và công khai dễ. Đổi lại, server chỉ trả số liệu thô. |
| Phương pháp | Quy tắc có trọng số | Học máy | Chưa đủ dữ liệu. Quy tắc giải thích được và tất định. |
| ID | `SuggestionID` bọc `String` | Generic theo kiểu ID | API đơn giản hơn, không phụ thuộc `UUID` của app. Đổi lại, app phải chuyển đổi hai chiều. |
| Vị trí tùy chọn | `VenueContext.coordinate: Coordinate?` | Bắt buộc có vị trí | Người chưa cấp quyền vị trí vẫn nhận gợi ý theo thói quen, chỉ mất tín hiệu khoảng cách. |
| Tần suất ghé thăm | Suy giảm theo nửa đời, không phải đếm thô | Đếm thô toàn bộ lịch sử | Một lần ghé 2 năm trước không nên có trọng số bằng một lần ghé tuần này. |
| Folder thư viện | Repo git riêng, repo app tiêu thụ bỏ qua | Submodule hoặc subtree | Đơn giản nhất cho giai đoạn đầu. Có thể chuyển sang submodule sau khi có bản phát hành. |

## Truy vết yêu cầu

| Yêu cầu | Thực hiện ở |
| --- | --- |
| 1 Ranh giới | Cấu trúc folder, API chỉ dùng `Foundation`, `SuggestionID`, `Coordinate` |
| 2 Gợi ý địa điểm | `VenueScorer`, bảng tín hiệu địa điểm, chống lặp |
| 3 Gợi ý bạn bè | `PersonScorer`, bảng tín hiệu bạn bè, `PersonExclusions` |
| 4 Quyền riêng tư | Kiểu đầu vào, công tắc cấu hình |
| 5 Giải thích | `SuggestionReason`, `ReasonDetail`, `SuggestionConfiguration`, `SuggestionClock` |
| 6 Hiệu năng, độ bền | Chỉ mục theo `venueID`, `skippedInvalidCount`, kiểu `Sendable` |
| 8 Mã nguồn mở | Mục "Đóng gói mã nguồn mở" |
