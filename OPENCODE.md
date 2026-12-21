# Bàn giao MacPulse cho OpenCode

Mở thư mục `MacPulse` trong OpenCode. Gửi **M1 — Khởi tạo ứng dụng** từ [OPENCODE_PROMPTS.md](OPENCODE_PROMPTS.md) để bắt đầu. Mỗi lượt gửi một prompt, xem diff và kết quả kiểm tra rồi chọn mốc tiếp theo.

## Tài liệu làm việc

- [AGENTS.md](AGENTS.md) — ràng buộc và cách bàn giao mỗi lượt.
- [PLANS.md](PLANS.md) — kiến trúc, định nghĩa metric, ngưỡng cảnh báo và backlog.
- [PROGRESS.md](PROGRESS.md) — bằng chứng POC, trạng thái và các điểm cần xác minh tiếp.
- **Design chuẩn hiện tại:** Penpot page `MacPulse · UI Review` ([mở file](https://design.penpot.app/?screen=workspace&team-id=569269c4-3cd3-806d-8009-212ce40cfc61&file-id=569269c4-3cd3-806d-8009-212ee59a3459&page-id=70fd2b83-a132-8061-8009-212ed2e06900)), gồm các board Overview/Workloads/Alerts/Settings 1240 × 820, compact 680 × 704, Force Quit menu/confirm, **Small screen 380 × 560** và **Ultra-small 280 × 256**. Token, typography, bố cục và copy chi tiết ở [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md). Board dùng pill `Sample data` minh họa, không đưa vào app thật. Các link Figma cũ chỉ còn là tham chiếu lịch sử.

## Phạm vi theo lượt

| Mốc | Giao được gì | Điều kiện xong |
| --- | --- | --- |
| M1 | Native macOS Xcode app target, Overview rộng/compact, danh sách app GUI thực có tên và icon, CPU tổng và footprint theo app. | Tên/icon đến từ AppKit. Dữ liệu thiếu có trạng thái rõ. Giữ scroll và selection khi refresh. Resize giữa rộng và compact không làm mất thông tin chính. |
| M2 | CPU theo app, pressure, swap, trạng thái sampler và bộ lọc/sort. | CPU có đúng đơn vị và Mach timebase. Không vẽ spike qua sleep/gap. Collector hệ thống độc lập với quét tiến trình. |
| M3 | Chi tiết workload và cây tiến trình, Force Quit thủ công. | Xcode, Simulator, VS Code và Codex có evidence khi phân nhóm. Shared/Unknown được giữ riêng. Force Quit có xác nhận đúng instance, sau đó kiểm tra kết quả. |
| M4 | Lịch sử ngắn, cảnh báo CPU/RAM, chi tiết đợt tải cao, màn **Alerts** và **Settings** theo Penpot. | Replay xác minh ngưỡng, cooldown, gap, thiếu pressure. Graph giữ dữ liệu hữu hạn. Alerts/Settings hiển thị đúng board và giá trị mặc định. |
| M5 | Beta tối thiểu: README tiếng Anh, semantics/privacy, **chỉ build Debug thành `MacPulse.app`** để kiểm chứng cục bộ. | Build Debug thành công, app kiểm tra được ở 4 layout; báo cáo rõ máy/OS đã thử. Không Release build/profile/notarize/DMG. Developer ID và phát hành chỉ khi có thông tin và yêu cầu riêng. |

## Mô tả UI theo Penpot

- Dark-first theo token Penpot: nền `#10141C`, sidebar/nav `#151A25`, card `#1A2130`, hàng inset `#111722`, viền `#2C3749`, chữ chính `#F1F5FB`, chữ phụ `#ADBACB`, nhấn `#90B8FF`, nhấn nền `#253B58`, tốt `#78E0BA`, cảnh báo `#F6CE88`, nghiêm trọng `#FF625B`. Font **Inter**; UI copy tiếng Anh theo board. Chi tiết token ở [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md).
- Bốn layout theo bề rộng: **wide** ≥920 px (board 1240 × 820, sidebar 210 px), **compact** 560–919 px (board 680 × 704, điều hướng ngang), **small** 340–559 px (board 380 × 560), **ultra-small** <340 px (board 280 × 256). Mặc định 680 × 704; tối thiểu 280 × 256. Small/ultra-small bỏ sidebar/điều hướng, chỉ giữ metrics, top workload, banner pressure, freshness và nút `Open full view →` (mở rộng về 680 × 704).
- Mục điều hướng chỉ thêm khi màn đã dựng: hiện có Overview và Workloads; Alerts/Settings thuộc M4. Overview wide/compact gồm heading, thẻ CPU busy + Memory pressure, bảng Top workloads và bảng ứng dụng GUI. Small/ultra-small dùng thẻ gọn, top workload 1–4 dòng và footer freshness.
- Dòng app hiện icon thật, tên, CPU và footprint khi đọc được. Thiếu icon dùng biểu tượng chung. Force Quit nằm trong menu app cụ thể; hộp xác nhận theo board: `Force quit <App>?`, cảnh báo mất thay đổi chưa lưu, nêu rõ chỉ áp dụng instance đang chọn, nút `Cancel`/`Force Quit`. Tính năng minh họa chưa có dữ liệu hoặc hành vi tương ứng không xuất hiện như chức năng đang chạy; pill `Sample data` chỉ có trong mockup.
- Fan RPM nằm ở P2, tùy chọn theo máy: hai kênh đã đọc được trên M1 Pro. Giữ sidebar/menu compact hoạt động khi vùng RPM vắng mặt. Ngưỡng cảnh báo vẫn theo CPU và áp lực bộ nhớ. Chart `Last 5 min` và alert banner thuộc M4.

## Giả định kỹ thuật hiện tại

- Swift 6, SwiftUI + AppKit trong một target. macOS 26+ là giả định triển khai tạm, M1 Pro macOS 27.3 là môi trường đã thăm dò. Tách rõ deployment target ghi trong project và OS đã kiểm tra. macOS 14+, Intel và bản phân phối ký cần quyết định riêng.
- Chưa cần thêm package để làm slice đầu. Giữ persistent history và GRDB cho mốc phù hợp. Các bước build/test/run chỉ thực hiện khi người dùng giao scope đó. Mặc định không chạy vòng lặp agent, push, phát hành, cài dependency hay chỉnh cấu hình máy.
