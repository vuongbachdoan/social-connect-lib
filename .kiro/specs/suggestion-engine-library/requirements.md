# Yêu cầu thư viện gợi ý địa điểm check-in và kết nối bạn bè

> Trạng thái: **bản nháp chờ duyệt**. Đã chốt: giấy phép MIT, repo GitHub riêng tư `vuongbachdoan/social-connect-lib`, được thêm RPC mới, làm cả hai loại gợi ý trong phiên bản đầu, công tắc xuất hiện trong gợi ý bạn bè mặc định tắt. Câu hỏi còn mở nằm cuối file.

## Tổng quan

Một app check-in địa điểm tách phần gợi ý thành một thư viện Swift mã nguồn mở tên `social-connect-lib` (module `SocialConnect`), độc lập với app. Thư viện nhận dữ liệu đã được app cấp quyền, trả về danh sách gợi ý có thứ tự kèm lý do, và không biết gì về backend, UI hay thương hiệu của app. App dùng thư viện cho hai việc: gợi ý địa điểm để check-in và gợi ý người để kết bạn. Mục tiêu là người dùng check-in nhanh hơn và tìm đúng bạn mà không phải nhập tay.

Thư viện không thay thế gợi ý lúc đến địa điểm đã có (`VenueArrivalMonitor` và RPC `nearby_arrival_candidates`, xem `docs/VENUE_ARRIVAL_SUGGESTIONS.md` trong repo ứng dụng tiêu thụ thư viện này). Phần đó vẫn quyết định *khi nào* nhắc. Thư viện chỉ trả lời *nên gợi ý gì* khi app đã có danh sách ứng viên.

## Giả định

Các giả định dưới đây dẫn dắt toàn bộ yêu cầu. Nếu một giả định sai thì yêu cầu liên quan phải viết lại.

1. Thư viện là Swift Package (SPM), viết bằng Swift thuần, không phụ thuộc UIKit, SwiftUI, CoreLocation hay mạng. Nhờ vậy có thể test trên macOS CI.
2. Thư viện chạy trên thiết bị, tính toán trên dữ liệu app đưa vào. Thư viện không gọi server, không ghi đĩa và không gửi telemetry.
3. Thư viện nằm trong một folder mới `Packages/social-connect-lib/` của repo ứng dụng, là một repo git độc lập (có `.git` riêng) và được đẩy lên GitHub. Repo ứng dụng không theo dõi nội dung folder này. Chỉ folder này được công khai.
4. Giấy phép mã nguồn mở là MIT, đặt trong `LICENSE` của folder thư viện. `LICENSE` ở gốc repo ứng dụng (All rights reserved) giữ nguyên và không áp dụng cho thư viện.
5. Repo GitHub của thư viện là `vuongbachdoan/social-connect-lib`, để riêng tư (private) trong tài khoản cá nhân, không dùng organization. Repo chuyển sang công khai khi chủ repo quyết định, và quyết định đó nằm ngoài spec này.
6. Phần còn lại của app tiêu thụ vẫn đóng, gồm app, lớp chuyển đổi dữ liệu, chuỗi giao diện, backend, website và giá trị trọng số đã tinh chỉnh theo dữ liệu thật.
7. Phiên bản đầu không dùng danh bạ, số điện thoại hay dữ liệu từ bên ngoài app.
8. Phiên bản đầu dùng quy tắc chấm điểm có trọng số, không dùng mô hình học máy.

## Thuật ngữ

- **Ứng viên** là địa điểm hoặc người mà app đưa vào để thư viện xếp hạng.
- **Ngữ cảnh** là vị trí, thời điểm, múi giờ và ngôn ngữ của lần gợi ý.
- **Tín hiệu** là một thông tin có tên và giá trị mà thư viện dùng để chấm điểm, ví dụ số bạn chung hoặc số lần check-in gần đây.
- **Lý do** là mã máy đọc được giải thích vì sao một ứng viên được gợi ý. App chịu trách nhiệm dịch sang tiếng Việt hoặc tiếng Anh.
- **Nguồn dữ liệu** là giao diện (protocol) mà app triển khai để cung cấp ứng viên và tín hiệu cho thư viện.

## Yêu cầu 1. Ranh giới thư viện và app

**Nhà phát triển muốn dùng thư viện mà không kéo theo mã hay bí mật của app tiêu thụ.**

1. Thư viện không được import UIKit, SwiftUI, CoreLocation, Combine của app, Supabase, MapLibre hay Sentry. Tọa độ truyền vào dưới dạng kiểu giá trị riêng của thư viện.
2. Thư viện không được chứa tên miền, khóa API, mã định danh dự án, văn bản hiển thị hay tài nguyên của app tiêu thụ.
3. Thư viện không được mở kết nối mạng, ghi file, ghi `UserDefaults` hay Keychain, và không được gửi telemetry.
4. App phải đưa dữ liệu vào qua nguồn dữ liệu hoặc tham số hàm. Thư viện không được đọc singleton của app.
5. Thư viện phải build và chạy test bằng `swift test` trên macOS mà không cần Xcode project của app tiêu thụ.

## Yêu cầu 2. Gợi ý địa điểm check-in

**Người dùng muốn thấy các địa điểm đang phù hợp nhất để check-in ngay lúc này.**

1. Khi app gọi gợi ý địa điểm với ngữ cảnh và danh sách ứng viên, thư viện phải trả về danh sách đã xếp hạng giảm dần theo điểm, tối đa số lượng app yêu cầu (mặc định 5).
2. Mỗi gợi ý phải gồm mã ứng viên, điểm trong khoảng 0 đến 1 và ít nhất một lý do.
3. Thư viện phải tính điểm từ các tín hiệu sau khi app cung cấp: khoảng cách tới ứng viên, địa điểm đã nằm trong map cá nhân, số lần người dùng từng check-in ở đó, thời gian từ lần check-in gần nhất, mức phù hợp giờ trong ngày và ngày trong tuần với lịch sử check-in, số bạn bè từng check-in ở đó, và mức phổ biến toàn app.
4. Thiếu một tín hiệu không được làm lỗi. Thư viện phải chấm điểm với các tín hiệu còn lại.
5. Khi người dùng chưa có lịch sử check-in, thư viện phải xếp hạng chỉ bằng khoảng cách, trạng thái nằm trong map cá nhân và mức phổ biến. Danh sách trả về vẫn phải có lý do.
6. Ứng viên ngoài bán kính tối đa trong cấu hình phải bị loại. Ứng viên bị app đánh dấu là đã bị người dùng bỏ qua trong cửa sổ cooldown phải bị loại.
7. Địa điểm vừa check-in trong cửa sổ chống lặp (mặc định 4 giờ) phải bị hạ điểm theo hệ số cấu hình hoặc bị loại, tùy cấu hình.
8. Khi người gọi không cung cấp vị trí hiện tại, thư viện phải bỏ tín hiệu khoảng cách và bộ lọc bán kính, rồi xếp hạng bằng các tín hiệu còn lại. Địa điểm không có tín hiệu nào để giải thích phải bị loại.

## Yêu cầu 3. Gợi ý kết nối bạn bè

**Người dùng muốn tìm người quen mà không phải nhập username hay quét mã.**

1. Khi app gọi gợi ý bạn bè với danh sách ứng viên và tín hiệu, thư viện phải trả về danh sách đã xếp hạng, mỗi mục gồm mã ứng viên, điểm 0 đến 1 và lý do.
2. Thư viện phải tính điểm từ các tín hiệu sau khi app cung cấp: số bạn chung, số lịch hẹn mà hai người cùng tham gia, và thời điểm gần nhất hai người cùng tham gia một lịch hẹn. Phiên bản đầu không dùng địa điểm chung, vì map cá nhân và check-in của người chưa là bạn không được phép đọc (xem Yêu cầu 4 và 9).
3. Thư viện không được trả về chính người dùng, người đã là bạn, người có lời mời đang chờ và người bị chặn. App truyền các nhóm này qua tham số loại trừ, và thư viện phải áp dụng chúng ngay cả khi ứng viên vẫn có trong danh sách đầu vào.
4. Khi người dùng bỏ qua một gợi ý, app phải truyền mã đó qua tham số loại trừ ở các lần sau. Thư viện không được tự lưu trạng thái bỏ qua.
5. Lý do của gợi ý bạn bè chỉ được nêu loại tín hiệu và số lượng tổng hợp, ví dụ "3 bạn chung". Lý do không được chứa danh tính của bên thứ ba.
6. Thư viện phải từ chối tín hiệu danh bạ hoặc số điện thoại ở phiên bản đầu. Kiểu dữ liệu tín hiệu không được có trường dành cho chúng.

## Yêu cầu 4. Quyền riêng tư và an toàn

**Người dùng muốn gợi ý không làm lộ thông tin mà họ hoặc người khác đã giữ riêng.**

1. Thư viện không được nhận hay xử lý tín hiệu sinh từ check-in có audience riêng tư của người khác. Nguồn dữ liệu của app chịu trách nhiệm lọc, và thư viện phải ghi rõ ràng buộc này trong tài liệu API.
2. Mỗi tín hiệu phải gắn nhãn phạm vi (`self`, `friends`, `aggregate`). Gợi ý cho người khác chỉ được dùng tín hiệu `aggregate`, hoặc `friends` khi hai bên là bạn bè.
3. Mức phổ biến toàn app phải đến dưới dạng số tổng hợp. Thư viện không được nhận danh sách người dùng đứng sau con số đó.
4. Kết quả không được cho phép suy ra việc một người cụ thể từng ở một địa điểm cụ thể nếu người đó không chia sẻ cho người xem.
5. Người dùng chỉ xuất hiện trong gợi ý bạn bè của người khác sau khi chủ động bật công tắc, mặc định tắt. Công tắc này do app/server thực thi, thư viện chỉ cần tôn trọng danh sách ứng viên mà app đưa vào.
6. Thư viện phải có công tắc cấu hình để tắt từng loại gợi ý. Khi tắt, hàm gợi ý phải trả về danh sách rỗng mà không đọc ứng viên.
7. Thư viện không được lưu hay giữ dữ liệu ứng viên sau khi hàm gợi ý trả kết quả.

## Yêu cầu 5. Giải thích và kiểm soát được

**Nhà phát triển và người dùng muốn biết vì sao một mục được gợi ý.**

1. Thư viện phải trả về lý do dưới dạng enum ổn định với giá trị thô cố định, ví dụ `nearby`, `onYourMap`, `visitedOften`, `usualTimeOfDay`, `friendsVisited`, `popular`, `mutualFriends`, `sharedPlans`.
2. Thư viện phải trả về lý do theo thứ tự đóng góp điểm giảm dần và tối đa 3 lý do cho mỗi gợi ý.
3. Thư viện phải cho phép app cấu hình trọng số từng tín hiệu và các ngưỡng (bán kính, cooldown, số lượng). Giá trị mặc định phải có trong mã và tài liệu.
4. Với cùng đầu vào và cấu hình, kết quả phải giống nhau. Khi hai ứng viên bằng điểm, thư viện phải xếp theo mã ứng viên tăng dần.
5. Thời gian hiện tại phải đến qua một nguồn đồng hồ có thể thay thế, không đọc `Date()` trực tiếp trong logic chấm điểm.

## Yêu cầu 6. Hiệu năng và độ bền

**Gợi ý phải đủ nhanh để chạy lúc mở màn check-in, và không làm hỏng app khi dữ liệu xấu.**

1. Với 500 ứng viên và 5.000 bản ghi lịch sử, một lần gợi ý phải hoàn tất dưới 50 ms trên iPhone được app hỗ trợ thấp nhất, đo bằng benchmark trong repo.
2. Thư viện phải bỏ qua và đếm các ứng viên có tọa độ không hợp lệ (NaN, vô hạn, ngoài khoảng hợp lệ), điểm số âm hoặc thiếu mã. Thư viện không được crash vì dữ liệu đó.
3. Hàm gợi ý phải an toàn khi gọi đồng thời từ nhiều luồng. Thư viện phải đánh dấu kiểu công khai là `Sendable` khi phù hợp.
4. Thư viện phải hỗ trợ Swift language mode 5 và iOS 16.0 trở lên.

## Yêu cầu 7. Tích hợp vào app tiêu thụ

Không thuộc phạm vi của thư viện này — xem spec riêng của app tiêu thụ. Thư viện chỉ cam kết giữ ranh giới ở Yêu cầu 1 để việc tích hợp không kéo theo mã hay bí mật của app.

## Yêu cầu 8. Dự án mã nguồn mở

**Người đóng góp bên ngoài muốn hiểu, build và đóng góp được mà không cần quyền vào repo app tiêu thụ.**

1. Folder thư viện phải có `LICENSE` MIT riêng ở gốc folder, và `README` mô tả mục tiêu, cài đặt qua SPM, ví dụ sử dụng và cam kết riêng tư.
2. Thư viện phải có `CONTRIBUTING`, `SECURITY` và `CHANGELOG`, đồng thời dùng semantic versioning.
3. Test của thư viện phải dùng dữ liệu tổng hợp tự tạo. Repo thư viện không được chứa dữ liệu người dùng thật, ảnh chụp từ production hay tên thật.
4. Thư viện phải có CI chạy `swift build` và `swift test` trên macOS.
5. Trước khi đẩy lên GitHub, phải rà soát lịch sử git và nội dung folder để bảo đảm không có khóa, plist cấu hình, tên miền nội bộ hay đường dẫn tới mã của app tiêu thụ. Folder có repo git riêng, nên lịch sử của repo app tiêu thụ không được đi theo.
6. Repo app tiêu thụ phải loại folder thư viện khỏi theo dõi (ví dụ `.gitignore`) để mã thư viện không nằm trong hai repo cùng lúc.
7. App tiêu thụ phải tham chiếu thư viện bằng package local trong giai đoạn phát triển. Khi thư viện có bản phát hành đầu trên GitHub, app phải chuyển sang tham chiếu theo phiên bản chính xác.

## Yêu cầu 9. Tín hiệu bạn bè từ server

Không thuộc phạm vi của thư viện này — thuộc backend của app tiêu thụ. Thư viện chỉ nhận số liệu đã tổng hợp qua `PersonCandidate` và không biết nguồn gốc của chúng.

## Ngoài phạm vi

- Mô hình học máy, huấn luyện trên server và gợi ý cá nhân hóa dựa trên embedding.
- Đồng bộ danh bạ, số điện thoại, hoặc nhập bạn từ mạng xã hội khác.
- Gợi ý bạn bè theo địa điểm chung, vì dữ liệu đó không đọc được giữa người chưa là bạn.
- Ảnh đại diện trong gợi ý bạn bè.
- Gợi ý lúc đến địa điểm ở nền (thuộc app tiêu thụ, không phải thư viện).

## Câu hỏi mở

1. **Chỉ tiêu hiệu năng.** Mục tiêu 50 ms với 500 ứng viên được đo bằng benchmark trong repo và chỉnh lại nếu cần.
2. **Mức thưa của gợi ý bạn bè.** Vì công tắc xuất hiện mặc định tắt ở phía app tiêu thụ, ban đầu rất ít tài khoản đủ điều kiện xuất hiện, nên danh sách gợi ý bạn bè có thể thường rỗng. Đây là đánh đổi có chủ đích của quyền riêng tư.
