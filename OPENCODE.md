# Bàn giao MacPulse cho OpenCode

Mở thư mục `MacPulse` trong OpenCode. Gửi **M1 — Khởi tạo ứng dụng** từ [OPENCODE_PROMPTS.md](OPENCODE_PROMPTS.md) để bắt đầu. Mỗi lượt gửi một prompt, xem diff và kết quả kiểm tra rồi chọn mốc tiếp theo.

## Tài liệu làm việc

- [AGENTS.md](AGENTS.md) — ràng buộc và cách bàn giao mỗi lượt.
- [PLANS.md](PLANS.md) — kiến trúc, định nghĩa metric, ngưỡng cảnh báo và backlog.
- [PROGRESS.md](PROGRESS.md) — bằng chứng POC, trạng thái và các điểm cần xác minh tiếp.
- [Overview rộng](https://www.figma.com/design/7CoEXePRJyFQvdLQW0fWnl?node-id=1-3), [Overview compact 680 × 704](https://www.figma.com/design/7CoEXePRJyFQvdLQW0fWnl?node-id=2-146), [menu và xác nhận Force Quit](https://www.figma.com/design/7CoEXePRJyFQvdLQW0fWnl?node-id=2-355). Cùng một trang Figma, dùng số liệu và icon minh họa. Compact có prototype một phần. Nếu OpenCode không truy cập được Figma, mô tả bên dưới đủ để bắt đầu và có thể đối chiếu hình sau.

## Phạm vi theo lượt

| Mốc | Giao được gì | Điều kiện xong |
| --- | --- | --- |
| M1 | Native macOS Xcode app target, Overview rộng/compact, danh sách app GUI thực có tên và icon, CPU tổng và footprint theo app. | Tên/icon đến từ AppKit. Dữ liệu thiếu có trạng thái rõ. Giữ scroll và selection khi refresh. Resize giữa rộng và compact không làm mất thông tin chính. |
| M2 | CPU theo app, pressure, swap, trạng thái sampler và bộ lọc/sort. | CPU có đúng đơn vị và Mach timebase. Không vẽ spike qua sleep/gap. Collector hệ thống độc lập với quét tiến trình. |
| M3 | Chi tiết workload và cây tiến trình, Force Quit thủ công. | Xcode, Simulator, VS Code và Codex có evidence khi phân nhóm. Shared/Unknown được giữ riêng. Force Quit có xác nhận đúng instance, sau đó kiểm tra kết quả. |
| M4 | Lịch sử ngắn, cảnh báo CPU/RAM và chi tiết đợt tải cao. | Replay xác minh ngưỡng, cooldown, gap, thiếu pressure. Graph giữ dữ liệu hữu hạn. |
| M5 | Kiểm tra Release, hiệu năng, tương thích và đóng gói theo scope được duyệt. | Báo cáo rõ máy/OS được thử. Developer ID, notarization và phát hành chỉ khi có thông tin và yêu cầu riêng. |

## Mô tả UI dùng khi thiếu Figma

- Dark-first, theo ngữ nghĩa native macOS. Bố cục rộng khoảng 1240 px có sidebar Overview, Workloads, Alerts, Settings. Overview có CPU, memory pressure, biểu đồ và bảng workload. Chọn kích thước chuyển layout theo chỗ dành cho nội dung. 680 px là mốc thiết kế để thử, chưa là minimum window width.
- Bản compact bỏ sidebar dọc, điều hướng ngang, hai thẻ CPU và RAM cạnh nhau, metric phụ xuống hàng. Bảng giữ tên + icon, CPU và footprint. Đặt phần thay đổi ít quan trọng hơn trong detail. Giữ font và kích thước vùng bấm khi resize.
- Dòng app hiện icon thật, tên, CPU và footprint khi đọc được. Thiếu icon dùng biểu tượng chung. Force Quit nằm trong menu app cụ thể, với Cancel và xác nhận có tên app cùng cảnh báo thay đổi chưa lưu. Tính năng minh họa chưa có dữ liệu hoặc hành vi tương ứng không nên xuất hiện như chức năng đang chạy.
- Fan RPM nằm ở P2, tùy chọn theo máy: hai kênh đã đọc được trên M1 Pro. Giữ sidebar/menu compact có thể hoạt động khi cả vùng RPM vắng mặt. Ngưỡng cảnh báo vẫn theo CPU và áp lực bộ nhớ.

## Giả định kỹ thuật hiện tại

- Swift 6, SwiftUI + AppKit trong một target. macOS 26+ là giả định triển khai tạm, M1 Pro macOS 27.3 là môi trường đã thăm dò. Tách rõ deployment target ghi trong project và OS đã kiểm tra. macOS 14+, Intel và bản phân phối ký cần quyết định riêng.
- Chưa cần thêm package để làm slice đầu. Giữ persistent history và GRDB cho mốc phù hợp. Các bước build/test/run chỉ thực hiện khi người dùng giao scope đó. Mặc định không chạy vòng lặp agent, push, phát hành, cài dependency hay chỉnh cấu hình máy.
