# Prompt cho OpenCode

Mỗi khối bên dưới là một prompt độc lập. M1–M4 và M5 tối thiểu **đã được thực thi** (xem `PROGRESS.md`); các prompt M1–M5 bên dưới chỉ còn là hồ sơ bàn giao lịch sử, không gửi lại để làm từ đầu. Việc tiếp theo theo roadmap đã chốt 2026-12-23 trong `PLANS.md` §5 (nhiệt độ hai tầng → đánh dấu phiên build/debug → M4b saved sessions; kiểm chứng Sparkle đầu–cuối và đo hiệu năng Release trước phát hành kế tiếp) dùng prompt Kiểm chứng/Review bên dưới hoặc prompt mới cho đúng mốc đó — mỗi lượt một mốc, không gửi lại prompt M1–M5 lịch sử. Chỉ gửi prompt kiểm chứng khi muốn OpenCode build hoặc chạy app. Design chuẩn hiện tại là Penpot page `MacPulse · UI Review`; token, bố cục và copy ở [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md). Lưu ý: Overview không còn section Top workloads ở mọi layout — mọi mô tả “top workloads trên Overview” trong các prompt lịch sử đã bị thay thế (xem `docs/DESIGN_SYSTEM.md` § Top workloads).

## M1 — Khởi tạo ứng dụng

```text
Bạn đang làm trong thư mục MacPulse. Đọc AGENTS.md, OPENCODE.md, phần M1 và kiến trúc liên quan trong PLANS.md, phần POC kết luận trong PROGRESS.md. Dùng ngữ cảnh đó; không nghiên cứu lại toàn bộ POC. Tôi cho phép viết code M1.

Tạo native macOS Xcode project với một app target Swift 6, SwiftUI + AppKit. Dùng macOS 26+ làm deployment target tạm nếu toolchain đã chọn hỗ trợ; ghi rõ đây là giả định. Dựng Overview rộng và compact theo OPENCODE.md. Lấy app GUI đang chạy từ NSWorkspace, tên/icon từ NSRunningApplication, CPU tổng và footprint app từ engine cục bộ. Dùng icon chung và trạng thái unavailable khi thiếu. Không đọc argv, env, file ứng dụng, thông tin bí mật hoặc dữ liệu mạng. Khi collector chưa sẵn sàng, thể hiện trạng thái thiếu thay vì điền số giả. Fixture chỉ cho preview.

Giữ một pipeline, tách việc đọc hệ thống khỏi UI và tránh chặn MainActor. Giới hạn lượt này ở Overview và nền tảng cần cho nó. Để CPU theo app, pressure/swap đầy đủ, Workloads, Alerts, Force Quit và RPM cho lượt tương ứng. Không thêm dependency hoặc tạo nút inert. Chỉ cập nhật phần AGENTS/PLANS nếu cần phản ánh quyết định thực tế.

Dừng sau M1. Tự rà diff và ghi PROGRESS.md gồm đường dẫn project, scheme, phạm vi đã làm, giả định và lệnh kiểm chứng còn chờ. Lượt này chưa build/run. Trả lời ngắn kèm thay đổi và điểm chưa kiểm chứng.
```

## M2 — CPU theo app và độ ổn định của sampler

```text
Đọc AGENTS.md, OPENCODE.md, mục metric/M2 trong PLANS.md và mục mới nhất trong PROGRESS.md. Chỉ làm M2 trên project hiện có. Hoàn thiện CPU theo app bằng delta CPU time và monotonic elapsed; đổi Mach ticks theo timebase. Nhận diện tiến trình bằng PID + start time, không dùng delta qua sleep/wake, gap hoặc PID reuse. Tách cập nhật CPU/pressure toàn máy khỏi quét tiến trình. Hiển thị pressure/swap nếu nguồn đã xác minh, nguồn thiếu hiện unavailable. Hoàn thiện sort/filter, đơn vị CPU và timestamp. Dùng test nhỏ cho timebase hoặc gap nếu chưa có kiểm chứng tương đương. Chưa làm Force Quit, lịch sử đĩa hoặc RPM. Ghi diff và giới hạn vào PROGRESS.md. Chưa build/run trừ khi tôi yêu cầu rõ.
```

## M3 — Workloads và Force Quit

```text
Đọc AGENTS.md, OPENCODE.md, phần phân nhóm/M3 trong PLANS.md và mục mới nhất trong PROGRESS.md. Chỉ làm M3. Nối danh sách app với cây tiến trình có evidence cho Xcode, Simulator, VS Code và Codex CLI. Phân biệt bundle identity, ancestry, Shared và Unattributed. Chỉ tính mỗi process một lần. Hiển thị nguồn và coverage, không bịa attribution khi chưa xác minh.

Thêm menu Force Quit… cho đúng app GUI và hộp xác nhận có tên app, khả năng mất thay đổi chưa lưu, Cancel và Force Quit. Khi xác nhận, xác định lại cùng instance trước khi gọi NSRunningApplication.forceTerminate(); theo dõi kết quả thực tế, xử lý app đã thoát hoặc hệ thống từ chối. Không cho thao tác trên process con, nhóm, app hệ thống hoặc hàng MacPulse. Không kích hoạt từ cảnh báo. Không thử đóng app đang mở của tôi. Ghi PROGRESS.md và dừng. Chưa build/run trừ khi tôi yêu cầu rõ.
```

## M4 — Lịch sử và cảnh báo

```text
Đọc AGENTS.md, OPENCODE.md, docs/DESIGN_SYSTEM.md, phần quy tắc cảnh báo/M4 trong PLANS.md và mục mới nhất trong PROGRESS.md. Chỉ làm M4. Thêm ring buffer 60 giây/5 phút và màn chi tiết đợt tải, cho xem tối đa 60 giây trước cảnh báo cùng các nhóm liên quan. Dựng màn Alerts và Settings theo board Penpot (`MacPulse · UI Review`), dùng token/typography và copy hiện hành; chỉ thêm mục điều hướng khi màn đã hoạt động thật, không thêm nút trống. CPU: dashboard khi idle trung bình ≤20%/90s, cảnh báo nghiêm trọng khi idle trung bình ≤10%/120s. RAM: dashboard khi warning trở lên 60s, cảnh báo khi critical 60s. Dùng source hợp lệ và thời gian monotonic. Reset khi gap/sleep, dùng rearm/cooldown như PLANS.md. Không tự thoát app. Giữ thông báo nền opt-in. Lưu session là một bước riêng trong M4, chỉ thêm persistence sau khi lịch sử trong RAM đã kiểm chứng. Thêm replay test nhỏ cho các ngưỡng và gap. Ghi PROGRESS.md. Chưa build/run trừ khi tôi yêu cầu rõ.
```

## M5 — Beta tối thiểu: build thành app

```text
Đọc AGENTS.md, OPENCODE.md, docs/DESIGN_SYSTEM.md, phần M5 trong PLANS.md và mục mới nhất trong PROGRESS.md. Chỉ làm M5 trên code hiện có; không thêm tính năng mới, không đổi ngưỡng/alert/history.

Tôi cho phép build Debug cục bộ bằng xcodebuild để tạo MacPulse.app và xác minh app khởi động được ở bốn kích thước 1240 × 820, 680 × 704, 380 × 560, 280 × 256. Không build Release, không profile hiệu năng, không notarize, không đóng gói DMG, không ký Developer ID, không push/tag/release. Không gây tải cực hạn, không đóng app đang mở của tôi, không chạy Simulator nếu không cần.

Phạm vi:
1. Viết README.md tiếng Anh: mục đích, tính năng đã có (Overview 4 layout, Workloads, Alerts, Settings, Force Quit thủ công), yêu cầu macOS 26+ và Apple Silicon-first, quyền thường/chỉ đọc, privacy (không telemetry, không lưu argv/env/cwd/path thô), cách build Debug bằng xcodebuild, credit font Inter (OFL). Ghi rõ license chưa được maintainer duyệt nếu chưa chốt; không tự chọn license.
2. Kiểm tra privacy ở mức tĩnh: payload của history/alert/session không chứa argv, environment, working directory, đường dẫn thô, prompt hay credential; log không ghi dữ liệu tiến trình nhạy cảm. Chỉ báo cáo, không thêm PrivacyInfo nếu chưa phân phối.
3. Build Debug bằng xcodebuild -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' build. Xác nhận MacPulse.app được tạo; nếu build thành công thì mở app và kiểm tra bốn kích thước, tên/icon thật, số liệu live hoặc trạng thái unavailable, nút Open full view, cửa sổ tối thiểu 280 × 256. Nếu build lỗi thuộc M5 thì sửa tối thiểu và build lại.
4. Ghi rõ máy/OS đã thử. Không công bố tương thích macOS 26 hay máy khác nếu chưa thử; không đo hiệu năng Release.

Không làm: Release build, notarization, DMG, Sparkle, Homebrew, Developer ID, chốt tên/license, thêm tính năng. Ghi PROGRESS.md gồm lệnh đã chạy, kết quả build có thực, đường dẫn .app, mục chưa kiểm chứng. Trả lời ngắn.
```

## Kiểm chứng — Khi muốn cho phép build và chạy

```text
Tôi cho phép build/test/run MacPulse cục bộ để xác minh mốc mới nhất. Đọc PROGRESS.md và docs/DESIGN_SYSTEM.md để xác định project, scheme, mục và design chuẩn. Chạy xcodebuild cho macOS, lưu kết quả có thực; nếu build thành công thì mở chính app MacPulse và kiểm tra bốn kích thước: wide 1240 × 820, compact 680 × 704, small 380 × 560, ultra-small 280 × 256; palette/font Inter, copy tiếng Anh, tên/icon, số liệu live hoặc trạng thái unavailable, resize, nút `Open full view →` và cửa sổ tối thiểu 280 × 256. Chỉ chạy test cần thiết cho mốc hiện tại. Không gây tải cực hạn, không đóng app của tôi và không chạy Simulator nếu không cần. Nếu mốc có Force Quit, chỉ xác minh giao diện Cancel; kiểm thử thật phải dùng fixture riêng khi tôi yêu cầu. Sửa lỗi thuộc mốc này nếu gặp, kiểm tra lại và cập nhật PROGRESS.md.
```

## Review và bàn giao lượt sau

```text
Review diff của mốc vừa làm theo AGENTS.md và tiêu chí trong OPENCODE.md/PLANS.md. Ưu tiên số liệu có thể sai, PID reuse, lifecycle, Swift concurrency, resize và các thao tác Force Quit. Báo lỗi cụ thể kèm đường dẫn/dòng, xếp theo mức ảnh hưởng. Ghi kiểm tra nào đã chạy và bằng chứng còn thiếu. Lượt này chỉ review, không sửa code hoặc chạy build. Kết thúc bằng một mốc tiếp theo phù hợp.
```
