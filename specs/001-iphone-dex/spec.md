# Feature Specification: iPhone DeX

**Feature Branch**: `main` (chưa tạo nhánh riêng)

**Created**: 2026-12-27

**Status**: Draft

**Input**: "làm kiểu iphone dex như samsung", theo `docs/superpowers/specs/2026-12-27-iphone-dex-design.md`

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Dùng web trên màn hình rời (Priority: P1)

Người dùng cắm iPhone vào màn hình rời. Màn hình rời hiện desktop riêng với con trỏ và một trang web, không phải hình phản chiếu. iPhone trở thành touchpad để di chuột, nhấp, cuộn và gõ chữ vào trang.

**Why this priority**: Đây là phần rủi ro nhất. Không đạt thì các phần khác vô nghĩa. (Giai đoạn 0)

**Independent Test**: Cắm iPhone 15 vào màn hình rời, tìm kiếm trên Google, mở một bài Wikipedia, phát một video YouTube, chỉ dùng touchpad và bàn phím trên iPhone.

**Acceptance Scenarios**:

1. **Given** app đang mở, **When** cắm màn hình rời, **Then** màn hình rời hiện desktop riêng, còn iPhone hiện touchpad.
2. **Given** con trỏ nằm trên một liên kết, **When** chạm một ngón, **Then** trang mở liên kết đó.
3. **Given** trang dài, **When** vuốt hai ngón, **Then** nội dung dưới con trỏ cuộn theo.
4. **Given** đã nhấp vào ô tìm kiếm, **When** gõ "thời tiết hà nội", **Then** ô hiện đúng chữ có dấu.
5. **Given** trang không nhận con trỏ, **When** chọn "Mở trên iPhone", **Then** trang đó hiện trên iPhone để chạm trực tiếp, và khi xong trở lại desktop với trạng thái giữ nguyên.
6. **Given** chưa cắm màn hình, **When** mở app, **Then** iPhone hiện hướng dẫn kết nối.
7. **Given** người dùng có tài khoản Google, **When** đăng nhập trong trình duyệt của desktop, **Then** Gmail và YouTube mở đúng tài khoản, và vẫn còn đăng nhập sau khi tắt hẳn rồi mở lại app. Lần đăng nhập đầu được làm bằng cách chạm trên iPhone ("Mở trên iPhone").
8. **Given** desktop đang hiện, **When** khóa iPhone, **Then** màn hình rời bị che; mở khóa thì desktop trở lại như cũ.
9. **Given** trang hiện hộp hỏi hoặc chọn file, **When** người dùng trả lời trên iPhone, **Then** trang nhận câu trả lời và không bị treo.

---

### User Story 2 - Nhiều cửa sổ, thanh menu và Dock (Priority: P2)

Người dùng mở nhiều cửa sổ, kéo, đổi cỡ, thu nhỏ, phóng to, xếp cạnh nhau và chuyển qua lại bằng Dock, trên desktop bố cục giống macOS.

**Why this priority**: Đây là điều làm nó thành "DeX" thay vì trình duyệt phóng to. (Giai đoạn 1)

**Independent Test**: Mở hai trang cạnh nhau, thu nhỏ một trang rồi mở lại từ Dock; rút cáp, cắm lại, mọi thứ còn nguyên.

**Acceptance Scenarios**:

1. **Given** hai cửa sổ chồng nhau, **When** nhấp cửa sổ phía sau, **Then** nó lên trên và nhận bàn phím.
2. **Given** một cửa sổ, **When** kéo thanh tiêu đề sát cạnh trái, **Then** nó chiếm nửa trái màn hình.
3. **Given** cửa sổ đã thu nhỏ, **When** nhấp mục của nó trên Dock, **Then** nó hiện lại đúng vị trí cũ.
4. **Given** đang có ba cửa sổ, **When** rút rồi cắm lại màn hình, **Then** cả ba còn nguyên vị trí và nội dung.

---

### User Story 3 - Chuột và bàn phím rời (Priority: P3)

Người dùng nối chuột và bàn phím Bluetooth và làm việc như trên máy tính.

**Why this priority**: Tăng tốc độ làm việc, nhưng touchpad và bàn phím ảo đã đủ dùng. (Giai đoạn 2)

**Independent Test**: Chỉ dùng chuột và bàn phím rời, lặp lại bài thử của US1 và US2.

**Acceptance Scenarios**:

1. **Given** đã nối chuột, **When** di, nhấp trái, nhấp phải, lăn, **Then** desktop phản hồi đúng.
2. **Given** đã nối bàn phím, **When** nhấn phím chuyển cửa sổ, **Then** cửa sổ kế tiếp lên trên.
3. **Given** đang gõ tiếng Việt, **When** gõ kiểu Telex, **Then** chữ có dấu đúng trong trang web và ghi chú.

---

### User Story 4 - Công cụ làm việc (Priority: P4)

Người dùng duyệt web nhiều tab, quản lý file, viết ghi chú, xem PDF, ảnh và video trong cửa sổ.

**Why this priority**: Giảm phụ thuộc vào trang web, làm được việc cơ bản. (Giai đoạn 3)

**Independent Test**: Tải một PDF, mở trong cửa sổ, vừa đọc vừa ghi chú; đóng app, mở lại, ghi chú còn nguyên.

**Acceptance Scenarios**:

1. **Given** trình duyệt, **When** mở thêm tab, **Then** các tab độc lập và chuyển được.
2. **Given** một file PDF đã tải, **When** nhấp đúp trong File, **Then** file mở trong cửa sổ mới.
3. **Given** đang viết ghi chú, **When** app bị tắt đột ngột, **Then** mất không quá 2 giây nội dung cuối.

---

### User Story 5 - Cá nhân hóa (Priority: P5)

Người dùng chọn hình nền, chế độ sáng/tối, tìm nhanh app và file, và desktop nhớ bố cục giữa các lần mở app.

**Why this priority**: Hoàn thiện, không ảnh hưởng chức năng chính. (Giai đoạn 4)

**Independent Test**: Đổi hình nền và chế độ tối, sắp cửa sổ, tắt hẳn app, mở lại.

**Acceptance Scenarios**:

1. **Given** đã sắp cửa sổ, **When** tắt hẳn và mở lại app, **Then** cửa sổ về đúng vị trí và địa chỉ trang.
2. **Given** dữ liệu bố cục hỏng, **When** mở app, **Then** desktop trống hiện ra và ghi chú không bị ảnh hưởng.

### Edge Cases

- Rút cáp giữa lúc đang kéo cửa sổ hoặc gõ chữ.
- Màn hình có độ phân giải hoặc tỉ lệ khác lần trước: cửa sổ phải nằm trong vùng nhìn thấy.
- iPhone khóa màn hình, có cuộc gọi, hoặc người dùng chuyển sang app khác.
- Trang bị hệ thống tắt vì thiếu bộ nhớ: hiện nút tải lại.
- Mất mạng: hiện lỗi trong cửa sổ, không treo desktop.
- Trang mở cửa sổ mới, hộp thoại, chọn file hoặc xin quyền camera.
- iPhone hết pin nhanh khi vừa xuất hình vừa không sạc.

## Requirements *(mandatory)*

### Functional Requirements

**US1**
- **FR-001**: App PHẢI hiện desktop riêng trên màn hình rời, không phản chiếu iPhone.
- **FR-002**: iPhone PHẢI làm touchpad: di, nhấp, nhấp phải, cuộn, kéo thả.
- **FR-003**: Con trỏ PHẢI luôn nhìn thấy, nằm trên cùng và không ra ngoài màn hình.
- **FR-004**: Người dùng PHẢI mở được địa chỉ web hoặc tìm kiếm từ thanh địa chỉ.
- **FR-005**: Nhấp, cuộn và gõ PHẢI hoạt động trong trang, gồm cả khung nhúng từ trang khác.
- **FR-006**: Gõ tiếng Việt có dấu PHẢI đúng.
- **FR-007**: PHẢI có "Mở trên iPhone" cho trang không nhận con trỏ, giữ nguyên trạng thái trang.
- **FR-008**: iPhone PHẢI không tự khóa khi đang nối màn hình rời, và trở lại bình thường khi ngắt.
- **FR-009**: Khi chưa nối màn hình, app PHẢI hiện hướng dẫn kết nối.
- **FR-022**: Người dùng PHẢI đăng nhập được tài khoản Google và giữ được đăng nhập giữa các lần mở app. Người dùng yêu cầu ngày 2026-12-27; đây là điều kiện đi tiếp của giai đoạn 0. Google chặn thì dừng và hỏi người dùng.
- **FR-023**: Hộp hỏi và chọn file của trang PHẢI hiện trên iPhone, nơi chạm được. Danh sách chọn và menu nhấp phải PHẢI hiện ngay tại con trỏ trên màn hình rời.
- **FR-024**: Trang xin camera, micro, vị trí PHẢI bị từ chối và báo rõ. Trang chỉ có `http` PHẢI hiện lỗi rõ, không nới bảo mật.
- **FR-025**: Khóa iPhone PHẢI che desktop trên màn hình rời.
- **FR-026**: iPhone PHẢI luôn hiện tên miền đang nhận chữ; chữ mật khẩu PHẢI được che và không lưu lại.

**US2**
- **FR-010**: Cửa sổ PHẢI kéo, đổi cỡ, thu nhỏ, phóng to, đóng và bám cạnh được.
- **FR-011**: Thanh menu PHẢI hiện tên app đang dùng, pin và giờ; Dock PHẢI hiện app và đánh dấu app đang mở.
- **FR-027**: Desktop PHẢI theo bố cục macOS trong `contracts/ui.md`, không chứa biểu tượng, hình nền hay font của Apple trong repo.
- **FR-012**: Trạng thái cửa sổ PHẢI còn nguyên khi rút và cắm lại màn hình.
- **FR-013**: Tối đa 6 trang web sống trên toàn app, tính cả tab, cửa sổ bật lên và cửa sổ thu nhỏ; vượt quá PHẢI báo rõ, không tự đóng trang nào.

**US3**
- **FR-014**: PHẢI dùng được chuột Bluetooth: di, hai nút, cuộn.
- **FR-015**: PHẢI dùng được bàn phím Bluetooth, gồm phím tắt chuyển và đóng cửa sổ.

**US4**
- **FR-016**: Trình duyệt PHẢI có nhiều tab, tiến, lùi, tải lại, tải file xuống.
- **FR-017**: File PHẢI cho xem, mở, đổi tên, xóa; xóa PHẢI hỏi lại.
- **FR-018**: Ghi chú PHẢI tự lưu và không bao giờ bị ghi đè bằng dữ liệu hỏng.
- **FR-019**: PHẢI xem được PDF, ảnh và video.
- **FR-028**: PHẢI có nút "Xóa dữ liệu web", hỏi lại trước khi xóa.
- **FR-032**: Mở lại app PHẢI còn đủ mọi tab và đúng tab đang xem; tab khác chọn tới mới tải. Người dùng yêu cầu FR-032 đến FR-035 ngày 2027-01-01.
- **FR-033**: Người dùng PHẢI ghim và bỏ ghim được trang (tối đa 10), hiện ở Dock, trang mới và trang chủ iPhone.
- **FR-034**: PHẢI phóng to, thu nhỏ được từng trang web (50% đến 250%), trang luôn vừa khít cửa sổ, nhớ theo tên miền.
- **FR-035**: PHẢI tìm được chữ trong trang đang xem, đi tới và lùi giữa các chỗ thấy. Chưa tìm trong khung nhúng.

**US5**
- **FR-020**: Bố cục, hình nền và chế độ sáng/tối PHẢI được nhớ giữa các lần mở app.
- **FR-029**: PHẢI tìm nhanh được app, file và ghi chú theo tên, gõ không dấu vẫn ra.

**Chung**
- **FR-021**: App KHÔNG được gửi dữ liệu dùng app đi đâu, cũng không ghi log phím gõ hay địa chỉ trang. Địa chỉ của cửa sổ đang mở chỉ lưu trong máy để khôi phục bố cục và mất khi đóng cửa sổ. Trang người dùng tự ghim và cỡ trang đã chỉnh (theo tên miền) cũng chỉ lưu trong máy; "Xóa dữ liệu web" xóa luôn cỡ trang.
- **FR-031**: Desktop PHẢI vừa màn hình rời 12 đến 34 inch, gồm 16:9, 16:10, 3:2 và siêu rộng, chọn được cỡ giao diện. Người dùng yêu cầu ngày 2026-12-28.
- **FR-030**: Khi chưa nối màn hình rời, iPhone PHẢI dùng được như một app chạm bình thường: mở trang web, xem file, viết ghi chú, đổi cài đặt; dùng chung dữ liệu với desktop. Nối màn hình thì trang đang xem PHẢI mở tiếp trên desktop. Người dùng yêu cầu ngày 2026-12-27.

### Key Entities

- **Cửa sổ**: loại nội dung, vị trí, kích thước, thứ tự, trạng thái (thường, thu nhỏ, phóng to, bám trái/phải).
- **Desktop**: danh sách cửa sổ, cửa sổ đang dùng, kích thước màn hình, vị trí con trỏ.
- **Ghi chú**: tên, nội dung, lần sửa cuối.
- **Tùy chọn**: hình nền, sáng/tối, tốc độ con trỏ.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Desktop hiện trong 3 giây sau khi cắm màn hình, 10/10 lần.
- **SC-002**: Trên 10 trang phổ biến, ít nhất 9 trang nhấp, cuộn, gõ được; trang còn lại dùng được qua "Mở trên iPhone".
- **SC-003**: Quay chậm bằng điện thoại khác, con trỏ phản hồi trong 100 ms ở ít nhất 9/10 lần khi nối cáp.
- **SC-004**: Rút và cắm lại 10 lần không mất cửa sổ (đo ở giai đoạn 1) hay ghi chú nào (đo ở giai đoạn 3).
- **SC-005**: Dùng 30 phút với 4 cửa sổ, app không bị tắt.
- **SC-006**: Người dùng tự hoàn thành bài thử của US1 trong 5 phút, chỉ với hướng dẫn trong app.
- **SC-007**: Đăng nhập Google thành công bằng mật khẩu và xác minh 2 bước, vẫn còn đăng nhập sau 24 giờ và sau khi cài lại chữ ký, trừ khi Google tự yêu cầu xác minh lại.

## Assumptions

- Dùng cá nhân, chưa phát hành trên App Store.
- Đây là bản thử nghiệm, người dùng chưa có việc dùng cụ thể (trả lời ngày 2026-12-27). Giữ phạm vi chung: web nhiều cửa sổ, video, ghi chép; hỏi lại sau khi người dùng thử vòng 2 (T031).
- Thiết bị đích là iPhone 15 chạy iOS 27, nối màn hình rời bằng cáp có truyền hình. Người dùng nối qua hub Ugreen loại HDMI 4K 60 Hz, ra cổng HDMI của màn hình (không phải 4K); chưa thử hub với iPhone.
- Người dùng chấp nhận cài lại chữ ký 7 ngày một lần nếu dùng Apple ID miễn phí.
- Ngoài phạm vi: chạy app iOS khác trong cửa sổ, iPad, iOS 26 trở xuống, điều khiển PC từ xa, đồng bộ đám mây.
