# Prompt cho OpenCode

Mỗi khối bên dưới là một prompt độc lập. M1 là điểm bắt đầu. Gửi prompt kế tiếp sau khi xem kết quả và chấp nhận lượt trước. Chỉ gửi prompt kiểm chứng khi muốn OpenCode build hoặc chạy app.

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
Đọc AGENTS.md, OPENCODE.md, phần quy tắc cảnh báo/M4 trong PLANS.md và mục mới nhất trong PROGRESS.md. Chỉ làm M4. Thêm ring buffer 60 giây/5 phút và màn chi tiết đợt tải, cho xem tối đa 60 giây trước cảnh báo cùng các nhóm liên quan. CPU: dashboard khi idle trung bình ≤20%/90s, cảnh báo nghiêm trọng khi idle trung bình ≤10%/120s. RAM: dashboard khi warning trở lên 60s, cảnh báo khi critical 60s. Dùng source hợp lệ và thời gian monotonic. Reset khi gap/sleep, dùng rearm/cooldown như PLANS.md. Không tự thoát app. Giữ thông báo nền opt-in. Lưu session là một bước riêng trong M4, chỉ thêm persistence sau khi lịch sử trong RAM đã kiểm chứng. Thêm replay test nhỏ cho các ngưỡng và gap. Ghi PROGRESS.md. Chưa build/run trừ khi tôi yêu cầu rõ.
```

## Kiểm chứng — Khi muốn cho phép build và chạy

```text
Tôi cho phép build/test/run MacPulse cục bộ để xác minh mốc mới nhất. Đọc PROGRESS.md để xác định đúng project, scheme và mục phải kiểm tra. Chạy xcodebuild cho macOS, lưu kết quả có thực; nếu build thành công thì mở chính app MacPulse để xem Overview rộng và compact khoảng 680 px. Kiểm tra tên/icon, số liệu live hoặc trạng thái unavailable và resize. Chỉ chạy test cần thiết cho mốc hiện tại. Không gây tải cực hạn, không đóng app của tôi và không chạy Simulator nếu không cần. Nếu mốc có Force Quit, chỉ xác minh giao diện Cancel; kiểm thử thật phải dùng fixture riêng khi tôi yêu cầu. Sửa lỗi thuộc mốc này nếu gặp, kiểm tra lại và cập nhật PROGRESS.md.
```

## Review và bàn giao lượt sau

```text
Review diff của mốc vừa làm theo AGENTS.md và tiêu chí trong OPENCODE.md/PLANS.md. Ưu tiên số liệu có thể sai, PID reuse, lifecycle, Swift concurrency, resize và các thao tác Force Quit. Báo lỗi cụ thể kèm đường dẫn/dòng, xếp theo mức ảnh hưởng. Ghi kiểm tra nào đã chạy và bằng chứng còn thiếu. Lượt này chỉ review, không sửa code hoặc chạy build. Kết thúc bằng một mốc tiếp theo phù hợp.
```
